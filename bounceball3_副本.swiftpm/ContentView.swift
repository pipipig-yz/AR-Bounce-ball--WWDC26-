import SwiftUI

// MARK: - Throw command (Reset or throw along ±X / ±Y / ±Z)

enum ThrowCommand {
    case reset
    case throwXPos
    case throwXNeg
    case throwYPos
    case throwYNeg
    case throwZPos
    case throwZNeg
}

/// Shared state: SwiftUI sets throwCommand, AR view controller reads and applies then clears.
final class ARControllerState: ObservableObject {
    @Published var throwCommand: ThrowCommand?
    /// Ball restitution (bounciness), 0...1. Used by AR camera VC in physics.
    @Published var ballRestitution: Double = 0.75
    /// 球是否被抓住：true = 抓住（中心框红色），false = 未抓住（中心框灰色）
    @Published var ballIsHeld: Bool = true

    // MARK: - Challenge 1
    @Published var challenge1Active: Bool = false
    @Published var challenge1CaughtCount: Int = 0
    @Published var challenge1ShowIntroSheet: Bool = false
    @Published var challenge1ShowFailAlert: Bool = false
    @Published var challenge1ShowSuccessAlert: Bool = false
    @Published var challenge1FailMessage: String = ""

    // MARK: - Challenge 2
    @Published var challenge2Active: Bool = false
    /// Number of successful catches in Challenge 2
    @Published var challenge2CaughtCount: Int = 0
    @Published var challenge2ShowIntroSheet: Bool = false
    @Published var challenge2ShowFailAlert: Bool = false
    @Published var challenge2ShowSuccessAlert: Bool = false
    @Published var challenge2FailMessage: String = ""

    // MARK: - Lifetime catch record (outside challenges)
    @Published var lifetimeCatchStreak: Int = 0
    @Published var lifetimeCatchRecord: Int = 0

    /// 点击 Help 时设为 true，用于再次弹出教程
    @Published var showHelpTutorial: Bool = false

    /// 球在地上停留超过 1 秒时为 true，用于显示 "use reset button to play again."
    @Published var showResetHint: Bool = false
}

struct ContentView: View {
    @StateObject private var arState = ARControllerState()
    @State private var showOnboardingTutorial: Bool = true

    var body: some View {
        #if targetEnvironment(simulator)
        SimulatorPlaceholderView()
        #else
        ZStack {
            ARViewControllerRepresentable(arState: arState)
                .ignoresSafeArea()
            AROverlayView(arState: arState)
        }
        .sheet(isPresented: Binding(
            get: { showOnboardingTutorial || arState.showHelpTutorial },
            set: { if !$0 { showOnboardingTutorial = false; arState.showHelpTutorial = false } }
        )) {
            OnboardingTutorialView(isPresented: Binding(
                get: { showOnboardingTutorial || arState.showHelpTutorial },
                set: { if !$0 { showOnboardingTutorial = false; arState.showHelpTutorial = false } }
            ))
        }
        #endif
    }
}

// MARK: - Overlay: XYZ coordinate legend + Reset + throw direction buttons

struct AROverlayView: View {
    @ObservedObject var arState: ARControllerState

