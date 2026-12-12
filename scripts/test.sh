#!/usr/bin/env bash
# Run all package tests and build the Mac and the iOS app.
set -euo pipefail
cd "$(dirname "$0")/.."
swift test --package-path Packages/MinaKit
xcodebuild -project Mina.xcodeproj -scheme Mina -destination 'platform=macOS' -skipPackagePluginValidation build CODE_SIGNING_ALLOWED=NO -quiet
# The iOS app (simulator; it shares the store and the task, list and knowledge slices).
xcodebuild -project Mina.xcodeproj -scheme MinaMobile -destination 'generic/platform=iOS Simulator' -skipPackagePluginValidation build CODE_SIGNING_ALLOWED=NO -quiet
echo "✅ Build and tests passed"
