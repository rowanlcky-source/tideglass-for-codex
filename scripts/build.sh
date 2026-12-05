#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
app=dist/Tideglass.app
target="$app/Contents"
mkdir -p "$target/MacOS" "$target/Resources" .build
cp Resources/Info.plist "$target/Info.plist"
cp themes/*.txt "$target/Resources/"
if [[ -f Resources/Tideglass.icns ]]; then cp Resources/Tideglass.icns "$target/Resources/"; fi
pids=()
for arch in arm64 x86_64; do
  xcrun swiftc -O -target "$arch-apple-macos13" Sources/*.swift -o ".build/Tideglass-$arch" &
  pids+=("$!")
done
# Also fail if one compiler exits early and leaves an older binary.
for pid in "${pids[@]}"; do wait "$pid"; done
lipo -create .build/Tideglass-{arm64,x86_64} -output "$target/MacOS/Tideglass"
codesign --force --options runtime --sign "${TIDEGLASS_SIGN_ID:--}" "$app"
