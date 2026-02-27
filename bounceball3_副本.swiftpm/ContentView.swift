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
}

struct ContentView: View {
    @StateObject private var arState = ARControllerState()

    var body: some View {
        #if targetEnvironment(simulator)
        SimulatorPlaceholderView()
        #else
        ZStack {
            ARViewControllerRepresentable(arState: arState)
                .ignoresSafeArea()
            AROverlayView(arState: arState)
        }
        #endif
    }
}

// MARK: - Overlay: XYZ coordinate legend + Reset + throw direction buttons

struct AROverlayView: View {
    @ObservedObject var arState: ARControllerState

    var body: some View {
        ZStack {
            // 抓取区域：屏幕中央 50%；抓住时红色，未抓住时灰色
            GeometryReader { geo in
                Rectangle()
                    .stroke(arState.ballIsHeld ? Color.red : Color.gray, style: StrokeStyle(lineWidth: 6, dash: [10, 8]))
                    .frame(width: geo.size.width * 0.5, height: geo.size.height * 0.5)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .allowsHitTesting(false)
            VStack {
            // Top: XYZ legend + 弹性系数选项 右上角
            HStack(alignment: .top, spacing: 12) {
                Spacer()
                // 弹性系数选项（右侧）
                VStack(alignment: .trailing, spacing: 6) {
                    Text("弹性系数")
                        .font(.caption2)
                        .foregroundColor(.white.opacity(0.9))
                    HStack(spacing: 6) {
                        ForEach([0.7, 0.75, 0.8, 0.85], id: \.self) { value in
                            Button(action: { arState.ballRestitution = value }) {
                                Text(String(format: "%.2f", value))
                                    .font(.system(.caption, design: .monospaced))
                                    .foregroundColor(arState.ballRestitution == value ? .black : .white)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 5)
                                    .background(arState.ballRestitution == value ? Color.white : Color.white.opacity(0.3))
                                    .cornerRadius(6)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(8)
                .background(Color.black.opacity(0.5))
                .cornerRadius(8)
                XYZCoordinateLegend()
                    .padding(12)
            }
            .frame(maxWidth: .infinity)
            Spacer()
            // 左下角：Reset 按钮；最下方：Challenge 1 按钮
            HStack(alignment: .bottom) {
                Button(action: { arState.throwCommand = .reset }) {
                    Label("Reset", systemImage: "arrow.counterclockwise")
                        .font(.headline)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Color.blue.opacity(0.8))
                        .foregroundColor(.white)
                        .cornerRadius(10)
                }
                .buttonStyle(.plain)
                Spacer(minLength: 0)
            }
            .padding(.leading, 20)
            .padding(.bottom, 32)

            // 最底部：Challenge 1 按钮 + 进行中时显示计数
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
            }
            .frame(maxWidth: .infinity)
            .padding(.bottom, 24)
            }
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
    }
}

struct Challenge1IntroView: View {
    @ObservedObject var arState: ARControllerState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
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
            .navigationTitle("Challenge 1")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Start") {
                        arState.challenge1Active = true
                        dismiss()
                    }
                }
            }
        }
    }
}

struct XYZCoordinateLegend: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("World axes (AR)")
                .font(.caption2)
                .foregroundColor(.white.opacity(0.9))
            HStack(spacing: 12) {
                AxisLabel(axis: "X", color: .red)   // right
                AxisLabel(axis: "Y", color: .green) // up
                AxisLabel(axis: "Z", color: .blue)  // toward you
            }
            Text("Y ↑  X →  Z ⊙")
                .font(.system(.caption2, design: .monospaced))
                .foregroundColor(.white.opacity(0.7))
        }
        .padding(8)
        .background(Color.black.opacity(0.5))
        .cornerRadius(8)
    }
}

struct AxisLabel: View {
    let axis: String
    let color: Color
    var body: some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(axis).font(.caption).fontWeight(.medium).foregroundColor(.white)
        }
    }
}

struct ThrowAxisButton: View {
    let title: String
    let color: Color
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(color.opacity(0.85))
                .cornerRadius(8)
        }
        .buttonStyle(.plain)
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
