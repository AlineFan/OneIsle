# 0.4.0 / build 17 验收

## 视觉范围

最终基准为用户提供的 `exec-3b59d1b7-4c86-44ed-9ad8-36f8a8e6ca9b.png`。布局可以生成，建筑和整体画风向该图统一。littlecity.io 只提供结构几何及建城交互参考；低层比例、纸色墙面、屋顶排线、纸纹与小猫均按 One Thing 调整。

原生总览：`.impeccable/review/littlecity/map-day.png` / `map-night.png`；近景：`closeup.png`；建筑与小猫：`details.png`；面板：`panel.png`。

并未达到逐像素复刻：海岸仍沿用现有控制点地形，山丘使用参考图局部矢量笔触组合，建筑为适配后的生成几何。没有把原图直接铺作底图，也没有宣称原项目的全部建筑类型和人口模拟已移植。

## 自动化

41 项测试通过，日志 `.build/littlecity-validation.log`。

新增 5 项覆盖：旧地图缺少建城字段的兼容及几何资源完整性、放置/叠层/水域和重叠保护、旋转会馆的完整占地与拆除、生成小镇保留既有对象及 JSON 往返、撤销建筑后保留新增专注记录并重启恢复。原有 36 项计时、替换、复盘、目标与路线、里程碑、扩展、失败保护和透明窗口测试继续通过。

## 原生 UI 检查

使用 `.build/OneThing-LittleCityQA.app`，独立 bundle ID `local.onething.littlecityqa`，数据路径 `/private/tmp/OneThingLittleCityQA/data.json`。

已观察到：

- 应用正常加载新几何和小猫，建城入口打开完整工具托盘。
- 点击生成小镇后显示「已建成 24 个街区单元，可撤销」，撤销按钮启用。
- 点击撤销后按钮恢复禁用。
- 地图点击后撤销按钮启用；重复放置最终出现「住宅最多叠加三层」。
- 后续重新读取时，建城托盘已关闭，确认退出建城生效。

右键拆除、缩放/昼夜的后续步骤未完成独立结果确认。工具出现 `js execution timed out; kernel reset`，重新读取只能确认部分状态，故不将这些流程宣称为完整实机通过。未操作正式 AppSupport 数据或退出用户正式进程。

## 打包

`.build/OneThing.app` 包含 `littlecity-buildings.json`、`reference-hill-ink.json`、`LittleCity-LICENSE.txt`。Info.plist 为 0.4.0 / 17；构建、plist 检查及严格签名验证见 `.build/littlecity-package.log`。

上游为 MIT，固定 commit `3b2029e6a7f8a4a5ccaa5c98623becf3e674f595`；导出脚本及来源说明在 `Scripts/LittleCity/`。应用中不运行上游网站、分析服务或 JavaScript 游戏逻辑。
