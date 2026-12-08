# Little City asset sources

Production maps use the offline Little City Web engine in `AtlasWebEngine`, pinned to `20e20eb8ad312294a5ae8ed83c65f14656f94f4d`. The following geometry-export notes describe the earlier native assets, retained for compatibility and the cat saucer.

## Legacy native geometry

Upstream: https://github.com/yaoderek/littlecity.io
Pinned commit: `3b2029e6a7f8a4a5ccaa5c98623becf3e674f595`
License: MIT, Derek Yao and contributors (2026). The complete notice is packaged as `LittleCity-LICENSE.txt`.

`littlecity-buildings.json` contains numerical geometry produced by the upstream generators, not screenshots or AI-generated images. It includes the house shell, roof regions, doors, windows, chimney, tower, lighthouse (five floors), barn (rule R-H18 recipe: long one-storey house beside a garden) and UFO meshes. The earlier One Thing renderer used this geometry in native code; current maps run the Web engine. The cat pilot is original to One Thing. The UFO hull, dome and light meshes retain upstream numerical geometry; the original alien is replaced by a cat generated with the same mesh primitives. The hall has a lower entrance wing and a taller main hall to distinguish it from the cottage.

Regenerate with Node 24 and a checkout at the pinned commit:

```sh
LITTLECITY_SOURCE=/absolute/path/to/littlecity.io node --import ./Scripts/LittleCity/loader.mjs ./Scripts/LittleCity/export.mjs ./Sources/OneThingCore/Resources/littlecity-buildings.json
```

The loader resolves upstream TypeScript aliases and eager generator/rule discovery. It does not run the website, analytics, package installation scripts or a server. This describes the native export tool only; the current shipped application also executes the bundled Little City engine in WKWebView.

Native placement borrows the cell-based workflow: ghost footprint, repeated placement, stacking, rotation, erase, undo and growing a town. It does not implement the upstream population simulation, all 80+ building rules, free-flight camera or disasters.

`mill` 导出上游两层 windmill、mill-cap 与 windmill-sails，使用生成器返回的 hub 矩阵拼接原风帆，保留 MIT 来源。原生地图中用作独立里程碑；本版为静态资产。

`export-atlas-props.mjs` 从当前 `vendor/littlecity`（20e20eb）增量导出 fountain、stall、dock、marble 四种原生成器网格，合入原生备用资源，不重写其余模型。正式地图仍直接使用离线 Web 引擎及原版喷水 actor。

```sh
LITTLECITY_SOURCE="$PWD/vendor/littlecity" node --import ./Scripts/LittleCity/loader.mjs ./Scripts/LittleCity/export-atlas-props.mjs ./Sources/OneThingCore/Resources/littlecity-buildings.json
```

## 当前物品选择器（0.7.0）

`export-reward-previews.mjs` 使用当前固定的 20e20eb Web 引擎，通过正式地图的 `buildTown/createTownView/decorate` 导出透明缩略图。它复用相同的材质、墨线、原版植物/建筑与成绩装饰，只在导出时隐藏外围地形。没有重新手绘、AI 生图或修改上游文件。84 张 PNG 和来源清单位于 `Resources/reward-*`；地图仍使用实时引擎，选择器直接读本地图片。

```sh
node Scripts/LittleCity/export-reward-previews.mjs
```

原来的 `Scripts/Atlas/*.swift` 只支持已移除的旧地图画布。现在使用真实原生界面截图：

```sh
PANEL_CAPTURE=/tmp/onething-panels REWARD_CAPTURE=/tmp/onething-reward.png swift test --filter 'PanelLayoutTests|FocusRewardPresentationTests'
```
