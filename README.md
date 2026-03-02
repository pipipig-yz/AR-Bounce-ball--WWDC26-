<p align="center">
  <strong>AR Bounce Ball</strong>
</p>
<p align="center">
  <a href="#%E4%B8%AD%E6%96%87">中文</a> · <a href="#english">English</a>
</p>

---

<div id="中文"></div>

## 中文

### 项目简介

**AR Bounce Ball** 是一款基于增强现实（AR）与 LiDAR 的弹力球游戏，面向 **Swift Student Challenge 2026（WWDC）** 开发。你可以在真实空间中用 iPad「扔」出虚拟小球，球会在检测到的地面与墙面上弹跳，你通过屏幕中央的抓取框接住球，完成挑战。

### 截图 / Screenshots

| 教程 · Tutorial | 游戏画面 · Gameplay |
|-----------------|---------------------|
| <img src="assets/tutorial.png" width="320" alt="How to start - 将 iPad 投向地面掷球" /> | <img src="assets/gameplay.png" width="320" alt="AR 球在红色抓取框内，Challenge 1 进行中" /> |
| 入门教程第三步：将 iPad 投向地面掷球，球会在地面弹跳。 | 游戏主界面：绿色弹力球、中央红色抓取框与接住次数、挑战按钮。 |

### Demo 演示视频

<img src="assets/demo.gif" width="640" alt="AR Bounce Ball 演示" style="max-width:100%;" />

### 技术栈

| 类别 | 技术 |
|------|------|
| **语言与框架** | Swift 6、SwiftUI、UIKit |
| **构建与平台** | Swift Package Manager（.swiftpm）、iOS 16.0+、iPad / iPhone |
| **AR 与 3D** | ARKit、SceneKit（ARSCNView）、LiDAR 场景与射线检测 |
| **物理与交互** | 自定义物理积分（重力、地面/墙碰撞、弹性系数）、Core Motion（加速度计检测「扔」的动作） |
| **能力与权限** | 相机（AR 画面）、离线运行、无网络依赖 |

### 开发初衷

这个项目源于 **Swift Student Challenge** 的参赛想法：把「在真实空间里扔球、接球」做成一个可玩的 AR 应用。

- **为什么做 AR 弹力球？**  
  希望把物理弹跳和真实空间结合起来——用 iPad 的 LiDAR 识别地面和墙，用加速度计感知「扔」的动作，让虚拟小球在现实场景里弹跳，既考验技术实现（AR、物理、传感器），又具备直观的玩法（接住、挑战模式）。

- **开发过程**  
  按照「AR 相机 → LiDAR 测距 → 放置 3D 球 → 扔球触发（Core Motion）→ 物理弹跳与碰撞 → 接球判定与挑战模式」的模块逐步实现，并在模拟器中用假数据调试 UI 与逻辑，在真机（带 LiDAR 的 iPad）上完成最终体验与验收。

- **目标**  
  在满足 Challenge 规范（离线、英文界面、资源内嵌、ZIP ≤ 25 MB）的前提下，做一个稳定、有趣、能展示 AR + 物理 + 传感器整合的 Student Challenge 作品。

### 如何运行

1. 使用 **Xcode 26+** 或 **Swift Playgrounds 4.6+** 打开项目根目录下的 `AR Bounce Ball.swiftpm`（或从仓库打开包含该包的目录）。
2. 选择 **真机**（推荐带 LiDAR 的 iPad Pro）运行，以使用完整 AR 与 LiDAR 功能。
3. 在模拟器上会进入「AR Simulator」占位界面，可调试 UI，但无真实相机与 LiDAR。

### 玩法简述

- **基础**：对准地面出现绿色方框后，将 iPad 向地面「甩」以抛出球；球弹起后，将球移入屏幕中央的红色/灰色框内即可接住。
- **Challenge 1**：连续接住 10 次，且球不能二次触地。
- **Challenge 2**：接住 10 次，且每次释放与接住的位置需移动超过 0.25 m（鼓励边走边玩）。

---

<div id="english"></div>

## English

### About

**AR Bounce Ball** is an augmented reality (AR) bounce-ball game built with **LiDAR** for the **Swift Student Challenge 2026 (WWDC)**. You throw a virtual ball in real space by moving your iPad; the ball bounces on detected floors and walls, and you catch it using the on-screen frame to complete challenges.

### Screenshots

| Tutorial | Gameplay |
|----------|----------|
| <img src="assets/tutorial.png" width="320" alt="How to start - cast iPad to the ground to throw" /> | <img src="assets/gameplay.png" width="320" alt="AR ball in red catch frame, Challenge 1 in progress" /> |
| Onboarding step 3: cast your iPad to the ground to throw; the ball bounces on the floor. | Main game view: green bounce ball, center catch frame, catch count, and challenge buttons. |

### Demo Video

<img src="assets/demo.gif" width="640" alt="AR Bounce Ball demo" style="max-width:100%;" />

### Tech Stack

| Category | Technologies |
|----------|--------------|
| **Language & UI** | Swift 6, SwiftUI, UIKit |
| **Build & Platform** | Swift Package Manager (.swiftpm), iOS 16.0+, iPad & iPhone |
| **AR & 3D** | ARKit, SceneKit (ARSCNView), LiDAR scene & raycasting |
| **Physics & Input** | Custom physics (gravity, floor/wall collision, restitution), Core Motion (accelerometer for throw detection) |
| **Capabilities** | Camera (AR feed), offline-only, no network |

### Why We Built It

The project started from the idea of submitting a **Swift Student Challenge** app that makes “throwing and catching a ball in real space” playable in AR.

- **Why an AR bounce ball?**  
  We wanted to combine real-world space with physics: use the iPad’s LiDAR for floor and walls, the accelerometer for the “throw” gesture, and let a virtual ball bounce in the room. That gave a clear gameplay goal (catch the ball, complete challenges) and a concrete technical scope (AR, physics, sensors).

- **How it was built**  
  We followed a step-by-step plan: AR camera → LiDAR distance reading → place 3D ball → throw trigger (Core Motion) → physics and collision → catch logic and challenge modes. UI and logic were debugged in the simulator with mock data; the full experience was finished on a real LiDAR-capable iPad.

- **Goal**  
  Deliver a stable, fun Student Challenge project that shows AR + physics + sensors integration while meeting the rules: offline, English UI, assets in the bundle, ZIP ≤ 25 MB.

### How to Run

1. Open the project with **Xcode 26+** or **Swift Playgrounds 4.6+** (open the repo and select the `AR Bounce Ball.swiftpm` package).
2. Run on a **real device** (LiDAR-capable iPad Pro recommended) for full AR and LiDAR.
3. In the simulator you’ll see an “AR Simulator” placeholder; the UI can be tested but camera and LiDAR are unavailable.

### Gameplay

- **Basics**: Point the iPad at the floor until a green square appears, then “throw” toward the ground to release the ball. When the ball bounces, move it into the center frame (red when holding, gray when ready to catch) to catch it.
- **Challenge 1**: Catch the ball 10 times in a row without it bouncing on the ground a second time.
- **Challenge 2**: Catch 10 times while moving: each release-to-catch must be more than 0.25 m apart (encourages walking while playing).

---

<p align="center">
  <a href="#%E4%B8%AD%E6%96%87">中文</a> · <a href="#english">English</a>
</p>
