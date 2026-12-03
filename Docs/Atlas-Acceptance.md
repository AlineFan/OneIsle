# 代码舆图验收 · 2026-12-02

## 本轮视觉调整

依据用户最后上传的平面舆图，替换过度简化的单一正弦河道。保留纯 SwiftUI 与原生 NSPanel；地图采用固定海岸控制点、群岛、支流水道、两座桥、欧氏距离等值水纹、断续岸影、交叉排线丘陵、四色村落及固定纸纹。昼夜共享几何。地图资源不依赖整张位图，QA 图片不进入应用包。

代码实际渲染输出（离屏 NSHostingView + NSWindow，960×600pt，Retina 1920×1200px）：

- `../.impeccable/review/code-atlas-final/map-day.png`
- `../.impeccable/review/code-atlas-final/map-night.png`
- `../.impeccable/review/code-atlas-final/panel.png`

已检查：海岸与支流组成、绕岛水纹、纸纹在地形上的稳定位置、村落与排线尺度、夜景同构、任务卡片可读性。未做与参考图的逐像素一致性声明。

## 功能回归

`swift test`：26 项，0 失败，日志 `../.build/atlas-validation.log`。

- 13 项计时状态、任务锁、替换、暂停、休眠、到期、超时、复盘和保存失败保护。
- 3 项 NSPanel/Hosting 透明属性、尺寸与离屏边缘像素透明度。
- 3 项持久化：空文件状态、损坏数据保护、完整 JSON 往返。
- 4 项目标地图：旧数据迁移、完成与中断进度、复盘无损返回、主题重启、万条步数与千条足迹聚合、目标改名和重选路线保留旧记录坐标、导出失败后本地保存及重启重试。
- 2 项路线：固定 seed 可重复、路线仅从桥梁跨水、不同 seed 差异、水域吸附、弧长万步采样、越界终点拒绝。
- 1 项 Obsidian：四种结果字段、只追加不覆盖、重复导出幂等、日记路径。

## 打包

`Scripts/build-app.sh` 输出 `../.build/OneThing.app`；完整包 ad-hoc 签名并执行 `codesign --verify --strict`。本机未安装 Metal Toolchain，因此纸纹直接由 Canvas 实现，构建不依赖额外下载。日志：`../.build/atlas-package.log`。

## 未完成的系统验收

电脑控制工具对正式应用的 `getApp` 返回 `timeoutReached`，本轮未完成真实窗口内点击地图、目标编辑、缩放、里程碑与设置的整套系统操作。离屏渲染不等同于真实点击验收。多显示器、真实刘海屏、全屏空间、实际休眠、Obsidian 真实授权目录写入仍需要相应环境验收。
