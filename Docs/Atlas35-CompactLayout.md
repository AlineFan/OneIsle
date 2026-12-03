# Atlas 35：领域间距收拢（0.4.18）

用户反馈：领域之间水域间隔太大，要缩得很小才能看全整张地图。

## 改动

| 文件 | 改动 |
| --- | --- |
| Sources/OneThingCore/AchievementAtlas.swift | 新增 `layoutVersion:Int?`（nil=旧布局）；`initial()` 置 1（默认三领域是设计布局，不迁移）；`MapDomain.center` 由 let 改 var；`expand()` 放置间距收紧：分离系数 1.35→1.12、固定间隔 64→28、螺旋起始半径 210+18i→150+12i |
| Sources/OneThingCore/AtlasDomainExpansion.swift | 新增 `compactDomains()`：弹簧松弛（引力把过远的领域对拉近、斥力推开过近的）与硬性最小间距交替迭代（最多 8 轮，整轮位移 <0.5 停），收敛到「两两中心距 = (r1+r2)×1.10+36」的平衡点。确定后每个领域整体平移：outline/islands、领域内成绩、里程碑（位置+航线重算）、检查点、连线端点、站在该领域陆地上的小镇部件（iso 网格坐标取整换算）。障碍：风景大陆与启程点小岛（固定不动） |
| Sources/OneThingCore/FocusStore.swift | 加载时 `layoutVersion==nil` 的旧存档自动执行 `compactDomains()` 并落盘，只跑一次 |
| Tests | 新增 `testCompactDomainsPullsClusterTogetherAndPreservesContents`：收拢、最小水距、形状不变、内容同步平移、二次运行位移 <2pt；`testExpansionPreservesOldCoordinatesAndCreatesSafeConnectedDomains` 的间距断言同步到新常量 |

## 验证

- `swift test`：95 项通过，0 失败。
- 打包 0.4.18（35）并重启，迁移在真实存档上执行。

## 边界

- 迁移只跑一次；对默认三领域的全新存档不生效（`initial()` 直接置 1）。
- `testDesertGenerationAndPlantsConsumeCredits` 是既有随机种子抖动用例（`expand` 用随机 UUID 做种子，部分种子的群岛中心恰好是水域），偶发「water」失败，重跑即过，与本次改动无关。
