#!/bin/zsh
# Sets a version's App Store listing text from Tools/AppStore/listing.json, for every locale in it.
#   ASC_KEY_ID=… ASC_ISSUER_ID=… ./Tools/upload_listing.sh 2.0
# The API key must be at ~/.appstoreconnect/private_keys/AuthKey_<ASC_KEY_ID>.p8.
set -euo pipefail
cd "${0:A:h}/.."
version=${1:?usage: upload_listing.sh <version>}
binary="${TMPDIR:-/tmp}/turbah-upload-listing"
swiftc -O -o "$binary" Tools/AppStore/ASC.swift Tools/AppStore/Listing.swift
"$binary" "$version" Tools/AppStore/listing.json
