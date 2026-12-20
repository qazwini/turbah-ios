#!/bin/zsh
# Uploads Tools/Screenshots/Output to a version's English (US) and Arabic listings in App Store
# Connect.
#   ASC_KEY_ID=… ASC_ISSUER_ID=… ./Tools/upload_screenshots.sh 2.0
# The API key must be at ~/.appstoreconnect/private_keys/AuthKey_<ASC_KEY_ID>.p8.
# It replaces every screenshot already in those listings.
set -euo pipefail
cd "${0:A:h}/.."
version=${1:?usage: upload_screenshots.sh <version>}
binary="${TMPDIR:-/tmp}/turbah-upload-screenshots"
swiftc -O -o "$binary" Tools/AppStore/ASC.swift Tools/Screenshots/Upload.swift
for language locale in en en-US ar ar-SA; do
  "$binary" "$version" "$locale" \
    APP_IPHONE_67="Tools/Screenshots/Output/$language/iPhone 18 Pro Max" \
    APP_IPAD_PRO_3GEN_129="Tools/Screenshots/Output/$language/iPad Pro 13-inch (M5)" \
    APP_IPHONE_DUO="Tools/Screenshots/Output/$language/iPhone Duo"
done