    var body: some View {
        ZStack {
            // 球在地上超过 1 秒时显示 reset 提示（居中）
            if arState.showResetHint {
                ZStack {
                    Color.clear
                    Text("use reset button to play again.")
                        .font(.headline)
                        .foregroundColor(.white)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 14)
                        .background(Color.black.opacity(0.7))
                        .cornerRadius(12)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .allowsHitTesting(false)
            }
            // 抓取区域：屏幕中央 50%；抓住时红色，未抓住时灰色
            GeometryReader { geo in
                Rectangle()
                    .stroke(arState.ballIsHeld ? Color.red : Color.gray, style: StrokeStyle(lineWidth: 6, dash: [10, 8]))
                    .frame(width: geo.size.width * 0.5, height: geo.size.height * 0.5)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .allowsHitTesting(false)
            // 顶部：接住次数与记录 + Help
            VStack(spacing: 4) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("You caught \(arState.lifetimeCatchStreak) times.")
                        Text("Your record is \(arState.lifetimeCatchRecord) times.")
                    }
                    .font(.headline.monospacedDigit())
                    .foregroundColor(.white)
                    Spacer(minLength: 0)
                    Button(action: { arState.showHelpTutorial = true }) {
                        Label("Help", systemImage: "questionmark.circle.fill")
                            .font(.headline)
                            .foregroundColor(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Color.black.opacity(0.5))
                            .cornerRadius(10)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            // 底部：Reset 靠左，Challenge 1/2 居中，Quit 靠右（进行中时）；无磨砂条，贴屏幕最下方
            VStack(spacing: 8) {
                if arState.challenge1Active {
                    Text("Caught: \(arState.challenge1CaughtCount) / 10")
                        .font(.headline.monospacedDigit())
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.black.opacity(0.6))
                        .cornerRadius(8)
                }
                if arState.challenge2Active {
                    Text("Catches: \(arState.challenge2CaughtCount) / 10 · move > 0.25 m each time")
                        .font(.headline.monospacedDigit())
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.black.opacity(0.6))
                        .cornerRadius(8)
                }
                HStack(spacing: 12) {
                    Button(action: { arState.throwCommand = .reset }) {
                        Label("Reset", systemImage: "arrow.counterclockwise")
                            .font(.headline)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(Color.blue.opacity(0.8))
                            .foregroundColor(.white)
                            .cornerRadius(10)
                    }
                    .disabled(arState.challenge1Active || arState.challenge2Active)
                    .opacity((arState.challenge1Active || arState.challenge2Active) ? 0.4 : 1.0)
                    .buttonStyle(.plain)
                    Spacer(minLength: 0)
                    Button(action: {
                        arState.challenge1CaughtCount = 0
                        arState.challenge1ShowIntroSheet = true
                    }) {
                        Text("Challenge 1")
                            .font(.headline)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 10)
                            .background(Color.orange.opacity(0.9))
                            .foregroundColor(.white)
                            .cornerRadius(10)
                    }
                    .buttonStyle(.plain)
                    Button(action: {
                        arState.challenge2CaughtCount = 0
                        arState.challenge2ShowIntroSheet = true
                    }) {
                        Text("Challenge 2")
                            .font(.headline)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 10)
                            .background(Color.purple.opacity(0.9))
                            .foregroundColor(.white)
                            .cornerRadius(10)
                    }
                    .buttonStyle(.plain)
                    Spacer(minLength: 0)
                    Button(action: {
                        arState.challenge1Active = false
                        arState.challenge2Active = false
                    }) {
                        Text("Quit Challenge")
                            .font(.headline)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(Color.red.opacity(0.9))
                            .foregroundColor(.white)
                            .cornerRadius(10)
                    }
                    .buttonStyle(.plain)
                    .disabled(!arState.challenge1Active && !arState.challenge2Active)
                    .opacity((arState.challenge1Active || arState.challenge2Active) ? 1.0 : 0.4)
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity)
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .allowsHitTesting(true)
        .sheet(isPresented: $arState.challenge1ShowIntroSheet) {
            Challenge1IntroView(arState: arState)
        }
        .alert("Challenge Failed", isPresented: $arState.challenge1ShowFailAlert) {
            Button("OK", role: .cancel) {
                arState.challenge1ShowFailAlert = false
            }
        } message: {
            Text(arState.challenge1FailMessage)
        }
        .alert("Challenge Complete!", isPresented: $arState.challenge1ShowSuccessAlert) {
            Button("OK", role: .cancel) {
                arState.challenge1ShowSuccessAlert = false
            }
        } message: {
            Text("You caught the ball 10 times without a second bounce. Well done!")
        }
        .sheet(isPresented: $arState.challenge2ShowIntroSheet) {
            Challenge2IntroView(arState: arState)
        }
        .alert("Challenge 2 Failed", isPresented: $arState.challenge2ShowFailAlert) {
            Button("OK", role: .cancel) {
                arState.challenge2ShowFailAlert = false
            }
        } message: {
            Text(arState.challenge2FailMessage)
        }
        .alert("Challenge 2 Complete!", isPresented: $arState.challenge2ShowSuccessAlert) {
            Button("OK", role: .cancel) {
                arState.challenge2ShowSuccessAlert = false
            }
        } message: {
            Text("You cleared Challenge 2 with clean single bounces and enough movement. Great job!")
        }
    }
}
struct Challenge1IntroView: View {
    @ObservedObject var arState: ARControllerState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.opacity(0.4)
                    .ignoresSafeArea()
                VStack(alignment: .leading, spacing: 20) {
                    Text("Try to catch the bounce ball 10 times (and it should not bounce a second time).")
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Caught: \(arState.challenge1CaughtCount) / 10")
                        .font(.title2.monospacedDigit())
                        .frame(maxWidth: .infinity)
                    Spacer(minLength: 0)
                }
                .padding(24)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .padding(24)
            }
            .navigationTitle("Challenge 1")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Start") {
                        arState.challenge1CaughtCount = 0
                        arState.challenge1Active = true
                        arState.challenge2Active = false
                        arState.throwCommand = .reset
                        dismiss()
                    }
                }
            }
        }
    }
}

