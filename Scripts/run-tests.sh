#!/bin/sh
set -eu

package_root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
xcode_contents_directory=$(dirname "$(xcode-select -p)")
swiftpm_support_directory="$xcode_contents_directory/SharedFrameworks/SwiftPM.framework/Versions/A/SharedSupport"

SWIFTPM_CUSTOM_LIBS_DIR="$swiftpm_support_directory" \
    swift package --package-path "$package_root" describe >/dev/null
swift test --package-path "$package_root"
