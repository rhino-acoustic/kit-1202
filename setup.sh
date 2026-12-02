#!/bin/sh
# setup.sh - download the kit (about 830 MB) next to this file into ./kit and check sha256. Run once (macOS).
# usage: sh setup.sh
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
URL="https://github.com/rhino-acoustic/kit-1202/releases/download/r1/b13_1202.zip"
SHA="8f5ae29348bf4ad510b677e32fd856468ff0f065f0f6a6f5c02645d67d9fbf05"
ZIP="$HERE/b13_1202.zip"
KIT="$HERE/kit"

if [ -x "$KIT/bin/pc_check_macos_arm64" ] && [ -f "$KIT/run.sh" ]; then
  echo "kit already here: $KIT"
  exit 0
fi
if [ ! -f "$ZIP" ]; then
  echo "downloading $URL"
  curl -fL "$URL" -o "$ZIP"
fi
H="$(shasum -a 256 "$ZIP" | awk '{print $1}')"
if [ "$H" != "$SHA" ]; then
  echo "sha256 mismatch: $H (expected $SHA). Delete $ZIP and run again." >&2
  exit 1
fi
mkdir -p "$KIT"
unzip -q -o "$ZIP" -d "$KIT"
chmod +x "$KIT/run.sh" "$KIT/bin/pc_check_macos_arm64" "$KIT/bin/pc_check_macos_x64" "$KIT/bin/eg2_tidy_macos_arm64" "$KIT/bin/eg2_tidy_macos_x64"
if command -v xattr >/dev/null 2>&1; then
  xattr -dr com.apple.quarantine "$KIT/bin" 2>/dev/null || true
fi
if command -v codesign >/dev/null 2>&1; then
  for b in "$KIT/bin/pc_check_macos_arm64" "$KIT/bin/pc_check_macos_x64" "$KIT/bin/eg2_tidy_macos_arm64" "$KIT/bin/eg2_tidy_macos_x64"; do
    codesign -s - --force "$b" 2>/dev/null || true
  done
fi
echo "ok: $KIT"
