# Little City geometry source

Upstream: https://github.com/yaoderek/littlecity.io
Pinned commit: `3b2029e6a7f8a4a5ccaa5c98623becf3e674f595`
License: MIT, Derek Yao and contributors (2026). The complete notice is packaged as `LittleCity-LICENSE.txt`.

`littlecity-buildings.json` contains numerical geometry produced by the upstream generators, not screenshots or AI-generated images. It includes the house shell, roof regions, doors, windows, chimney, tower, lighthouse (five floors), barn (rule R-H18 recipe: long one-storey house beside a garden) and UFO meshes. One Thing renders it with native code; its lighting and surface ink are adapted to the existing map. The cat pilot is original to One Thing. The UFO hull, dome and light meshes retain upstream numerical geometry; the original alien is replaced by a cat generated with the same mesh primitives. The hall has a lower entrance wing and a taller main hall to distinguish it from the cottage.

Regenerate with Node 24 and a checkout at the pinned commit:

```sh
LITTLECITY_SOURCE=/absolute/path/to/littlecity.io node --import ./Scripts/LittleCity/loader.mjs ./Scripts/LittleCity/export.mjs ./Sources/OneThingCore/Resources/littlecity-buildings.json
```

The loader resolves upstream TypeScript aliases and eager generator/rule discovery. It does not run the website, analytics, package installation scripts or a server. No upstream game source needs to execute in the shipped application.

Native placement borrows the cell-based workflow: ghost footprint, repeated placement, stacking, rotation, erase, undo and growing a town. It does not implement the upstream population simulation, all 80+ building rules, free-flight camera or disasters.

`mill` 导出上游两层 windmill、mill-cap 与 windmill-sails，使用生成器返回的 hub 矩阵拼接原风帆，保留 MIT 来源。原生地图中用作独立里程碑；本版为静态资产。
