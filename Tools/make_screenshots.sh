#!/bin/zsh
# Makes every App Store screenshot, captioned, at Apple's sizes:
#   iPhone 6.9" (iPhone 18 Pro Max), iPad 13" (iPad Pro 13-inch) and iPhone Duo.
# The iPhone Duo simulator must be open (Simulator › Device › Posture › Open) before running:
# App Store screenshots show its large inner screen, and simctl can't move the hinge.
# in English and Arabic. Output goes to Tools/Screenshots/Output/<language>/<device>/NN-name.png.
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
DEVICES=("iPhone 18 Pro Max" "iPad Pro 13-inch (M5)" "iPhone Duo")

LANGUAGES=(en ar)

# name | launch arguments
SHOTS=(
  "01-qibla|-selectedSite kaaba -TurbahDemoHeading 52"
  "02-turbah|-selectedSite kaaba -TurbahDemoHeading 52 -TurbahScreenshotAR placed"
  "03-shrines|-selectedSite imamHussain -TurbahDemoHeading 42.1"
)

# Captions, keyed by "<language>:<shot name>".
typeset -A CAPTIONS
CAPTIONS=(
  en:01-qibla   "Face the Qibla from anywhere"
  en:02-turbah  "Place a turbah facing the Qibla"
  en:03-shrines "Turn toward the holy shrines"
  ar:01-qibla   "اتجه إلى القبلة من أي مكان"
  ar:02-turbah  "ضع التربة باتجاه القبلة"
  ar:03-shrines "توجّه نحو العتبات المقدسة"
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
  echo "$device…"
  xcrun simctl boot "$udid" 2>/dev/null || true
  xcrun simctl bootstatus "$udid" -b >/dev/null
  xcrun simctl status_bar "$udid" override --time 9:41 --batteryState charged --batteryLevel 100 \
    --wifiBars 3 --cellularMode active --cellularBars 4
  xcrun simctl ui "$udid" appearance dark
  xcrun simctl install "$udid" "$APP"
  xcrun simctl privacy "$udid" grant location "$BUNDLE"
  xcrun simctl privacy "$udid" grant camera "$BUNDLE"
  # The Duo has two screens; capture the large inner one (LCD-1).
  display=()
  [[ $device == "iPhone Duo" ]] && display=(--display=LCD-1)

  # RealityKit takes a while to draw its first frame after an install; warm it up so the AR
  # shots don't come out without the turbah.
  xcrun simctl launch --terminate-running-process "$udid" "$BUNDLE" \
    -TurbahDemoSensors YES -TurbahScreenshotFloor "$FLOOR" -TurbahScreenshotAR placed >/dev/null
  sleep 15

  for language in "${LANGUAGES[@]}"; do
    dir="$OUT/$language/$device"
    mkdir -p "$dir/raw"
    for shot in "${SHOTS[@]}"; do
      IFS='|' read -r name args <<< "$shot"
      xcrun simctl launch --terminate-running-process "$udid" "$BUNDLE" \
        -AppleLanguages "($language)" -AppleLocale "$language" \
        -TurbahDemoSensors YES -TurbahScreenshotFloor "$FLOOR" ${=args} >/dev/null
      sleep 7
      xcrun simctl io "$udid" screenshot "${display[@]}" "$dir/raw/$name.png" >/dev/null 2>&1
      if [[ $device == "iPhone Duo" ]] && (( $(magick "$dir/raw/$name.png" -format '%[fx:int(mean*1000)]' info:) < 5 )); then
        echo "The iPhone Duo's inner screen is dark: open it in Simulator (Device › Posture › Open) and run again." >&2
        exit 1
      fi
      swift Tools/Screenshots/Compose.swift "$dir/raw/$name.png" "$dir/$name.png" "${CAPTIONS[$language:$name]}"
      # App Store Connect rejects screenshots with an alpha channel.
      magick "$dir/$name.png" -alpha off "$dir/$name.png"
      echo "  $language $name"
    done
  done
  xcrun simctl terminate "$udid" "$BUNDLE" 2>/dev/null || true
  # Leave the next launch on the compass with real defaults.
  xcrun simctl spawn "$udid" defaults delete "$BUNDLE" showsCompassDetails 2>/dev/null || true
done
echo "Done: $OUT"
