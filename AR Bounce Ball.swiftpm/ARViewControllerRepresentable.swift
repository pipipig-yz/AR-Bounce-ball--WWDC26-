import SwiftUI
import UIKit

/// 将 AR 相机 ViewController 包装为 SwiftUI 视图，供 ContentView 使用。
struct ARViewControllerRepresentable: UIViewControllerRepresentable {
    @ObservedObject var arState: ARControllerState

    func makeUIViewController(context: Context) -> ARCameraViewController {
        let vc = ARCameraViewController()
        vc.arState = arState
        return vc
    }

    func updateUIViewController(_ uiViewController: ARCameraViewController, context: Context) {
        uiViewController.arState = arState
    }
}
