#!/usr/bin/env bash
set -euo pipefail

# Compiles Blood `gutffi` into dual-slice `Generated/GutLogCore.xcframework`
# (arm64 iOS Simulator + arm64 iPhoneOS) with a Clang modulemap for direct `import GutLogCore` in Swift.

export PATH="$HOME/.blood/bin:$PATH"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

BLOOD_MODE="--dev"
for arg in "$@"; do
  case "$arg" in
    --release) BLOOD_MODE="--release" ;;
    *)
      echo "Unknown option: $arg" >&2
      exit 2
      ;;
  esac
done

command -v blood >/dev/null 2>&1 || {
  echo "error: blood compiler not found in PATH or ~/.blood/bin." >&2
  exit 1
}

export BLOOD_IOS_SDK="${BLOOD_IOS_SDK:-$(xcrun --sdk iphoneos --show-sdk-path)}"
export BLOOD_IOS_SIMULATOR_SDK="${BLOOD_IOS_SIMULATOR_SDK:-$(xcrun --sdk iphonesimulator --show-sdk-path)}"

STAGE_SIM="$ROOT/dist/blood-ios/sim"
STAGE_DEV="$ROOT/dist/blood-ios/device"
OUT_XCFW="$ROOT/Generated/GutLogCore.xcframework"

rm -rf "$STAGE_SIM" "$STAGE_DEV" "$OUT_XCFW"
mkdir -p "$STAGE_SIM/headers" "$STAGE_DEV/headers" "$ROOT/Generated"

echo "==> Blood version: $(blood --version)"
echo "==> Building gutffi staticlib for ios-sim-arm64 ($BLOOD_MODE)..."
blood build gutffi $BLOOD_MODE --target ios-sim-arm64 --emit staticlib \
  --emit-header "$STAGE_SIM/headers/GutLogCore.h" \
  -o "$STAGE_SIM/libgutlog_core.a"

echo "==> Building gutffi staticlib for ios-arm64 ($BLOOD_MODE)..."
blood build gutffi $BLOOD_MODE --target ios-arm64 --emit staticlib \
  --emit-header "$STAGE_DEV/headers/GutLogCore.h" \
  -o "$STAGE_DEV/libgutlog_core.a"

cat > "$STAGE_SIM/headers/module.modulemap" <<'EOF'
module GutLogCore {
    header "GutLogCore.h"
    export *
}
EOF
cp -f "$STAGE_SIM/headers/module.modulemap" "$STAGE_DEV/headers/module.modulemap"

echo "==> Packaging Generated/GutLogCore.xcframework..."
xcodebuild -create-xcframework \
  -library "$STAGE_SIM/libgutlog_core.a" -headers "$STAGE_SIM/headers" \
  -library "$STAGE_DEV/libgutlog_core.a" -headers "$STAGE_DEV/headers" \
  -output "$OUT_XCFW"

echo "==> Built $OUT_XCFW"
