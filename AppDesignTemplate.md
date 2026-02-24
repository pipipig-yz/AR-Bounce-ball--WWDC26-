# WWDC App 设计文档（模板）

> 请在各小节下填写或修改内容。

---

## 1. 项目整体大纲

- **项目名称**：Hot Potato
- **一句话介绍**：用振动等烦人体验迫使用户放下手机的番茄钟
- **核心玩法/目标**：延长用户专注时间、不拿起手机。拿起手机会有惩罚，坚持不拿则有精神奖励（类似多邻国连胜）
- **目标用户**：ADHD 患者、学生、注意力容易分散的人群
- **与 WWDC 规范**：本地运行、ZIP ≤ 25MB、可于 Xcode 模拟、离线、界面英文（参见 [WWDCrequirement.md](WWDCrequirement.md)）

---

## 2. 界面说明（每个界面一组）

对每个界面重复下面结构，并填写内容。

---

### 界面一

- **界面名称**：定时界面
- **界面元素**
  - 背景、锅、土豆等角色
- **界面角色**
  - **锅**：静态角色，表面可左右滑动选取专注时长
  - **土豆**：主角。开始时在平台上；专注时跳入锅中；专注结束后跳出锅
  - **土豆伙伴**（胡萝卜、洋葱、大蒜等）：属性与土豆一致，用户达成目标后出现
- **功能**
  1. 在锅上选择专注时长并点击开始
  2. 土豆跳入锅中，开始专注
  3. **若用户在专注时间内拿起手机**（通过重力传感器与屏幕传感器检测）：
     - 屏幕显示暴躁的土豆表情（Hot Potato），手机震动、发声、闪光
     - 用户可选：① 放下手机继续专注；② 紧急情况（每日两次）；③ Excuse（每日三次）。选 Excuse 时给予小惩罚任务（如：拿着手机自转三圈、原地跳三下、做 5 个蹲起等）
  4. **若用户坚持完专注时间**：目标达成；用户拿起手机时，土豆等角色趴在屏幕上说 "Wow you are so focused"；角色从锅中跳出并走进盘子日历，对应变成日历上该日期的标记；若积攒角色多，则多角色一起出现
- **所需技术**
  - SwiftUI、重力/加速度传感器、定时器、触觉震动、闪光、音量播放、本地通知/提示

---

### 界面二

- **界面名称**：盘子日历
- **界面元素**
  - 日历（按日展示）、每日格子内的角色、背景为盘子
- **界面角色**
  - 每日格子内的角色：由界面一达成目标后「跳入」该日，代表当日完成记录
- **功能**
  - 展示历史专注记录；每日上的角色数量/种类反映当日完成情况与积攒的伙伴
- **所需技术**
  - SwiftUI、日历布局、本地持久化（如 UserDefaults 或 SwiftData）存储每日完成数据

---

---

# WWDC App Design Document (Template) — English

> Fill in or edit the content under each section.

---

## 1. Project Overview

- **Project name**: Hot Potato
- **One-line description**: A focus timer that uses vibration and other annoying feedback to push users to put down their phone
- **Core gameplay / goal**: Extend users’ focus time without picking up the phone. Picking up the phone triggers punishment; holding out gives mental rewards (e.g. Duolingo-style streaks)
- **Target users**: People with ADHD, students, and anyone who gets distracted easily
- **WWDC compliance**: Runs locally, ZIP ≤ 25MB, runnable in Xcode simulator, offline, UI in English (see [WWDCrequirement.md](WWDCrequirement.md))

---

## 2. Screen-by-Screen (per interface)

Repeat the structure below for each screen and fill in the content.

---

### Screen 1

- **Screen name**: Timer screen
- **Interface elements**
  - Background, pot, potato and other characters
- **Characters**
  - **Pot**: Static element; user swipes left/right on it to choose focus duration
  - **Potato**: Main character. Starts on a platform; jumps into the pot when focus starts; jumps out when focus ends
  - **Potato’s friends** (carrot, onion, garlic, etc.): Same behaviour as potato; appear when the user reaches a goal
- **Features**
  1. Choose focus duration on the pot and tap to start
  2. Potato jumps into the pot and focus begins
  3. **If the user picks up the phone during focus** (detected via accelerometer and screen sensors):
     - Screen shows an angry potato face (Hot Potato); phone vibrates, plays sound, and flashes
     - User can choose: ① Put phone down and continue; ② Emergency (twice per day); ③ Excuse (three times per day). Choosing Excuse gives a small penalty task (e.g. spin with phone 3 times, jump in place 3 times, 5 squats with phone, etc.)
  4. **If the user lasts the full focus time**: Goal completed; when they pick up the phone, the potato and friends appear on screen saying "Wow you are so focused"; characters jump out of the pot and land on the plate calendar as that day’s marker; multiple characters can appear if the user has collected many
- **Tech stack**
  - SwiftUI, accelerometer/gravity, timer, haptics, screen flash, audio playback, local notifications/alerts

---

### Screen 2

- **Screen name**: Plate calendar
- **Interface elements**
  - Calendar (day-by-day), characters inside each day cell, plate as background
- **Characters**
  - Characters in each day cell: they “jump in” from Screen 1 when the user completes a focus session; they represent that day’s completion record
- **Features**
  - Show focus history; number and type of characters per day reflect that day’s completions and collected friends
- **Tech stack**
  - SwiftUI, calendar layout, local persistence (e.g. UserDefaults or SwiftData) to store daily completion data



