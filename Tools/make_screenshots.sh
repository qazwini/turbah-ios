#!/bin/zsh
# Makes every App Store screenshot, captioned, at Apple's sizes:
#   iPhone 6.9" (iPhone 18 Pro Max) and iPad 13" (iPad Pro 13-inch).
# Output goes to Tools/Screenshots/Output/<device>/NN-name.png.
#
# Compass shots use simulated sensors. ARKit doesn't run in the simulator, so the AR shots use
# the app's debug screenshot mode, which draws the real turbah and guidance over
# Tools/Screenshots/floor.jpg (see ARScreenshotStage.swift). Re-run after any design change.
set -euo pipefail
cd "${0:A:h}/.."

ROOT=$PWD
OUT="$ROOT/Tools/Screenshots/Output"
FLOOR="$ROOT/Tools/Screenshots/floor.jpg"
DERIVED="${TMPDIR:-/tmp}/turbah-screenshots"
APP="$DERIVED/Build/Products/Debug-iphonesimulator/Turbah.app"
BUNDLE=com.MMQ.Turbah
DEVICES=("iPhone 18 Pro Max" "iPad Pro 13-inch (M5)")

# name | caption | launch arguments
SHOTS=(
  "01-qibla|Face the Qibla from anywhere|-selectedSite kaaba -TurbahDemoHeading 52"
  "02-turbah|Place a turbah facing the Qibla|-selectedSite kaaba -TurbahDemoHeading 52 -TurbahScreenshotAR placed"
  "03-shrines|Turn toward the holy shrines|-selectedSite imamHussain -TurbahDemoHeading 42.1"
  "04-guidance|Guided until you're facing the right way|-selectedSite kaaba -TurbahDemoHeading 52 -TurbahScreenshotAR turn"
  "05-details|Bearing and distance at a glance|-selectedSite kaaba -TurbahDemoHeading 70 -showsCompassDetails <true/>"
)

udid_for() {
  xcrun simctl list devices available | grep -F "    $1 (" | head -1 | grep -oE '[0-9A-F-]{36}'
}

first=$(udid_for "${DEVICES[1]}")
echo "Building…"
xcodebuild build -scheme Turbah -destination "platform=iOS Simulator,id=$first" \
  -derivedDataPath "$DERIVED" -skipMacroValidation -skipPackagePluginValidation -quiet

for device in "${DEVICES[@]}"; do
  udid=$(udid_for "$device")
  dir="$OUT/$device"
  mkdir -p "$dir/raw"
  echo "$device…"
  xcrun simctl boot "$udid" 2>/dev/null || true
  xcrun simctl bootstatus "$udid" -b >/dev/null
  xcrun simctl status_bar "$udid" override --time 9:41 --batteryState charged --batteryLevel 100 \
    --wifiBars 3 --cellularMode active --cellularBars 4
  xcrun simctl ui "$udid" appearance dark
  xcrun simctl install "$udid" "$APP"
  xcrun simctl privacy "$udid" grant location "$BUNDLE"
  xcrun simctl privacy "$udid" grant camera "$BUNDLE"

  # RealityKit takes a while to draw its first frame after an install; warm it up so the AR
  # shots don't come out without the turbah.
  xcrun simctl launch --terminate-running-process "$udid" "$BUNDLE" \
    -TurbahDemoSensors YES -TurbahScreenshotFloor "$FLOOR" -TurbahScreenshotAR placed >/dev/null
  sleep 15

  for shot in "${SHOTS[@]}"; do
    IFS='|' read -r name caption args <<< "$shot"
    xcrun simctl launch --terminate-running-process "$udid" "$BUNDLE" \
      -TurbahDemoSensors YES -TurbahScreenshotFloor "$FLOOR" ${=args} >/dev/null
    sleep 7
    xcrun simctl io "$udid" screenshot "$dir/raw/$name.png" >/dev/null 2>&1
    swift Tools/Screenshots/Compose.swift "$dir/raw/$name.png" "$dir/$name.png" "$caption"
    # App Store Connect rejects screenshots with an alpha channel.
    sips -s format png -s formatOptions default "$dir/$name.png" >/dev/null
    magick "$dir/$name.png" -alpha off "$dir/$name.png" 2>/dev/null || true
    echo "  $name"
  done
  xcrun simctl terminate "$udid" "$BUNDLE" 2>/dev/null || true
  # Leave the next launch on the compass with real defaults.
  xcrun simctl spawn "$udid" defaults delete "$BUNDLE" showsCompassDetails 2>/dev/null || true
done
echo "Done: $OUT"
