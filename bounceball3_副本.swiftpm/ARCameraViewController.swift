import UIKit
import ARKit
import SceneKit
import SwiftUI
import CoreMotion

// MARK: - 物理碰撞类别（保证球与地面能正确碰撞）

private enum PhysicsCategory {
    static let ball: Int = 1 << 0
    static let floor: Int = 1 << 1
}

// MARK: - 测距结果（供 UI 与模拟器一致）

struct DistanceReading: Sendable {
    var toFloor: Float?
    var floorScreenPoint: CGPoint?
    var floorWorldPosition: SIMD3<Float>?
}

/// AR 相机 + LiDAR 测距（地面）、十字准星。
@MainActor
final class ARCameraViewController: UIViewController, ARSessionDelegate, ARSCNViewDelegate, SCNSceneRendererDelegate {

    private let arView = ARSCNView()
    private var groundCrosshairView: UIView!
    private var distanceLabel: UILabel!
    private var groundPlaneNode: SCNNode?

    /// 模块 3：AR 场景中的 3D 球（首帧放在相机前方，之后由手动积分+反弹驱动，与绿色地板一致）
    private var ballNode: SCNNode?
    private var hasPlacedInitialBall = false
    /// 小球速度（米/秒），每帧手动积分，不依赖 SceneKit 物理
    private var ballVelocity: SIMD3<Float> = SIMD3<Float>(0, 0, 0)
    private var lastUpdateTime: TimeInterval = 0
    /// 球是否处于「握持」状态：Reset 后为 true，球不动；加速度超阈值抛出后为 false
    private var ballIsHeld = true
    /// true = 握持时球跟随相机前方 spawn；false = 抓取后球跟随设备保持相对位置
    private var ballHeldFollowsSpawn = true
    /// 抓取后球在相机局部空间中的偏移（相机右=X 上=Y 前=Z），每帧用当前相机姿态变换到世界坐标
    private var caughtBallOffsetInCameraSpace: SIMD3<Float>?

    /// 模块 4：Core Motion 检测「扔」动作
    private let motionManager = CMMotionManager()
    /// 加速度超过此阈值（m/s²）时触发抛球
    private static let accelerationThrowThreshold: Double = 1
    /// 抛球时初速度大小（m/s），方向为世界系下的加速度方向
    private static let throwSpeedFromAccel: Float = 4.0
    /// 抛球方向：横向（X/Z）分量乘此系数再归一化，使球更偏竖直弹跳（0=纯竖直，1=原方向）
    private static let throwLateralScale: Float = 0.25
    /// 每帧横向速度阻尼，使飞行中侧向速度逐渐衰减（保留竖直 Y）
    private static let lateralDampingPerFrame: Float = 0.97

    /// 每帧更新，供 SwiftUI 或调试显示（可选）
    var onDistanceUpdate: (@Sendable (DistanceReading) -> Void)?

    /// 与 SwiftUI 共享：Reset / 沿 X/Y/Z 投掷命令
    weak var arState: ARControllerState?

    private var lastReading = DistanceReading()

    /// 上次有效的地板位置（射线未命中时仍用它做反弹，避免球一直下坠）
    private var lastKnownFloorPosition: SIMD3<Float>?

    /// 3D 坐标轴节点（X=红 Y=绿 Z=蓝，与 AR 世界系一致）
    private var axesNode: SCNNode?

    override func viewDidLoad() {
        super.viewDidLoad()
        arView.frame = view.bounds
        arView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        arView.session.delegate = self
        arView.delegate = self
        arView.scene = SCNScene()
        arView.scene.physicsWorld.gravity = SCNVector3(0, -9.8, 0)
        view.addSubview(arView)

        setupCrosshairs()
        setupDistanceLabel()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        startSession()
        startMotionUpdates()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        motionManager.stopDeviceMotionUpdates()
        arView.session.pause()
    }

