# 输入粘贴与目标删除 · 0.4.8（25）

## 输入粘贴

应用此前没有注册 NSApplication.mainMenu。现在启动时安装标准编辑菜单，撤销、重做、剪切、复制、粘贴、全选交给原生响应链中的文本编辑器处理；SwiftUI TextField/TextEditor 和原生对话框共享此入口。

自动测试通过真实 NSMenu.performKeyEquivalent 发送 ⌘A、⌘V，验证选区替换及多行文字。测试窗口离屏，没有系统 keyWindow，因此把原生 NSTextView 接入测试进程的 NSApplication.nextResponder；粘贴使用私有测试剪贴板，不读取或覆盖用户剪贴板。该测试验证命令派发，不等同于在用户正在运行的窗口中手动粘贴。

## 删除目标

点击高塔，在详情卡片底部点击「删除目标」，确认后删除目标和其路线。相关当前/待办任务保留，但清除目标及领域绑定，避免完成任务后被领域内另一个目标自动接收；正在专注的计时继续。历史记录、成绩、其他目标和领域保留。旧 AtlasGoal 与 selectedGoalID 同步清理。存档成功后才提交内存状态，失败保持原数据。

## 验证与交付

- `.build/atlas25-tests.log`：完整 67 项测试，0 失败。
- 新增 3 项测试：原生编辑响应链；真实文件删除保存/重启/继续完成任务且不误推进其他目标；保存失败回滚及旧目标清理。
- `Scripts/Atlas/InputDeletionReview.swift` 使用隔离临时存档和实际 MapView，通过地图点击回调展开详情；已检查 `.impeccable/review/atlas25/delete-goal.png`，删除目标按钮可见。
- `.build/atlas25-package.log`：应用打包及严格签名校验。
- 未操作正式用户数据，未关闭旧版应用，未在用户现场窗口进行点击验收。

归档当前专注，退出旧版后打开 `.build/OneThing.app`，版本 0.4.8（25）。
