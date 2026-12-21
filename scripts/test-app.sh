#!/usr/bin/env bash
# Runs the app target's unit tests (App/Tests), unsigned. `scripts/test.sh` covers only the packages.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
xcodegen generate --spec "$root/src/mac/project.yml" --quiet
xcodebuild test -project "$root/src/mac/Riftglass.xcodeproj" -scheme Riftglass \
  -derivedDataPath "$root/build/DerivedData" -destination 'platform=macOS,arch=arm64' -quiet \
  CODE_SIGNING_ALLOWED=NO CODE_SIGN_IDENTITY="" "$@"
echo "App tests passed"
