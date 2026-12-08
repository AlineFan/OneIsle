# OneIsle

**一次专注，一点生长。把投入的时间，留在自己的岛上。**

A native macOS focus companion. Grow plants through focused work, celebrate achievements, and build islands that tell your story. 中文 / English 界面。

![OneIsle：菜单栏专注面板与岛屿地图](Docs/images/oneisle.png)

## 为什么做 OneIsle

待办完成之后，通常只留下一个勾，或从列表里消失。但那些认真学习、写作、运动和创造的时间，值得留下更具体的痕迹。

OneIsle 把这些痕迹变成一座座岛。不同的生活领域有自己的土地；你一次只做一件事，小猫驾驶飞碟陪着你。结束一段专注，写下可选的复盘，再亲手种下一棵树、一片草地或一簇花。完成一件值得纪念的事，就记录一条成绩，为岛上添一栋建筑或一件庆典装饰。

植物记下持续的投入，灯饰和彩球庆祝真正的成绩。地图慢慢长成自己的样子，也让你回头时看见：这段时间，我做了些什么。

## 怎么使用

1. **选一件事。** 添加待办，选择时长，开始专注。支持暂停、继续、提前完成和中断；替换任务时，当前任务回到待办队列。
2. **留下一点生长。** 完成专注并归档后，地图打开植物选择器。选择普通树木、花卉或纯草皮，再在岛上放置；也可以稍后放置。专注奖励不含建筑、庆典树或灯带，不会自动放置物品。
3. **记录值得庆祝的事。** 手动成绩可选择植物、建筑与庆典物件，带灯饰和彩球。每条成绩对应一次放置，悬浮物品可查看记录。

## 已有功能

- **原生 macOS 面板：** 菜单栏弹出面板与独立悬浮面板，计时、待办、目标、复盘和历史记录。
- **自己的群岛：** 按领域组织任务与地图，支持领域重命名、删除和扩展；地图保留共同启程点。
- **目标与里程碑：** 绑定目标的专注推进目标进度；里程碑独立设置、手动完成。支持编辑和删除。
- **可生长的地图：** 树木、花草、小屋、会馆、谷仓、灯塔、风车、喷泉、摊位、码头、大理石台，以及庆典树、彩旗和灯串。支持选址、编辑和删除。
- **活着的小城：** 昼夜切换、动态海水和住宅居民；新领域不会自动堆满建筑，由用户逐步添加。
- **本地记录：** 历史可编辑、删除并导出 Markdown；可配置写入本地 Obsidian 库。
- **中文与 English：** 设置中即时切换界面语言，保留用户自己输入的原文；支持静音。

## 致谢：Little City

**OneIsle 的地图渲染引擎及大量视觉资产来自 [Derek Yao 的 Little City（littlecity.io）](https://github.com/yaoderek/littlecity.io)。**

地图的地形、建筑、植物、材质与手绘渲染，以及相关环境和居民能力，都建立在 Little City 的工作之上。物品选择器的缩略图也是由该引擎实际渲染导出的，不能将这些美术与引擎成果归为 OneIsle 原创。

OneIsle 在此基础上实现 macOS 原生专注产品：单任务计时与复盘、领域/目标/成绩数据模型、奖励规则，以及 Swift 与地图引擎之间的同步和交互。地图通过 `WKWebView` 加载本地打包的离线引擎；飞碟使用上游几何，小猫驾驶员是本项目的定制部分。

当前 Web 引擎固定使用上游提交 [`20e20eb8ad312294a5ae8ed83c65f14656f94f4d`](https://github.com/yaoderek/littlecity.io/commit/20e20eb8ad312294a5ae8ed83c65f14656f94f4d)。早期原生几何资源的来源版本另见[资产说明](Scripts/LittleCity/README.md)。

Little City 以 MIT 许可证发布，版权与许可声明见 [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md)，完整声明也随应用资源打包。感谢 Derek Yao 及其贡献者提供这样一个有生命力的小城世界。

## 从源码运行

需要 **macOS 14 或更新版本、Xcode / Swift 5.9+、Node.js 24、npm 和 Git**。首次构建需要联网安装依赖；地图运行时加载本地资源。

```sh
git clone https://github.com/AlineFan/OneIsle.git
cd OneIsle

# 获取地图引擎；此目录不随 OneIsle 源码重复提交。
git clone https://github.com/yaoderek/littlecity.io.git vendor/littlecity
git -C vendor/littlecity checkout 20e20eb8ad312294a5ae8ed83c65f14656f94f4d
npm --prefix vendor/littlecity ci
npm --prefix AtlasWebEngine ci

# 构建离线地图、Swift 程序及 macOS 应用包。
zsh Scripts/build-app.sh
open .build/OneIsle.app
```

应用从菜单栏运行，可通过菜单打开面板和地图。当前构建脚本使用本地 ad-hoc 签名，不是经过 Apple 公证的发行安装包。

### 测试

完成上述依赖安装后：

```sh
swift test
npm --prefix AtlasWebEngine test
npm --prefix AtlasWebEngine run typecheck
```

测试覆盖专注状态、存储、奖励来源限制、地图放置与同步、界面结构及本地化等。各版本的实际验证范围见 [开发记录](Docs/DevelopmentHistory.md) 和 [本地化验收记录](Docs/Localization55.md)；这些记录不等于所有设备与交互均已验收。

### 代码结构

| 路径 | 内容 |
| --- | --- |
| `Sources/OneThingCore/` | SwiftUI / AppKit 面板、计时、数据模型、存储和 WebKit 桥接 |
| `AtlasWebEngine/` | Little City 集成、领域映射、奖励装饰和离线构建 |
| `Sources/OneThingCore/Resources/` | 本地化、物品缩略图、几何资源与许可声明 |
| `Tests/OneThingCoreTests/` | 原生回归测试 |
| `AtlasWebEngine/tests/` | 地图逻辑与渲染验证 |
| `Scripts/` | 应用打包与资产导出工具 |

### 数据与兼容性

产品名称为 **OneIsle**。为兼容已有存档，内部 Swift 模块、Bundle ID 和部分路径仍保留旧名 `OneThing`。

本地存档位于 `~/Library/Application Support/OneThing/data.json`。Obsidian 写入由用户选择本地库后启用；旧版导出目录与去重标识继续保留。源码仓库不包含用户运行时存档。升级前建议备份自己的数据文件。

## 许可证

OneIsle 使用 [MIT License](LICENSE)。第三方引擎、代码与资产的版权归各自作者所有，详见 [第三方许可](THIRD_PARTY_LICENSES.md)。