struct Challenge2IntroView: View {
    @ObservedObject var arState: ARControllerState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.opacity(0.4)
                    .ignoresSafeArea()
                VStack(alignment: .leading, spacing: 20) {
                    Text("Goal: catch the ball 10 times.")
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Rules:")
                        .font(.body.weight(.semibold))
                    Text("• On each throw the ball is allowed to touch the floor only once. If it bounces on the floor a second time, the challenge fails.")
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("• The counter increases every time you successfully catch the ball again.")
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("• For every throw, the distance between where you release the ball and where you catch it next must be greater than 0.25 m. If you move less than 0.25 m, the challenge fails.")
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Catches: \(arState.challenge2CaughtCount) / 10")
                        .font(.title2.monospacedDigit())
                        .frame(maxWidth: .infinity)
                    Spacer(minLength: 0)
                }
                .padding(24)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .padding(24)
            }
            .navigationTitle("Challenge 2")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Start") {
                        arState.challenge1Active = false
                        arState.challenge2Active = true
                        arState.challenge2CaughtCount = 0
                        arState.throwCommand = .reset
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Onboarding tutorial (step 1…7 → Next…Next → Got it on step 7)

struct OnboardingTutorialView: View {
    @Binding var isPresented: Bool
    @State private var currentStep: Int = 1

    var body: some View {
        NavigationStack {
            Group {
                switch currentStep {
                case 1:
                    OnboardingStepView(
                        imageName: "video_1",
                        title: "1. Stand up and find an open space.",
                        subtitle: "Make sure there is enough room around you so you can safely move and catch the ball."
                    )
                case 2:
                    OnboardingStepView(
                        imageName: "point_ground",
                        title: "2. Point your iPad to the ground.",
                        subtitle: "When the green square shows up, the floor has been detected and you are ready."
                    )
                case 3:
                    OnboardingStepView(
                        cyclingImageNames: ["video_1", "video_2", "video_3", "video_4", "video_5", "video_6", "video_7", "video_8"],
                        title: "3. Cast your iPad to the ground to throw the ball.",
                        subtitle: "Cast your iPad to the ground to throw the ball. The ball will bounce on the ground."
                    )
                case 4:
                    OnboardingStepView(
                        imageName: "red",
                        title: "4. Use the red frame to catch the ball.",
                        subtitle: "When the center frame is red, you are holding the ball. Move and release to throw. Red frame means holding the ball."
                    )
                case 5:
                    OnboardingStepView(
                        imageName: "gray",
                        title: "5. Gray frame — ready to catch.",
                        subtitle: "When the center frame is gray, the ball is in the air. Catch it in the frame to hold again."
                    )
                default:
                    OnboardingStepView(
                        titleOnly: "6. You can only catch the ball if",
                        subtitle: "",
                        customSubtitleView: AnyView(
                            VStack(alignment: .leading, spacing: 16) {
                                (Text("1. Ball is in the ") + Text("red frame").foregroundColor(.red) + Text(".\n2. Ball is ") + Text("<25 cm").foregroundColor(.red) + Text(" to the iPad."))
                                    .font(.title2.weight(.semibold))
                                    .foregroundColor(.primary)
                                Text("Use reset button to reset the ball.")
                                    .font(.title2.weight(.semibold))
                                    .foregroundColor(.primary)
                                // Reset 按钮示意图（与游戏中样式一致）
                                Label("Reset", systemImage: "arrow.counterclockwise")
                                    .font(.headline)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 10)
                                    .background(Color.blue.opacity(0.8))
                                    .foregroundColor(.white)
                                    .cornerRadius(10)
                                    .fixedSize()
                            }
                        )
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 32)
            .padding(.vertical, 20)
            .navigationTitle("How to start")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    if currentStep < 6 {
                        Button("Next") {
                            currentStep += 1
                        }
                    } else {
                        Button("Got it") {
                            isPresented = false
                        }
                    }
                }
            }
        }
    }
}

