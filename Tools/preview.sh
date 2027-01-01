#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build/motion
clang -O2 -c Aoi/AoiRig.c -o .build/motion/rig.o
swiftc -O -module-cache-path .build/motion/cache -import-objc-header Aoi/AoiRig.h Aoi/AoiMotion.swift Aoi/AoiLive2D.swift Tools/Render.swift .build/motion/rig.o -o .build/motion/render
if [[ "${1:-}" == --build-only ]]; then exit; fi
.build/motion/render 872 1804 720 0 "$@" | ffmpeg -hide_banner -loglevel error -y -f rawvideo -s 872x1804 -pix_fmt bgra -framerate 60 -i - -c:v libx264 -preset fast -crf 16 -pix_fmt yuv420p -movflags +faststart .build/motion/Aoi-Preview.mp4
