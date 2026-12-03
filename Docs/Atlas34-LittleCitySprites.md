# Atlas 34：Little City 上游精灵图接入（0.4.17）

0.4.16 用上游三角网格在本地投影绘制谷仓、灯塔，用户判定与 Little City 原画差距大。本次改为直接驱动上游仓库的真实渲染管线（Three.js 场景 + 昼夜光照），导出带透明背景的 PNG 精灵图接入地图，禁止手绘。

## 导出管线（/tmp/littlecity，上游克隆，锁定 commit `3b2029e`）

- `tools/sprite/main.ts`：新增精灵图导出页。渲染 guide 条目的配方小镇，与「同地形、保留 floors、无建筑」的空场景逐像素差分抠图；alpha 曲线 `(d-16)/55`（d 含 alpha 通道差，白墙对透明天空靠 alpha 差保留）；输出紧贴 alpha bbox 裁剪的 PNG 和配方中心柱的画面分数锚点。
- `export_sprites.mjs`：Playwright 驱动，`node export_sprites.mjs <outDir> <id...>`，每个 id 导昼/夜两张。
- 过滤规则：`D24.` 地表杂物、`D35.` 节庆装饰（ wreath/灯串是 12 月日历自动挂的，不能烘进贴图）、烟雾/光束/尘环等瞬态道具、移动 actor；`veg-patch`/`woodpile`/`flower-box` 这类单独抠出后读作黑团的静物也剔除；doorstep 道具的 `pots/barrel/bicycle` 参数清零（门口花盆是黑团的真正来源）。
- 新增两个仅导出用的 guide 条目（不进官方 guide）：
  - `sprite-cottage`：平地独栋小屋（`b.house(20,20,{w:2,color:2})`），替代 lookout-cottage（画布含山丘占比小）和 keepers-cottage（配方自带灯塔，地图上像两座灯塔）。
  - `sprite-barn`：只要谷仓长屋（`b.house(20,20,{w:4,d:2,color:0})`，seed 7201 选出红屋顶+木墙风格），替代官方 barn 配方（附带农舍，是双建筑农庄）。

## App 接入

| 文件 | 改动 |
| --- | --- |
| Sources/OneThingCore/Resources/lc-*.png | 9 个 id × 昼夜共 18 张（最长边 640px），命名 `lc-<id>-day|night.png` |
| Sources/OneThingCore/Resources/lc-anchors.json | 18 个锚点（配方中心柱在图中的分数坐标），导出脚本生成 |
| Sources/OneThingCore/LittleCityArt.swift | `spriteIDs`：cottage→sprite-cottage、barn→sprite-barn、lighthouse→lighthouse、tower→folly-tower、hall→town-hall；`spriteHeights`（unit=22 时点高）cottage 52、barn 50、lighthouse 62、tower 56、hall 54；按 `高度*(unit/22)/图高` 缩放、按锚点落位；加载顺序 Bundle.module→Bundle.main→文件系统回退；无精灵的（mill 等）继续走网格渲染 fallback |
| Scripts/Atlas/RenderingRebuildReview.swift | 验收场景补 watchtower、academyHall，共 8 个对象 |

market-day / wedding / festival 三张节庆精灵已进资源目录，尚未接线（节庆层目前是手绘摊位+树，后续可换）。barn（官方农庄版）精灵保留在资源里备用。

## 验证

- `swift test`：94 项通过，0 失败。
- 离屏渲染 `/private/tmp/atlas-v7/`（项目根目录下跑，资源走文件系统回退）：昼/夜全图 + 2.5 倍细节。小屋为粉色独栋、谷仓红顶木墙长屋、灯塔红白条纹、石塔白色 folly-tower、会馆蓝顶 town-hall；夜景精灵为上游月夜光照、亮窗。
- 精灵图成品逐张目检：无黑团、无烘焙节庆装饰、锚点居中。

## 边界

- 目标塔（clock-tower/steeple/keep/observatory）精灵已导出未接入：GoalTowerArt 有进度环，换纯精灵会丢进度显示。
- 绿化机制（荒地→绿草）与离屏烘焙未实现；当前 Canvas 实时绘制性能尚可。
- 上游克隆的改动（tools/sprite、export_sprites.mjs、两个 guide 条目）在 /tmp/littlecity，重启会丢；如需重建精灵图要先重新克隆并重做这些改动。
