# Little City 离线地图：海面、数据桥接与原生嵌入

2026-12-03 · One Thing 0.5.0（37）

## 本次交付

接续阶段 1 与三 Canvas 原型，本次完成所列的三个下一步：统一海面、syncWorld 实装、WKWebView 嵌入。**不是五阶段全部完成，也不是阶段 2 所有美术映射已验收。**

- 一个页面只有一个 Canvas / WebGLRenderer。海面绘制一次；可见领域复用原版 TownView 的独立离屏目标，再以透明背景合成到同一画面。消除了原型每岛纸背景/海面的矩形拼缝。没有把上游所有岛屿强行塞进固定 48×48 的世界。
- `AtlasBridgeWorld` 映射真实领域、目标、独立里程碑、已放置成绩和旧版城镇物件；待放置成绩不会提前出现。保留原生 UUID、世界坐标、任务绑定、保存事务和旧存档格式。
- 领域沿用 Swift 的轮廓与位置，采样到上游地形网格；荒漠使用沙地，有专注/成绩落点时局部绿化。生成地形、建筑、树木、海水、昼夜灯光、旗帜/花环/彩灯均来自上游源码。
- 钟楼配完整广场，谷仓配农田，确保上游角色规则确实生效；独立里程碑暂统一用灯塔。新成绩挂原版彩旗/花环，夜间换彩灯串。
- 保留屋顶换色和矩形建筑旋转。按新版要求，新成绩始终带节庆装饰；移除了不再生效的旧节庆总开关。
- 保留独立启程点、目标路线与领域名称。路线是功能标记覆盖层，不是新增的美术地形。
- 完整地图与面板小地图都使用 `LittleCityAtlasWebView`；工具栏、编辑器、检查器、悬浮文字仍是原生 SwiftUI。小地图点击展开大地图；完整地图拖动平移、滚轮缩放，Option/右键拖动旋转。
- 点击回传使用真实地形高度的射线交点再逆变换回 Swift 坐标；原生仍验证陆地占地/重叠和对象关联，保存成功才更新界面。
- 页面 CSP 禁止联网，WK 使用非持久化网站数据、仅允许本地入口导航，释放时移除脚本处理器。不可见页面暂停动画，静态首帧仍可渲染；完整地图限 30fps、小地图限 12fps，减少动态效果时停止时间推进。实际帧率依赖机器与可见岛数，未做长期性能验收。

## 协议 v1

Swift → `window.__atlas.invoke(JSON string)`：

| cmd | 参数 |
| --- | --- |
| syncWorld | world: version / origin / domains / active / theme |
| setCamera | point: 原生坐标 [x,y]，zoom: 原生相机缩放 |
| focusDomain | id |
| setTheme | day / night |
| setCameraMode | mini / full |
| setPlacement | enabled |
| setReducedMotion | enabled |

JS → `window.webkit.messageHandlers.atlas.postMessage`：ready、synced、select、hover、mapClick、domainClick、cameraEnd、openMap、error。

实体沿用旧数据命名：`milestone` 是目标，`checkpoint` 是独立里程碑；没有为重命名业务术语而改动持久化 ID。hover 的 screen 是 WebView 内 CSS 像素，point 始终是 Swift 的地图坐标。

## 构建与复现

原版引擎固定在 `20e20eb8ad312294a5ae8ed83c65f14656f94f4d`。上游 `src/` 未修改；兼容多岛合成的改动集中于 `AtlasWebEngine/atlas-adapter.ts`，替换点不匹配即构建失败。`prepare.mjs` 把入口复制到 vendor 内，保证上游绝对路径 glob 能发现规则。vendor 检出、node_modules 和 dist 不入主项目 Git。

首次开发环境：

```sh
zsh Scripts/setup-atlas-web.sh
```

日常验证/打包：

```sh
npm --prefix AtlasWebEngine run typecheck
npm --prefix AtlasWebEngine test
npm --prefix AtlasWebEngine run build
node AtlasWebEngine/tests/render.mjs
swift test
zsh Scripts/build-app.sh
```

前端测试复用固定 vendor package-lock 中的 Vitest / Playwright。浏览器测试需要已安装对应 Chromium（`cd vendor/littlecity && npx playwright install chromium`）。SwiftPM 可直接使用已提交的单文件 HTML；打包脚本则先重新构建前端，再复制到 App Resources 与 SwiftPM bundle，避免使用旧页面。

## 已验证

- `npm run typecheck` / `npm run build`：通过，单文件 HTML 约 2.65 MB，public 音乐/视频等无关文件未打包。
- Vitest 6 项：坐标往返、荒芜/局部/完整绿化、多域数据隔离、非法消息、真实钟楼/谷仓角色、原版日夜节庆装饰。
- Chromium file://：真实首帧、单 Canvas、零 HTTP 请求、昼夜、选中/悬浮、3 倍缩放下放置回传、删除同步；截图及结果位于 `.impeccable/review/web-engine/`。
- 原生 XCTest 98 项：包含真实 WKWebView 离线 ready/sync、首帧、选中、点击陆地、原生里程碑保存/重启、后续新增/删除的 Swift→JS 同步。使用独立临时存档，未读写正式用户数据。
- 当前仓库是 Swift Package，没有 .xcodeproj；原生构建/测试使用 `swift build` / `swift test`。不把它描述为已运行 xcodebuild 测试。

## 后续阶段的明确边界

1. 完整目标高楼目录、里程碑灯塔/谷仓/果园三选一，以及所有资产的原生选择器尚未补齐；当前继续兼容已有 kind。
2. 目标/里程碑的地基→在建→落成视觉、原版乡间小道/石桥自动连接仍待做。现有目标进度、手动完成、编辑与删除正常保留；当前显示完整建筑，进度在原生描述中展示。
3. 统一海面保留上游水面着色与时间动画，但原型局部近岸泡沫/河道水层暂未合并；不能称为水体效果百分之百原样。
4. 领域是 48×48 分块采样，建筑位置在显示层量化到格子；高密度旧城镇可能出现建筑合并/占地相邻问题，需要后续独立实例资产层处理。Swift 保存坐标未改变。
5. 花种/树种目前复用上游基本 tree/garden 配方，还未逐类对应完整园艺资产库；完整新面板里程碑卡与五阶段全链路验收未完成。