private struct OnboardingStepView: View {
    var imageName: String?
    var systemImage: String?
    /// 步骤 3：多张图片每 0.3 秒循环轮播
    var cyclingImageNames: [String]? = nil
    /// 仅文字步骤（如步骤 6）：只显示标题与副标题，不显示图片
    var titleOnly: String? = nil
    var title: String = ""
    var subtitle: String = ""
    /// 自定义副标题视图（与标题同字号、黑色，可含高亮）
    var customSubtitleView: AnyView? = nil

    private let mainImageMaxHeight: CGFloat = 320
    private let systemImageHeight: CGFloat = 320

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            if titleOnly == nil {
                if let names = cyclingImageNames, !names.isEmpty {
                    CyclingImageView(imageNames: names, interval: 0.3)
                        .frame(maxHeight: mainImageMaxHeight)
                        .frame(maxWidth: .infinity)
                        .clipped()
                        .cornerRadius(16)
                } else if let name = imageName {
                    Image(name)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: mainImageMaxHeight)
                        .frame(maxWidth: .infinity)
                        .clipped()
                        .cornerRadius(16)
                } else if let sys = systemImage {
                    Image(systemName: sys)
                        .font(.system(size: 100))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: systemImageHeight)
                }
            }
            Text(titleOnly ?? title)
                .font(.title2.weight(.semibold))
            if let custom = customSubtitleView {
                custom
            } else {
                Text(subtitle)
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
    }
}

/// 多张图片按固定间隔循环轮播（用于教程步骤 3）
private struct CyclingImageView: View {
    let imageNames: [String]
    let interval: TimeInterval

    var body: some View {
        TimelineView(.periodic(from: .now, by: interval)) { context in
            let index = Int(context.date.timeIntervalSinceReferenceDate / interval) % imageNames.count
            Image(imageNames[index])
                .resizable()
                .scaledToFit()
        }
    }
}

/// 模拟器占位：无相机/LiDAR 时显示说明与假数据，便于在 Xcode 模拟器调试 UI。
struct SimulatorPlaceholderView: View {
    private let simulatedFloor = 1.20
    private let simulatedWall = 2.00
    var body: some View {
        ZStack {
            Color.black.opacity(0.85)
                .ignoresSafeArea()
            VStack(spacing: 24) {
                Image(systemName: "camera.viewfinder")
                    .font(.system(size: 60))
                    .foregroundColor(.white.opacity(0.8))
                Text("AR Simulator")
                    .font(.title)
                    .foregroundColor(.white)
                Text("Camera and LiDAR are not available in the simulator. Run on a real iPad for the full AR experience.")
                    .font(.body)
                    .foregroundColor(.white.opacity(0.9))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Simulated distance (for UI test):")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.7))
                    Text("Floor: \(simulatedFloor, specifier: "%.2f") m")
                    Text("Wall: \(simulatedWall, specifier: "%.2f") m")
                }
                .font(.system(.body, design: .monospaced))
                .foregroundColor(.white)
                .padding()
                .background(Color.white.opacity(0.1))
                .cornerRadius(8)
            }
        }
    }
}
