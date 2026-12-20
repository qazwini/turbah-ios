#!/bin/zsh
# Uploads Tools/Screenshots/Output to a version's English (US) listing in App Store Connect.
#   ASC_KEY_ID=… ASC_ISSUER_ID=… ./Tools/upload_screenshots.sh 2.0
# The API key must be at ~/.appstoreconnect/private_keys/AuthKey_<ASC_KEY_ID>.p8.
# Screenshots are added after any already in each slot; remove old ones in App Store Connect.
set -euo pipefail
cd "${0:A:h}/.."
version=${1:?usage: upload_screenshots.sh <version>}
binary="${TMPDIR:-/tmp}/turbah-upload-screenshots"
swiftc -O -o "$binary" Tools/Screenshots/ASC.swift Tools/Screenshots/Upload.swift
"$binary" "$version" \
  APP_IPHONE_67="Tools/Screenshots/Output/iPhone 18 Pro Max" \
  APP_IPAD_PRO_3GEN_129="Tools/Screenshots/Output/iPad Pro 13-inch (M5)"
