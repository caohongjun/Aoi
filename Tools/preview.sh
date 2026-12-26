#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build/motion
swiftc -O -module-cache-path .build/motion/cache Aoi/AoiMotion.swift Aoi/AoiPainter.swift Tools/Render.swift -o .build/motion/render
.build/motion/render 872 1040 360 0 "$@" | ffmpeg -hide_banner -loglevel error -y -f rawvideo -s 872x1040 -pix_fmt rgba -framerate 30 -i - -c:v libx264 -preset fast -crf 16 -pix_fmt yuv420p -movflags +faststart .build/motion/Aoi-Preview.mp4
