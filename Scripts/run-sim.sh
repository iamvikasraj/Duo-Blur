#!/usr/bin/env bash
#
# run-sim.sh — build & run Duo-Blur on THE pinned simulator, and nothing else.
#
# We only ever work with ONE simulator for iPhone Duo:
#
#     device : iPad Pro 11-inch (M4)   (named "iPad Pro 11 (27)")
#     runtime: iOS 27.0
#     orient : landscape
#
# The app is landscape-locked for iPad (UISupportedInterfaceOrientations_iPad),
# so its content is always landscape; this script also shuts down every other
# booted simulator, reuses the single canonical device (creating it only if it's
# missing, and collapsing any duplicates), boots it, and rotates it to landscape.
#
# Usage:
#   ./Scripts/run-sim.sh            # build, install, launch
#   ./Scripts/run-sim.sh shot       # ...then save a screenshot to ./sim-shot.png
#   ./Scripts/run-sim.sh shot x.png # ...to a path you choose
#
set -euo pipefail

DEVICE_NAME="iPad Pro 11 (27)"
DEVICE_TYPE="com.apple.CoreSimulator.SimDeviceType.iPad-Pro-11-inch-M4-8GB"
RUNTIME="com.apple.CoreSimulator.SimRuntime.iOS-27-0"
SCHEME="Duo-Blur"
PROJECT="Duo-Blur.xcodeproj"

cd "$(dirname "$0")/.."

# ---- only our simulator runs -------------------------------------------------
# Shut down anything already booted so we never accumulate stray simulators.
xcrun simctl shutdown all 2>/dev/null || true

# ---- resolve THE canonical device (find one, dedupe extras, or create) -------
udid=$(python3 - "$DEVICE_NAME" "$DEVICE_TYPE" "$RUNTIME" <<'PY'
import json, subprocess, sys
name, dtype, runtime = sys.argv[1], sys.argv[2], sys.argv[3]
data = json.loads(subprocess.check_output(["xcrun","simctl","list","devices","-j"]))
matches = [d["udid"] for rt, devs in data["devices"].items()
           if "iOS-27" in rt for d in devs if d["name"] == name]
if matches:
    keep = matches[0]
    for extra in matches[1:]:                       # never leave duplicates behind
        subprocess.run(["xcrun","simctl","delete",extra])
else:
    keep = subprocess.check_output(["xcrun","simctl","create",name,dtype,runtime]).decode().strip()
print(keep)
PY
)
echo "Simulator: $DEVICE_NAME  $udid"

# ---- boot + show in landscape ------------------------------------------------
xcrun simctl boot "$udid" 2>/dev/null || true
xcrun simctl bootstatus "$udid" >/dev/null 2>&1 || true
open -a Simulator --args -CurrentDeviceUDID "$udid" || true

# NOTE: we used to send Cmd+Left here to rotate Simulator.app to landscape. This
# Mac has no Simulator.app (Xcode 27 doesn't ship it), so that keystroke went to
# whatever app was frontmost — the Claude app, whose simulator panel reads Cmd+Left
# as "rotate device". That silently rotated the device on every run, flipping the
# screenshot orientation and every tap coordinate. The app is landscape-locked, and
# `shot` de-rotates by aspect ratio, so no rotation step is needed.

# ---- build -------------------------------------------------------------------
echo "Building $SCHEME (Debug)…"
xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Debug \
  -destination "id=$udid" -derivedDataPath DerivedData \
  build

APP=$(find DerivedData/Build/Products -maxdepth 2 -name "*.app" | head -1)
BID=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$APP/Info.plist")

# ---- install + launch --------------------------------------------------------
xcrun simctl install "$udid" "$APP"
xcrun simctl launch "$udid" "$BID"
echo "Launched $BID"

# ---- optional screenshot -----------------------------------------------------
# If the sim window is still portrait, simctl grabs a portrait framebuffer with
# the landscape content rotated inside it — rotate it upright. If it's already
# landscape, keep as-is. Chosen by captured aspect ratio, so it's correct either
# way. (If a capture ever comes out upside-down, flip 270 → 90.)
if [ "${1:-}" = "shot" ]; then
  out="${2:-sim-shot.png}"
  sleep 2
  tmp=$(mktemp -t duosim).png
  xcrun simctl io "$udid" screenshot "$tmp"
  w=$(sips -g pixelWidth  "$tmp" | awk '/pixelWidth/{print $2}')
  h=$(sips -g pixelHeight "$tmp" | awk '/pixelHeight/{print $2}')
  if [ "$w" -lt "$h" ]; then
    sips -r 270 "$tmp" --out "$out" >/dev/null
  else
    cp "$tmp" "$out"
  fi
  rm -f "$tmp"
  echo "Screenshot: $out"
fi
