# 0.4.16（33）：地图视觉对齐复古舆图参考

用户判定旧视觉「太丑」，给出 Sprite Fusion 参考截图（`.impeccable/review/atlas-reference/`，另有一张村落近景截图）作为一比一画风目标：钢笔墨水海岸、绕岸密集水纹、交叉排线丘陵、纸面暖色。建筑明确要求使用 Little City 上游几何。

## 改动

| 文件 | 改动 |
| --- | --- |
| Sources/OneThingCore/RoughInkRenderer.swift | 色板切换到 `Docs/StyleSpec-Atlas.md` 锁定值：纸 `#DFD0A0`、草地 `#C6CF80/#CFD08C/#9DAA69`、水 `#AAB38E/#93A182`、水纹 `#7E8D7A`、岸暗 `#68745E`、墨 `#403B27`、土路 `#D4C082`、朱红 `#A7462E`；月夜用规范提案色 |
| Sources/OneThingCore/AchievementAtlas.swift | 五色屋顶换成规范值（赤陶红/钴蓝/赭黄/草绿/石灰），同步更新测试断言 |
| Sources/OneThingCore/AtlasGeography.swift | 抽出 `rasterize`/`distanceField`/`isolines` 静态函数，支持原点与网格参数；新增 `sceneryContours`。**修复 EDT 第二阶段取值 bug**：输出用了格点自身值而非最近陆地站点值，导致旧等高线全部失真（旧「灰绿折线等高线」难看的根因）；`distance`（路线碰撞用 `shoreDistance`）同步变为正确距离 |
| Sources/OneThingCore/AtlasWorldWater.swift | 海水改为灰绿底+纵向深浅渐变；近岸浅色晕染收窄；新增水侧暗色岸线。新增 `domainWavePaths`（按领域范围自建距离场，缓存）与 `sceneryWavePaths`：距岸 3–29pt 的 9 圈钢笔水纹，透明度随距离衰减 |
| Sources/OneThingCore/AchievementAtlasCanvas.swift | 组合两层水纹（风景大陆用 1.3 倍变换，领域用世界坐标），裁切在水域侧 |
| Sources/OneThingCore/AtlasRelief.swift | 陆地渐变用规范草地三色；陆缘内侧水彩沉积加深；岸线墨线 1.05pt/0.85；土路降低发光感 |
| Sources/OneThingCore/AtlasWaterMotion.swift | 泡沫与短波改为暖纸色（昼），月夜用蓝灰 |
| Sources/OneThingCore/ReferenceTreeArt.swift | 弃用 reference-trees.json 七色矢量树，改为纯代码钢笔树：阔叶树为圆冠+内部同心涂鸦环+墨线轮廓；针叶树为扇贝边剪影+逐层人字排线；按坐标确定性种子，不闪烁。地面锚点不变 |
| Sources/OneThingCore/AtlasBuildingArt.swift | 删除手绘谷仓与灯塔（小屋保留） |
| Sources/OneThingCore/AchievementAtlasCanvas.swift | 谷仓、灯塔改用 Little City 上游网格（`LittleCityArt`，谷仓 unit 17、灯塔 unit 22） |
| Sources/OneThingCore/AtlasFestiveLayer.swift | 夜间光束原点对准上游灯塔灯室（y-70） |
| Scripts/LittleCity/export.mjs | 新增上游导出：lighthouse（`stack('lighthouse',floors:5)`）与 barn（R-H18 配方：4×2 单层长屋+花园触发角色规则） |
| Sources/OneThingCore/Resources/littlecity-buildings.json | 在上游锁定 commit `3b2029e` 重新生成：新增 barn（738 三角面）、lighthouse（1160）；既有 12 个网格逐字节一致 |
| Scripts/Atlas/RenderingRebuildReview.swift | 资产画板改用 LittleCityArt 渲染谷仓/灯塔 |
| Tests | 水色断言从「深水偏蓝」改为「深水偏绿家族」；屋顶色板断言更新；树测试从 JSON 图层断言改为钢笔树像素渲染断言 + barn/lighthouse 网格存在性 |

## 验证

- `swift test`：94 项通过，0 失败。
- 离屏渲染 `.impeccable/review/atlas33/`：昼夜全图、2.5 倍细节、资产画板、夜间光束两时间点。水纹绕岸连续，昼夜坐标不动。
- 树地面锚点回归测试（绘制像素范围）通过。
- 灯塔命中区域（y-84 起 50×98）与新网格（unit 22 时 y-81…9）相符，未改动。
- `Scripts/build-app.sh` 成功，`.build/OneThing.app` 签名有效。

## 边界与已知偏差

- 风格对齐是手绘方式还原，不是逐像素复制；丘陵排线密度、树冠笔触仍可能与参考有差距，需用户目测确认。
- 修复 EDT bug 会改变 `shoreDistance` 在水域的取值（原来几乎恒为约 2000pt）。既有路线是持久化的样本点，不受影响；新路线的蜿蜒成本扰动将基于正确距离。
- AtlasGeography 第 1 块（未绘制的遗留岸线）在重写时坐标可能与原版存在单点出入（无法比对原文件，无 git 历史）；该岸线不参与绘制，对碰撞的影响限于地图右缘狭长三角区。
- 水纹为静态层，逐帧不重采样；动画泡沫/短波层沿用原机制仅换色。
- 未做真实应用内鼠标验收；正式数据未触碰。
