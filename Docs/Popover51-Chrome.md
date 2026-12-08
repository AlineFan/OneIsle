# 0.7.1（51）· 菜单栏外框修复

## 外框职责

`PanelPresentationStyle` 显式区分 `popover` 和 `floatingPanel`。

- Popover：`content.ignoresSafeArea()`，SwiftUI 根内容不绘制底色、圆角、描边、裁切或阴影；透明 hosting layer 透出系统材质。NSPopover 的主体与箭头使用同一系统外壳，主题由 `.aqua` / `.darkAqua` 控制。没有新增 NSVisualEffectView，也没有私有 Popover frame 修改。
- Floating panel：`isOpaque=false`、`backgroundColor=.clear`、`hasShadow=true`；SwiftUI 绘制唯一一层贴合刘海的圆角背景和 0.5 pt 细边，不绘制阴影。移除原有左右 128 pt、底部 160 pt 的自绘阴影占位；尺寸更新时使系统阴影失效重算。移除会使内容超出紧贴窗口边界的根视图悬浮缩放/位移。
- 内容层保留 10 pt 内边距，地图圆角调整为 12 pt、页签命中形状为 10 pt；任务输入与主内容延续极简布局，不重新加回装饰性卡片外框。卡片局部圆角不承担最外层窗口边界。

## 修改位置

| 文件 | 位置及用途 |
| --- | --- |
| `Sources/OneThingCore/IslandViews.swift` | 顶部 presentation 枚举；`panelContent` 只在 floating 分支绘制外壳；`heroSurface` 在 Popover 中透明；`miniMap` 圆角 12 pt |
| `Sources/OneThingCore/MenuBarController.swift` | hosting controller 创建处设置透明 layer；`MenuBarPopoverContent` 显式传 `.popover`；保留系统 appearance 和 `animates=false` |
| `Sources/OneThingCore/NotchPanelController.swift` | NSPanel 创建配置、内容尺寸与阴影重算、`NotchPanelContent` 移除阴影占位并传 `.floatingPanel` |
| `Sources/OneThingCore/IslandPreview.swift` | 演示调用更新为新枚举 |
| `Tests/OneThingCoreTests/PopoverChromeTests.swift` | 新增透明外缘与真实 NSPopover 结构/主题验证 |
| `Tests/OneThingCoreTests/NotchPanelTests.swift` | 验证系统阴影、紧贴内容的窗口尺寸、下圆角透明像素 |
| `Tests/OneThingCoreTests/PanelLayoutTests.swift` | 原有布局/粘贴/替换回归切换至显式 `.popover` |
| `Scripts/build-app.sh`、`README.md` | 0.7.1（51）版本及验收入口 |

## 编译和测试

本仓库是 Swift Package。临时 workspace 位于 `.build/PopoverValidation.xcworkspace`，引用当前包的绝对目录。Xcode 自动创建的产品/库 scheme 没有 Test action，因此在该临时 workspace 中增加 `OneThingRegression` scheme，显式引用已有 `OneThingCoreTests` 目标。没有新增正式 Xcode 工程，也没有跳过或替换任何测试。

```sh
xcodebuild -workspace "$PWD/.build/PopoverValidation.xcworkspace" \
  -scheme OneThing -destination 'platform=macOS' \
  -derivedDataPath "$PWD/.build/PopoverXcode" CODE_SIGNING_ALLOWED=NO build

xcodebuild -workspace "$PWD/.build/PopoverValidation.xcworkspace" \
  -scheme OneThingRegression -destination 'platform=macOS' \
  -derivedDataPath "$PWD/.build/PopoverXcode" \
  -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO test
```

结果：`BUILD SUCCEEDED`、`TEST SUCCEEDED`。131 项测试、0 失败；编译 0 错误。日志 `/tmp/popover51-xcode-build.log`、`/tmp/popover51-xcode-test.log`；Xcode 原始结果位于 `.build/PopoverXcode/Logs/Test/`。日志仍有 WebKit 环境诊断及既有未使用返回值警告，不表示“零警告”。

新增验证不是只对 modifier 文字做检索：实际渲染六种状态×昼夜的透明内容，抽样四角及四边中点 alpha，禁止 Popover 根内容涂底；真实 NSPopover 检查 hosting layer 无自绘圆角/阴影/背景及多余材质子视图。NSPanel 验证唯一系统阴影、透明 hosting 与下圆角像素。

系统窗口与内容截图在 `.impeccable/review/popover51/`。系统玻璃材质依桌面背景变化；离屏 bitmap 对系统玻璃的读回会出现色晕，因此另用窗口合成截图核对边缘，不把离屏材质读回作为真实桌面色彩。

`zsh Scripts/build-app.sh` 打包成功并通过 `codesign --verify --strict`。修复不修改任务、历史、领域或地图数据。
