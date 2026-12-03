#!/bin/zsh
set -eu
cd "$(dirname "$0")/.."
revision=20e20eb8ad312294a5ae8ed83c65f14656f94f4d
if [[ ! -d vendor/littlecity/.git ]]; then
  git clone https://github.com/yaoderek/littlecity.io.git vendor/littlecity
  git -C vendor/littlecity checkout --detach "$revision"
fi
[[ "$(git -C vendor/littlecity rev-parse HEAD)" == "$revision" ]] || { print 'Vendor revision differs; preserve it and review before proceeding.'; exit 1; }
npm --prefix vendor/littlecity ci --ignore-scripts
npm --prefix AtlasWebEngine ci --ignore-scripts
npm --prefix AtlasWebEngine run build
cp AtlasWebEngine/dist/atlas/index.html Sources/OneThingCore/LittleCityAtlas/index.html
