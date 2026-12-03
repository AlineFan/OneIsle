# Atlas Web Engine · 阶段 1：Little City 源码审计与裁剪集成方案

目标（来自 `one_thing_little_city_gpt.md`）：废弃 SwiftUI Canvas 手绘地图，把 `yaoderek/littlecity.io`（MIT）的 Three.js 手绘渲染引擎离线内嵌进 One Thing，通过 WKWebView 呈现地图；原生壳保留 SwiftUI/AppKit。

## 1. 仓库事实（vendor/littlecity，depth-1 clone，commit `20e20eb`）

- 纯前端静态应用：TypeScript + Three.js 0.187 + Vite，唯一运行时依赖是 `three` 和 `posthog-js`（分析，裁掉）。
- 渲染质感 100% 来自程序化生成 + 自研手绘着色器，没有任何贴图资产——这正是不能"临摹"的原因，也是必须内嵌引擎的原因。
- 世界模型：`SIZE_X × SIZE_Z = 48×48` 格，层高 `CELL_H=0.8`，海平面 `SEA_Y=0.4`（`src/core/grid.ts`）。**一个 town = 一张 48×48 的岛**，这是多领域群岛架构的核心约束（见 §3）。
- 应用入口 `src/app/main.ts`（742 行）：分享链接、论坛、autosave、音乐、统计条、i18n UI、analytics——全部是壳，地图引擎不需要。
- 渲染入口 `src/render/index.ts` `createTownView(canvas)`（1915 行管线：地形网格、水面、手绘轮廓、昼夜光照、接地阴影）。

### 渲染管线（为什么好看）

- 地形是**圆角梯田**而非方块台阶：角半径 0.5 + 每角随机缩减 0.1，轮廓点种子化抖动 0.045，没有任何尺直线（`src/gen/terrain/terrain.gen.ts`、`src/style/terrain.ts`）。
- 草地不是水彩是**铅笔画**：低频明暗斑驳 + meadow 深草块 + 小草 tick 笔触 + 7% 花点；沙地点刻；岩壁分层游走裂缝；沙草边界是噪声扰动的手绘等高线（`src/render/shaders/surface.ts` `pattern()`）。
- 海水 = 色层叠加：基色 `sea #a7d1f0`、深海斑块 `seaDeep #8fc0ea`、近岸"海图式"浅水等高线扰动；**无反射无折射**，全靠分层与笔触（surface.ts 海水分支）。
- 光照：固定光 `LIGHT≈(0.29,0.83,0.50)`，**5 档阶梯明暗**；暗部混冷紫 `(0.93,0.92,1.06)` 并叠排线（间距 5.5px、提笔斑驳）；接地阴影由顶视高度图推导，无 shadow map（`src/render/shaders/ground.ts`、`grade.ts`）。
- 背景是一张纸 `paper #f2ede3`，浮岛投软阴影（`slabShadow 0.16`）。
- 相机：正交等距，默认 yaw45/pitch35；`TownView` 提供 `pan/zoomBy/orbit/setCamera/screenToRay/worldToScreen`——平移缩放旋转和点击拾取的 API 全都现成。

### 昼夜与灯光

`src/life/signals.ts` `createSignals(seed)` + `hold('day'|'night'|…)` 定住时刻；`applyCalendar(signals, season, weather, settled)`（`src/life/season.ts`）控制季节天气。夜灯用 `GRADE.lamp/lampWarm`（render/index.ts:1233）。季节设 `spring` 即原厂"春意"色温基础。

### 建筑/绿地/节日

102 个 guide 条目（`src/guide/entries.ts`）即资产目录：高楼（clock-tower/steeple/observatory/keep/town-hall）、里程碑（lighthouse/barn/orchard/park）、成绩（shop/inn/greenhouse/watermill/boathouse/keepers-cottage…）、绿地（walled-garden/herb-garden/village-green/pocket-park/park/orchard）、节日（market-day/wedding/midwinter-festival/harvest-feast）。放置 = 在 world 里写 blocks/floors/edges，规则引擎（`src/rules/`）自动派生门窗、花箱、节庆装饰。

## 2. 裁剪方案（AtlasWebEngine）

新建 `AtlasWebEngine/`（项目内独立 Vite 工程，依赖指向 `vendor/littlecity/src`）：

**保留**：`core`、`terrain`、`gen`、`resolve`、`rules`、`render`、`life`（signals/season/runtime）、`style`、`scenario`（builder）、`guide/entries.ts`（资产目录）、`world`（编解码可参考）。

