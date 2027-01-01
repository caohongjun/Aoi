#!/bin/bash
# Optional local backend. This does not download or redistribute the SDK.
set -euo pipefail
sdk=$(cd "${1:?Pass the extracted Cubism SDK for Native directory}" && pwd)
cd "$(dirname "$0")/.."
header=$(find "$sdk" -type f -path '*/Core/include/Live2DCubismCore.h' -print -quit)
if [[ -z "$header" ]]; then echo "Missing Core/include/Live2DCubismCore.h" >&2; exit 1; fi
core=$(dirname "$(dirname "$header")")
vendor=Vendor/Cubism
mkdir -p "$vendor"
cp "$header" "$vendor/Live2DCubismCore.h"
link_library() {
  local platform="$1" source="$2" name="$3"
  cp "$source" "$vendor/$name.a"
  printf 'GCC_PREPROCESSOR_DEFINITIONS[sdk=%s*] = $(inherited) AOI_CUBISM=1\n' "$platform"
  printf 'HEADER_SEARCH_PATHS[sdk=%s*] = $(inherited) "$(SRCROOT)/Vendor/Cubism"\n' "$platform"
  printf 'OTHER_LDFLAGS[sdk=%s*] = $(inherited) "$(SRCROOT)/Vendor/Cubism/%s.a"\n' "$platform" "$name"
}
device=$(find "$core" -type f -name 'libLive2DCubismCore.a' -ipath '*ios*' ! -ipath '*simulator*' ! -ipath '*macabi*' -print -quit)
if [[ -z "$device" ]] || ! lipo -verify_arch arm64 "$device"; then
  echo "Missing iPhone arm64 static library" >&2; exit 1
fi
link_library iphoneos "$device" iPhone > Cubism.local.xcconfig
while IFS= read -r sim; do
  if lipo -verify_arch "$(uname -m)" "$sim" 2>/dev/null; then
    link_library iphonesimulator "$sim" Simulator >> Cubism.local.xcconfig
    break
  fi
done < <(find "$core" -type f -name 'libLive2DCubismCore.a' -ipath '*simulator*')
cat Cubism.local.xcconfig
