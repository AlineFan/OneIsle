# 地图渲染重构 · 0.4.14（31）

按本次用户粘贴规范重写纯 SwiftUI Canvas 地图。没有调用生图，也没有将参考截图铺成地图背景。所有新建筑、树木、排线、水波和装饰均为代码绘制；纸张颗粒由固定随机种子生成。已有领域的 ID、海岸坐标、目标、成绩和绑定不迁移。

## 文件清单

| 文件（相对项目根目录） | 改动 |
| --- | --- |
| Sources/OneThingCore/AtlasWorldWater.swift | 删除距离场等高线，改为贝塞尔海岸、海蓝底色与浅海晕染 |
| Sources/OneThingCore/AtlasWaterMotion.swift | 两层断续泡沫、稀疏短波、昼夜颜色、减少动态效果 |
| Sources/OneThingCore/AtlasRelief.swift | 新增开放脊线、分层交叉排线、高地洗色、柔边土路 |
| Sources/OneThingCore/AtlasTerrainDrawing.swift | 接入新地形；全局单层代码纸纹 |
| Sources/OneThingCore/AtlasPlantArt.swift | 移除旧三角形山体绘制 |
| Sources/OneThingCore/ReferenceTreeArt.swift | 松树与橡树改为曲线轮廓及细排线，自然植被避免海岸裁切 |
| Sources/OneThingCore/AtlasBuildingArt.swift | 新增五色小屋、谷仓、灯塔独立绘制函数 |
| Sources/OneThingCore/AtlasFestiveLayer.swift | 新增彩旗、灯串、花环、节庆树、小摊、渔船、海面旋转光束 |
| Sources/OneThingCore/AchievementAtlasCanvas.swift | 组合地形、物件、单层纸纹、水波、节庆与烟雾；轻微暗角 |
| Sources/OneThingCore/RoughInkRenderer.swift | 指定草地、道路、海水及屋顶色板 |
| Sources/OneThingCore/AchievementAtlas.swift | 谷仓、灯塔种类，节庆覆盖设置，灯塔高处命中区域 |
| Sources/OneThingCore/AtlasAchievementActions.swift | 新建筑放置范围校验 |
| Sources/OneThingCore/AtlasAmbientView.swift | 排除灯塔和谷仓的普通烟雾 |
| Sources/OneThingCore/MapWindowController.swift | 地图设置增加节庆开关及恢复自动选项 |
| Tests/OneThingCoreTests/AtlasRenderingRebuildTests.swift | 水色、曲线、光束、节庆持久化、新建筑放置与删除回归 |
| Scripts/Atlas/RenderingRebuildReview.swift | 原生离屏昼夜、2.5 倍、光束不同时间截图工具 |
| Scripts/build-app.sh、README.md | 版本、打包及使用说明 |

## 六项验收记录

1. **海水**：旧灰绿折线等高线代码已删除；改为指定浅青、海蓝与月夜深蓝，独立泡沫、水波层。截图确认海面没有旧环纹。本次没有新增内陆溪流，条件性的溪流专用排线不适用。
2. **地形**：删除旧封闭三角形山体，使用断续开放脊线、坡面曲线和局部交叉排线。高地底色羽化，道路不绘入山体范围。
3. **色板与植被**：使用用户指定草地、土路、五色屋顶和树木色板。纸纹像素最大 alpha 为 10/255（3.92%），只在主地图组合层叠加一次；暗角最大 2.5%。
4. **建筑**：谷仓含 X 门、小型通风阁楼、麦田、草垛与围栏；灯塔含红白环纹、栏杆、灯笼室、避雷针、守塔人小屋及石阶。夜间光束独立旋转，并裁切在海面。
5. **节庆**：已完成独立里程碑自动触发；齿轮菜单可以开关、恢复自动。设置持久化。白天彩旗、夜间暖灯、花环、星顶节庆松树、摊位和小船已接入。
6. **放大检查**：生成并人工查看了原生昼夜和 2.5 倍截图，确认线条为向量而非放大贴图。修正了草地椭圆色斑边界、树冠裁切、节庆树金星位置和夜间水波颜色。

**视觉边界**：这版完成了上述渲染机制和资产重构，不代表已经与参考图逐像素一致。建筑透视、山坡排线密度和树冠笔触仍有风格差异；没有将编译或自动测试通过等同于用户视觉验收通过。

## 交互与数据

- 谷仓和灯塔沿用成绩对象：创建成绩、填写描述、选择物件、放置、查看、编辑/重命名、删除。一次放置消耗一条成绩，重复放置会被拒绝。
- 编辑回填原值，保留原 ID，复用现有粘贴、取消与原子保存逻辑。灯塔灯笼处也能命中详情。
- 删除成绩仍删除相应物件，不退回待放置；保留专注历史和目标进度。
- 节庆设置为可选字段：旧存档没有字段时自动按里程碑完成状态判定。
- 本次没有改动正式数据文件，没有退出或重启用户正在运行的专注进程。

## 验证与复现

`swift test`：91 项测试通过，0 失败；含 6 项本次新增测试。持久化检查使用临时文件创建新 store 重读，不是对正式应用进行真实退出/重启验收。所有交互入口未重新做一轮鼠标实机全量验收。

```sh
swift test
zsh Scripts/build-app.sh
swiftc -parse-as-library Sources/OneThingCore/*.swift Scripts/Atlas/RenderingRebuildReview.swift -o /private/tmp/RenderingRebuildReview
/private/tmp/RenderingRebuildReview .impeccable/review/atlas31
```

截图位于 `.impeccable/review/atlas31/`：

- `map-day.png`、`map-night.png`：固定场景整体。
- `detail-day-2.5x.png`、`detail-night-2.5x.png`：放大细节。
- `assets-day.png`、`assets-night.png`：五色屋顶、谷仓、灯塔、树木、高地及节庆独立画板。
- `beacon-night-0.png`、`beacon-night-8.png`：固定时间点验证光束转向及海面裁切。

截图使用原生 `NSHostingView` 离屏渲染，未用 HTML 或图像生成替代。动画遵循系统减少动态效果；未做长期 GPU/能耗压测。

建筑与节庆参考：[Little City](https://github.com/yaoderek/littlecity.io)，地形与植被参考用户提供的 Sprite Fusion 截图；本次明确 Hex 色板优先。Little City 既有模型来源与许可说明保留在 `Scripts/LittleCity/README.md`。