**裁掉**：`app/`（main/analytics/autosave/music/loader/towns/library）、`ui/`（界面、论坛、统计）、`forum/`、`server/`、`fly/`、`i18n` UI 部分、posthog-js、PWA/SEO 文件、`tools/` 中无关 CLI。

新入口 `AtlasWebEngine/src/main.ts`：极简 boot——建 canvas、`createTownView`、signals、life，暴露 `window.__atlas` 桥接对象；手势（拖动/双指缩放/点击）在 JS 侧捕获后直接调 camera API，点击经 `screenToRay` 求世界坐标回传 Swift。

## 3. 多领域群岛：关键架构决策

一个 town 只有一座 48×48 岛。One Thing 需要 N 个领域岛共处于一片海。三个候选：

| 方案 | 做法 | 风险 |
| --- | --- | --- |
| A · 单 renderer 多场景（推荐） | 一个 WebGL context，每领域一个 town scene，用 scissor viewport 分区渲染；海在平视连续，岛间移动=各 scene 相机同步平移 | 视口接缝处的海水噪声连续性要验证；交互坐标换算自己写 |
| B · 多 canvas CSS 布局 | 每领域一个 canvas/TownView，CSS transform 排布 | 4-6 个 WebGL context 接近浏览器上限；CSS 缩放模糊，性能差 |
| C · 拼接超大 world | 把多岛合并进一张放大的网格 | SIZE_X/Z 是全局常量，引擎手术大，48 格边界假设遍布代码 |

**阶段 2 先做去风险原型**：一个 WKWebView 页面内用方案 A 渲染 3 座岛 + 平移缩放 + 点击回传，验证可行性和性能后再全量替换原生地图。

## 4. AtlasBridge 协议（Swift ⇄ JS）

Swift → JS（`window.__atlas.invoke(json)`）：

```json
{"cmd":"syncWorld","domains":[{"id":"…","name":"…","seed":123,"green":0.42,"buildings":[{"id":"…","asset":"barn","cell":[20,20],"rot":1,"festive":true,"stage":"done"}]}],"active":"…","theme":"day"}
{"cmd":"focusDomain","id":"…"}            {"cmd":"setTheme","theme":"night"}
{"cmd":"setPlacement","asset":"cottage"}  {"cmd":"setCameraMode","mode":"mini|full"}
{"cmd":"expandDomain","id":"…","seed":456}
```

JS → Swift（`webkit.messageHandlers.atlas.postMessage`）：

```json
{"event":"ready"}
{"event":"select","type":"achievement|milestone|domain","id":"…"}
{"event":"mapClick","domainId":"…","cell":[22,21]}
{"event":"cameraEnd","center":[24,1,24],"zoom":1.6}
```

原则：Swift 是唯一事实源；JS 引擎无状态，每次 syncWorld 全量重建（resolve 管线本身按 hash 增量，成本低）。

## 5. 原生侧改造（阶段 4 详设，此处备忘）

- `LittleCityAtlasWebView.swift`：WKWebView + `loadFileURL`(Resources/LittleCityAtlas/dist) 离线加载；`WKScriptMessageHandler` 收事件；`evaluateJavaScript` 发指令。Mini 画框（灵动岛 136pt）与大地图窗口各持一个实例。
- 现有 `AchievementAtlas` 数据模型不动，加 `domain.seed`（已有）→ 每领域 `generateTerrain(seed)` 复现同一座岛；建筑坐标从 AtlasPoint 映射到 48 格 cell。
- 绿化度：已有 `grass` 成绩与领域 accent；引擎侧按 green% 在地形着色混入春绿（文档指定嫩绿 `#8FE060~#A2E870`、春绿 `#58BD4C`、深绿 `#2E853E`，替换 surface.ts 草色 ramp；初始荒芜=沙/裸土色）。

## 6. 合规

- MIT：已加 `THIRD_PARTY_LICENSES.md`（Little City by Derek Yao）。
- 仓库 pin 在 commit `20e20eb`；vendor 目录不改上游文件，裁剪只在 AtlasWebEngine 侧做（此前 /tmp 的精灵图导出工具即按此原则，已验证可行）。

## 7. 阶段 1 交付清单

- [x] vendor/littlecity 克隆（depth 1，commit `20e20eb`）
- [x] 源码结构与渲染管线审计（本文 §1）
- [x] 裁剪清单与新入口方案（§2）
- [x] 多岛架构候选与去风险原型定义（§3）
- [x] AtlasBridge 协议契约（§4）
- [x] THIRD_PARTY_LICENSES.md

**Gate**：阶段 2 开始前需确认方案 A（单 renderer 多场景）——先跑通 3 岛原型再动原生地图，避免一次性重写带来的交互回归。