    /// 模块 4：启动 Core Motion，用于检测甩动并显示加速度
    private func startMotionUpdates() {
        guard motionManager.isDeviceMotionAvailable else { return }
        motionManager.deviceMotionUpdateInterval = 1.0 / 60.0
        motionManager.startDeviceMotionUpdates(using: .xArbitraryZVertical, to: .main) { [weak self] motion, _ in
            // 数据在回调中更新，renderer 中通过 motionManager.deviceMotion 读取最新值
            _ = motion
            _ = self
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // 距离标签放左上角
        let margin: CGFloat = 16
        distanceLabel.frame = CGRect(x: margin, y: view.safeAreaInsets.top + margin, width: 240, height: 120)
    }

    private func setupCrosshairs() {
        groundCrosshairView = makeCrosshairView(color: .white)
        arView.addSubview(groundCrosshairView)
        groundCrosshairView.isHidden = true
    }

    private func makeCrosshairView(color: UIColor) -> UIView {
        let size: CGFloat = 28
        let v = UIView(frame: CGRect(x: 0, y: 0, width: size, height: size))
        v.isUserInteractionEnabled = false
        let lineWidth: CGFloat = 2
        let layer = CAShapeLayer()
        layer.strokeColor = color.cgColor
        layer.lineWidth = lineWidth
        let path = CGMutablePath()
        path.move(to: CGPoint(x: size / 2, y: 0))
        path.addLine(to: CGPoint(x: size / 2, y: size))
        path.move(to: CGPoint(x: 0, y: size / 2))
        path.addLine(to: CGPoint(x: size, y: size / 2))
        layer.path = path
        v.layer.addSublayer(layer)
        return v
    }

    private func setupDistanceLabel() {
        distanceLabel = UILabel()
        distanceLabel.numberOfLines = 0
        distanceLabel.font = .monospacedSystemFont(ofSize: 14, weight: .medium)
        distanceLabel.textColor = .white
        distanceLabel.backgroundColor = UIColor.black.withAlphaComponent(0.5)
        distanceLabel.layer.cornerRadius = 6
        distanceLabel.clipsToBounds = true
        distanceLabel.text = "Floor: —"
        view.addSubview(distanceLabel)
    }

    private func startSession() {
        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal]
        config.isAutoFocusEnabled = true
        if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
            config.sceneReconstruction = .mesh
        }
        arView.session.run(config, options: [.resetTracking, .removeExistingAnchors])
        arView.session.delegate = self
        // 用 renderer 回调每帧更新十字与交线
        (arView as SCNSceneRenderer).delegate = self
    }

    // MARK: - 射线与测距（单次射线，无 1cm 容差逻辑）

    private func performRaycasts(frame: ARFrame) -> DistanceReading {
        let cam = frame.camera
        let camPos = cam.transform.columns.3
        let origin = SIMD3<Float>(camPos.x, camPos.y, camPos.z)
        let worldDown = SIMD3<Float>(0, -1, 0)

        var reading = DistanceReading()

        let session = arView.session

        let groundQuery = ARRaycastQuery(origin: origin, direction: worldDown, allowing: .estimatedPlane, alignment: .horizontal)
        let groundResults = session.raycast(groundQuery)
        if let first = groundResults.first {
            let hitPos = SIMD3<Float>(first.worldTransform.columns.3.x, first.worldTransform.columns.3.y, first.worldTransform.columns.3.z)
            reading.toFloor = simd_length(hitPos - origin)
            reading.floorWorldPosition = hitPos
            let proj = arView.projectPoint(SCNVector3(hitPos.x, hitPos.y, hitPos.z))
            if proj.z > 0 && proj.z < 1 {
                reading.floorScreenPoint = CGPoint(x: CGFloat(proj.x), y: CGFloat(proj.y))
            }
        }

        lastReading = reading
        return reading
    }

    // MARK: - 十字准星位置（AR 坐标系 projectPoint，不随旋转跑偏）

    private func updateCrosshairs(reading: DistanceReading) {
        let crossSize: CGFloat = 28
        let half = crossSize / 2

        if let p = reading.floorScreenPoint {
            groundCrosshairView.isHidden = false
            groundCrosshairView.center = p
            groundCrosshairView.frame = CGRect(x: p.x - half, y: p.y - half, width: crossSize, height: crossSize)
        } else {
            groundCrosshairView.isHidden = true
        }
    }

    // MARK: - 地面 0.5m 平面（贴地，绿色）

    private static let planeSize: CGFloat = 0.5

    private func updateGroundPlane(reading: DistanceReading) {
        groundPlaneNode?.removeFromParentNode()
        groundPlaneNode = nil

        if let floorPos = reading.floorWorldPosition {
            let plane = SCNPlane(width: Self.planeSize, height: Self.planeSize)
            let mat = plane.firstMaterial!
            mat.diffuse.contents = UIColor.systemGreen
            mat.transparency = 0.5
            mat.isDoubleSided = true
            mat.writesToDepthBuffer = false
            mat.transparencyMode = .singleLayer
            let node = SCNNode(geometry: plane)
            node.renderingOrder = 100
            node.simdPosition = floorPos
            node.eulerAngles.x = -.pi / 2
            arView.scene.rootNode.addChildNode(node)
            groundPlaneNode = node
        }
    }

    /// 显示相机到地板、Ball→Floor、以及 Ball Y / Floor Y（同一世界坐标系，便于核对）。
    private func updateDistanceLabel(reading: DistanceReading, ballWorldPos: SIMD3<Float>? = nil) {
        var lines: [String] = []
        if let d = reading.toFloor { lines.append(String(format: "Floor: %.2f m", d)) }
        else { lines.append("Floor: —") }
        let floorPos = reading.floorWorldPosition ?? lastKnownFloorPosition
        let ballPos = ballWorldPos ?? ballNode?.simdPosition
        if let bp = ballPos, let fp = floorPos {
            let ballToFloor = bp.y - fp.y
            let r = Self.ballRadiusFloat
            let bounce = ballToFloor < r ? " [BOUNCE]" : ""
            lines.append(String(format: "Ball→Floor: %.3f m (r=%.2f)%@", ballToFloor, r, bounce))
            lines.append(String(format: "Ball Y: %.3f  Floor Y: %.3f", bp.y, fp.y))
        } else {
            lines.append("Ball→Floor: —")
            if let fp = floorPos { lines.append(String(format: "Floor Y: %.3f", fp.y)) }
        }
        distanceLabel.text = lines.joined(separator: "\n")
    }

    // MARK: - 模块 3：在 AR 里放一个球并固定位置（相机前方 1 米）

    private static let ballRadius: CGFloat = 0.05
    /// 小球初始/重置位置：相机前方此距离（米），靠近设备
    private static let ballDistanceInFront: Float = 0.35
    /// 模拟横向初速度标量（m/s），朝相机正前方
    private static let ballInitialSpeed: Float = 2.5
    private static let ballRestitution: CGFloat = 0.75

    /// 生成小球纹理：橙底 + 高光渐变，用于 diffuse
    private static func makeBallTexture() -> UIImage? {
        let size = CGSize(width: 256, height: 256)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            let rect = CGRect(origin: .zero, size: size)
            let center = CGPoint(x: rect.midX, y: rect.midY)
            let maxR = min(rect.width, rect.height) / 2
            let colors = [
                UIColor(red: 1.0, green: 0.6, blue: 0.2, alpha: 1).cgColor,
                UIColor(red: 0.9, green: 0.45, blue: 0.1, alpha: 1).cgColor
            ] as CFArray
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) else { return }
            ctx.cgContext.drawRadialGradient(
                gradient,
                startCenter: CGPoint(x: center.x - maxR * 0.3, y: center.y - maxR * 0.3),
                startRadius: 0,
                endCenter: center,
                endRadius: maxR,
                options: []
            )
            // 高光小圆（左上）
            let highlightRect = CGRect(x: size.width * 0.2, y: size.height * 0.15, width: size.width * 0.35, height: size.height * 0.35)
            UIColor.white.withAlphaComponent(0.5).setFill()
            ctx.cgContext.fillEllipse(in: highlightRect)
        }
    }

    private func placeBallIfNeeded(frame: ARFrame) {
        guard !hasPlacedInitialBall else { return }
        let cam = frame.camera.transform
        let camPos = SIMD3<Float>(cam.columns.3.x, cam.columns.3.y, cam.columns.3.z)
        let forward = -SIMD3<Float>(cam.columns.2.x, cam.columns.2.y, cam.columns.2.z)
        let len = simd_length(forward)
        guard len > 1e-6 else { return }
        let dir = forward / len
        let ballWorldPosition = camPos + Self.ballDistanceInFront * dir

        let sphere = SCNSphere(radius: Self.ballRadius)
        let mat = sphere.firstMaterial!
        mat.diffuse.contents = Self.makeBallTexture()
        mat.diffuse.wrapS = .repeat
        mat.diffuse.wrapT = .repeat
        mat.specular.contents = UIColor.white
        mat.specular.intensity = 1.2
        mat.shininess = 0.9
        mat.reflective.contents = UIColor.black.withAlphaComponent(0.3)
        mat.reflective.intensity = 0.4
        let node = SCNNode(geometry: sphere)
        node.name = "ball"
        node.simdPosition = ballWorldPosition
        node.physicsBody = nil

        ballVelocity = SIMD3<Float>(0, 0, 0)
        ballIsHeld = true

        arView.scene.rootNode.addChildNode(node)
        ballNode = node
        hasPlacedInitialBall = true
        addAxesNode(at: ballWorldPosition)
    }

    // MARK: - 3D 坐标轴（X=红 Y=绿 Z=蓝，与 ARKit 世界系一致：Y 上 X 右 Z 朝相机）

    private static let axesLength: Float = 0.15
    private static let axesRadius: CGFloat = 0.004

    private func addAxesNode(at position: SIMD3<Float>) {
        axesNode?.removeFromParentNode()
        let parent = SCNNode()
        parent.simdPosition = position
        parent.name = "axes"

        let xAxis = SCNNode(geometry: SCNCylinder(radius: Self.axesRadius, height: CGFloat(Self.axesLength)))
        xAxis.geometry?.firstMaterial?.diffuse.contents = UIColor.red
        xAxis.simdPosition = SIMD3<Float>(Self.axesLength / 2, 0, 0)
        xAxis.simdOrientation = simd_quatf(angle: .pi / 2, axis: SIMD3<Float>(0, 0, 1))
        parent.addChildNode(xAxis)

        let yAxis = SCNNode(geometry: SCNCylinder(radius: Self.axesRadius, height: CGFloat(Self.axesLength)))
        yAxis.geometry?.firstMaterial?.diffuse.contents = UIColor.green
        yAxis.simdPosition = SIMD3<Float>(0, Self.axesLength / 2, 0)
        parent.addChildNode(yAxis)

        let zAxis = SCNNode(geometry: SCNCylinder(radius: Self.axesRadius, height: CGFloat(Self.axesLength)))
        zAxis.geometry?.firstMaterial?.diffuse.contents = UIColor.blue
        zAxis.simdPosition = SIMD3<Float>(0, 0, Self.axesLength / 2)
        zAxis.simdOrientation = simd_quatf(angle: -.pi / 2, axis: SIMD3<Float>(1, 0, 0))
        parent.addChildNode(zAxis)

        arView.scene.rootNode.addChildNode(parent)
        axesNode = parent
    }

    // MARK: - 处理 Reset / 沿轴投掷

    private func applyThrowCommand(_ command: ThrowCommand, frame: ARFrame) {
        guard let ball = ballNode else { return }
        let cam = frame.camera.transform
        let camPos = SIMD3<Float>(cam.columns.3.x, cam.columns.3.y, cam.columns.3.z)
        let forward = -SIMD3<Float>(cam.columns.2.x, cam.columns.2.y, cam.columns.2.z)
        let len = simd_length(forward)
        guard len > 1e-6 else { return }
        let dir = forward / len
        let spawnPos = camPos + Self.ballDistanceInFront * dir
        let speed = Self.ballInitialSpeed

        ball.simdPosition = spawnPos
        axesNode?.simdPosition = spawnPos
        switch command {
        case .reset:
            ballVelocity = SIMD3<Float>(0, 0, 0)
            ballIsHeld = true
            ballHeldFollowsSpawn = true
            caughtBallOffsetInCameraSpace = nil
        case .throwXPos:  ballVelocity = SIMD3<Float>(speed, 0, 0); ballIsHeld = false
        case .throwXNeg:  ballVelocity = SIMD3<Float>(-speed, 0, 0); ballIsHeld = false
        case .throwYPos:  ballVelocity = SIMD3<Float>(0, speed, 0); ballIsHeld = false
        case .throwYNeg:  ballVelocity = SIMD3<Float>(0, -speed, 0); ballIsHeld = false
        case .throwZPos:  ballVelocity = SIMD3<Float>(0, 0, speed); ballIsHeld = false
        case .throwZNeg:  ballVelocity = SIMD3<Float>(0, 0, -speed); ballIsHeld = false
        }
    }

    // MARK: - 手动积分 + 地板反弹（与绿色地板一致，不依赖 SceneKit 物理）

    private static let ballRadiusFloat: Float = Float(ballRadius)
    private static let gravity: Float = 9.8

    /// 每帧：重力积分 + 地板反弹，更新球位置与 ballVelocity；球位置与绿色地板同一坐标系。
    private func stepBallPhysics(reading: DistanceReading, time: TimeInterval) {
        guard let ball = ballNode else { return }
        var pos = ball.simdPosition
        var vel = ballVelocity
        let r = Self.ballRadiusFloat
        let rest = Float(arState?.ballRestitution ?? Double(Self.ballRestitution))

        var dt = Float(time - lastUpdateTime)
        if lastUpdateTime <= 0 || dt <= 0 || dt > 0.5 { dt = 1 / 60 }
        lastUpdateTime = time

        vel.y -= Self.gravity * dt
        pos += vel * dt

        // 地面反弹：与地面平面相交则校正位置并反射法向速度（带恢复系数）
        let floorPos = reading.floorWorldPosition ?? lastKnownFloorPosition
        if let fp = floorPos {
            let distToFloor = pos.y - fp.y
            if distToFloor < r {
                pos.y = fp.y + r
                vel.y = max(0, -rest * vel.y)
            }
        }

        vel.x *= Self.lateralDampingPerFrame
        vel.z *= Self.lateralDampingPerFrame

        ball.simdPosition = pos
        ballVelocity = vel
    }

    /// 抓取判定：设备到球距离小于此值且在视野内则视为抓取（米）
    private static let ballCatchDistance: Float = 0.35

    /// 球的世界坐标是否在相机视野内；抓取要求：球心在屏幕中央 50% 区域内，且在相机前方
    private func isBallInFOV(ballWorldPos: SIMD3<Float>, frame: ARFrame) -> Bool {
        let proj = arView.projectPoint(SCNVector3(ballWorldPos.x, ballWorldPos.y, ballWorldPos.z))
        let b = arView.bounds
        guard proj.z > 0, proj.z < 1 else { return false }
        let px = CGFloat(proj.x), py = CGFloat(proj.y)
        let margin: CGFloat = 0.25
        guard px >= b.width * margin, px <= b.width * (1 - margin),
              py >= b.height * margin, py <= b.height * (1 - margin) else { return false }
        let cam = frame.camera.transform
        let camPos = SIMD3<Float>(cam.columns.3.x, cam.columns.3.y, cam.columns.3.z)
        let forward = -SIMD3<Float>(cam.columns.2.x, cam.columns.2.y, cam.columns.2.z)
        let toBall = ballWorldPos - camPos
        return simd_dot(simd_normalize(forward), simd_normalize(toBall)) > 0.3
    }

    /// 相机正前方放球位置（世界坐标）
    private func ballSpawnPosition(frame: ARFrame) -> SIMD3<Float>? {
        let cam = frame.camera.transform
        let camPos = SIMD3<Float>(cam.columns.3.x, cam.columns.3.y, cam.columns.3.z)
        let forward = -SIMD3<Float>(cam.columns.2.x, cam.columns.2.y, cam.columns.2.z)
        let len = simd_length(forward)
        guard len > 1e-6 else { return nil }
        return camPos + Self.ballDistanceInFront * (forward / len)
    }

    /// 将设备系加速度（Core Motion userAcceleration）转为 AR 世界系：相机右=col0，上=col1，前=-col2
    private func deviceAccelerationToWorld(deviceAccel: CMAcceleration, cameraTransform: simd_float4x4) -> SIMD3<Float> {
        let r = SIMD3<Float>(Float(cameraTransform.columns.0.x), Float(cameraTransform.columns.0.y), Float(cameraTransform.columns.0.z))
        let u = SIMD3<Float>(Float(cameraTransform.columns.1.x), Float(cameraTransform.columns.1.y), Float(cameraTransform.columns.1.z))
        let f = -SIMD3<Float>(Float(cameraTransform.columns.2.x), Float(cameraTransform.columns.2.y), Float(cameraTransform.columns.2.z))
        return Float(deviceAccel.x) * r + Float(deviceAccel.y) * u + Float(deviceAccel.z) * f
    }

    // MARK: - SCNSceneRendererDelegate（每帧更新）

    nonisolated func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        Task { @MainActor in
            guard let frame = arView.session.currentFrame else { return }
            placeBallIfNeeded(frame: frame)
            if let cmd = arState?.throwCommand {
                applyThrowCommand(cmd, frame: frame)
                arState?.throwCommand = nil
            }

            let camTransform = frame.camera.transform
            if let dm = motionManager.deviceMotion {
                let ua = dm.userAcceleration
                let worldAccel = deviceAccelerationToWorld(deviceAccel: ua, cameraTransform: camTransform)
                let mag = simd_length(worldAccel)
                let threshold = Float(Self.accelerationThrowThreshold)
                if ballIsHeld, ballNode != nil, mag >= threshold {
                    // 加速度绝对值超过阈值时，抛出方向为摄像头朝向（世界系）
                    let forward = -SIMD3<Float>(camTransform.columns.2.x, camTransform.columns.2.y, camTransform.columns.2.z)
                    let len = simd_length(forward)
                    let dir: SIMD3<Float>
                    if len > 1e-6 {
                        dir = forward / len
                    } else {
                        dir = SIMD3<Float>(0, 1, 0)
                    }
                    ballVelocity = Self.throwSpeedFromAccel * dir
                    ballIsHeld = false
                    caughtBallOffsetInCameraSpace = nil
                }
            }

            if ballIsHeld, let ball = ballNode {
                if ballHeldFollowsSpawn, let spawn = ballSpawnPosition(frame: frame) {
                    ball.simdPosition = spawn
                    axesNode?.simdPosition = spawn
                } else if let offset = caughtBallOffsetInCameraSpace {
                    // 抓取状态：球跟随设备，保持与设备的相对位置和距离
                    let cam = frame.camera.transform
                    let camPos = SIMD3<Float>(cam.columns.3.x, cam.columns.3.y, cam.columns.3.z)
                    let right = SIMD3<Float>(cam.columns.0.x, cam.columns.0.y, cam.columns.0.z)
                    let up = SIMD3<Float>(cam.columns.1.x, cam.columns.1.y, cam.columns.1.z)
                    let forward = -SIMD3<Float>(cam.columns.2.x, cam.columns.2.y, cam.columns.2.z)
                    let worldOffset = offset.x * right + offset.y * up + offset.z * forward
                    ball.simdPosition = camPos + worldOffset
                    axesNode?.simdPosition = ball.simdPosition
                }
            }

            let reading = performRaycasts(frame: frame)
            if reading.floorWorldPosition != nil { lastKnownFloorPosition = reading.floorWorldPosition }
            if !ballIsHeld {
                stepBallPhysics(reading: reading, time: time)
                // 抓取判定：球在设备 0.35m 内且在视野内则固定不动，直到下次加速度 > 1 再脱手
                if let ball = ballNode {
                    let camPos = SIMD3<Float>(frame.camera.transform.columns.3.x, frame.camera.transform.columns.3.y, frame.camera.transform.columns.3.z)
                    let dist = simd_length(ball.simdPosition - camPos)
                    if dist < Self.ballCatchDistance, isBallInFOV(ballWorldPos: ball.simdPosition, frame: frame) {
                        ballIsHeld = true
                        ballHeldFollowsSpawn = false
                        ballVelocity = SIMD3<Float>(0, 0, 0)
                        // 记录球在相机局部空间中的偏移，之后每帧用当前姿态变换，球随设备移动
                        let cam = frame.camera.transform
                        let toBall = ball.simdPosition - camPos
                        let right = SIMD3<Float>(cam.columns.0.x, cam.columns.0.y, cam.columns.0.z)
                        let up = SIMD3<Float>(cam.columns.1.x, cam.columns.1.y, cam.columns.1.z)
                        let forward = -SIMD3<Float>(cam.columns.2.x, cam.columns.2.y, cam.columns.2.z)
                        caughtBallOffsetInCameraSpace = SIMD3<Float>(simd_dot(right, toBall), simd_dot(up, toBall), simd_dot(forward, toBall))
                        axesNode?.simdPosition = ball.simdPosition
                    }
                }
            }
            updateCrosshairs(reading: reading)
            updateDistanceLabel(reading: reading, ballWorldPos: ballNode?.simdPosition)
            updateGroundPlane(reading: reading)
            onDistanceUpdate?(reading)
        }
    }

    // MARK: - ARSessionDelegate

    nonisolated func session(_ session: ARSession, didFailWithError error: Error) {
        Task { @MainActor in
            // 模块 7 可加失败提示
        }
    }
}
