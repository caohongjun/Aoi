#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build/motion
work=$(mktemp -d "$PWD/.build/pack.XXXXXX")
swiftc -module-cache-path .build/motion/cache Aoi/AoiMotion.swift Tools/PackLive2D.swift -o .build/motion/pack
.build/motion/pack "$work"
(cd "$work" && zip -q -X model.zip *.png *.json *.moc3)
mv "$work/model.zip" .build/Aoi-Live2D.zip
unzip -l .build/Aoi-Live2D.zip
