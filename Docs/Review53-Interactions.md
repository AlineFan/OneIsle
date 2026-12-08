# 0.7.3（53）复盘与替换交互

仅修改面板复盘操作与任务替换确认。顶部主控、四个 Tab、任务菜单、地图工具与输入栏保持原有交互；不迁移或修改用户数据。

## 修改

- `Sources/OneThingCore/IslandViews.swift:207`：替换改为 24pt 高、11.5pt Semibold 白字朱红胶囊，取消为 22pt 图标钮。
- `Sources/OneThingCore/IslandViews.swift:267`：删除独立跳过按钮。完成复盘留空显示「完成」，输入有效文字显示「保存」；中断固定「确认中断」且使用朱红色。统一提交去除备注首尾空白，支持 Command Return。
- `Sources/OneThingCore/IslandViews.swift:286`：返回为无底色次级文字，调用原有无损返回操作。中断左侧是 mini 原生开关和相隔 6pt 的可点击「放回待办」文字，右侧返回与确认间距 10pt。
- `Sources/OneThingCore/PanelContext.swift:17`：局部按钮样式，复盘主操作 28pt 高、14pt 水平内边距、12.5pt Medium 白字；返回 12.5pt Regular，悬停加深。
- `Tests/OneThingCoreTests/ReviewInteractionTests.swift`：原生窗口点击及快捷键回归，覆盖空/非空备注、完成/中断、返回保留任务和计时、点击开关文字。
- `Scripts/build-app.sh`、`README.md`：版本更新到 0.7.3（53）。

## 验证

使用现有 Swift Package 的临时 Xcode workspace（位于忽略的 `.build`，未增加生产工程）：

```sh
xcodebuild -workspace "$PWD/.build/PopoverValidation.xcworkspace" -scheme OneThing -destination 'platform=macOS' -derivedDataPath "$PWD/.build/PopoverXcode" CODE_SIGNING_ALLOWED=NO build
xcodebuild -workspace "$PWD/.build/PopoverValidation.xcworkspace" -scheme OneThingRegression -destination 'platform=macOS' -derivedDataPath "$PWD/.build/PopoverXcode" -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO test
```

- BUILD SUCCEEDED；TEST SUCCEEDED，133 项测试全部通过，0 失败、0 编译错误。日志仍包含环境相关 WebKit 诊断，不宣称零警告。
- 首次定向测试的中断返回点击坐标落在按钮间隙；校正为按钮中心后完整回归通过。
- 面板布局测试同时验证替换旧任务回到待办，以及其他主 Tab 与地图仍正常工作。
- 代码检索确认 IslandViews 不含 `forward.end`、`tray.and.arrow.down`、`arrow.triangle.2.circlepath`。
- 原生内容截图位于 `.impeccable/review/review53`，核对完成/保存/中断/替换布局；这些是透明内容截图，不作为系统玻璃材质的色彩参考。
- 应用重新打包，`codesign --verify --strict` 通过；未退出或改变用户当前专注。
