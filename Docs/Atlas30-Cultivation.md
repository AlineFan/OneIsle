# 0.4.13（30）荒漠开拓与独立里程碑

- 配色：草地从灰黄转为较鲜明的浅黄绿，海水转为蓝绿色；保持手绘墨线与原参考树木。
- 新领域以沙土地生成，海岸增加多个尺度的凹湾、岬角与不对称突起，保留附属岛。已有领域不重新生成，目标和成绩坐标保留。
- 自定义领域加入自然弯曲道路、更多丘陵与带排线阴影的高山；绘制始终裁切到陆地内。
- 草皮、雏菊、虞美人、薰衣草、白桦、花树可由专注获得的成绩放置，也保留手动成绩入口。每条成绩只能放置一次；草皮允许继续种植其他植物。成绩支持编辑描述（同步短名称）、更换造型和删除。
- 里程碑为独立对象，由用户手动完成或撤销完成，不绑定目标步数。支持创建、选址、查看、编辑名称、删除和持久化。新旧数据兼容，删除领域同步删除所属里程碑。
- 里程碑使用 Little City windmill 的原始塔身、顶帽与四片风帆几何；资源随 MIT 许可证打包。本版风帆为静态视觉资产。
- 目标塔缩至原尺寸 60%，点击范围同步缩小；长名称截断，悬浮/详情显示完整内容。
- 海水增加随时间起伏、淡入淡出的短波纹，参考上游 surface shader 的 wave marks；采用独立原生 Canvas 动画层，保留现有静态海岸等距线。系统减少动态效果时停止动画。

## 来源

- https://github.com/yaoderek/littlecity.io/blob/main/src/rules/roles/R-W01.windmill.rule.ts
- https://github.com/yaoderek/littlecity.io/blob/main/src/gen/windmill/windmill.gen.ts
- https://github.com/yaoderek/littlecity.io/blob/main/src/parts/openings/windmill-sails.part.ts
- https://github.com/yaoderek/littlecity.io/blob/main/src/render/shaders/surface.ts

使用此前锁定的本地上游 checkout；导出脚本及说明位于 Scripts/LittleCity。

## 验证

完整测试 85 项通过，0 失败；应用版本 0.4.13（30）。测试日志 `.build/atlas30-tests.log`；原生隔离预览脚本 `Scripts/Atlas/CultivationReview.swift`，输出 `.impeccable/review/atlas30/`；打包签名日志 `.build/atlas30-package.log`。

测试覆盖荒漠标记、植物种类、放置次数、草皮可种植、物件点击、独立里程碑增删改与存档重载，以及已有计时/任务/地图回归。预览使用临时存档，未修改用户正式地图。原生离屏视觉检查不等同于真人对正式应用逐项点击验收。
