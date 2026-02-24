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
        VStack {
            // Top: XYZ legend 右上角
            HStack(alignment: .top) {
                Spacer()
                XYZCoordinateLegend()
                    .padding(12)
            }
            .frame(maxWidth: .infinity)
            Spacer()
            // 弹性系数滑动杆
            VStack(alignment: .leading, spacing: 6) {
                Text("弹性系数: \(arState.ballRestitution, specifier: "%.2f")")
                    .font(.caption)
                    .foregroundColor(.white)
                Slider(value: $arState.ballRestitution, in: 0...1, step: 0.05)
                    .tint(.white)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
            .background(Color.black.opacity(0.5))
            .cornerRadius(10)
            .padding(.horizontal, 20)
            .padding(.bottom, 8)
            // Bottom: Reset only — ball appears in front and stays until you throw (accel > threshold)
            VStack(spacing: 12) {
                Button(action: { arState.throwCommand = .reset }) {
                    Label("Reset", systemImage: "arrow.counterclockwise")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Color.blue.opacity(0.8))
                        .foregroundColor(.white)
                        .cornerRadius(10)
                }
                .buttonStyle(.plain)
                Text("Tap Reset to place ball in front. Throw by moving iPad quickly (accel > threshold).")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.9))
            }
            .padding(16)
            .background(Color.black.opacity(0.5))
            .cornerRadius(12)
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
        }
        .allowsHitTesting(true)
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
