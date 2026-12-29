#!/bin/zsh
set -euo pipefail

cd "${0:A:h:h}"
build_args=(
    -project SettingsUI.xcodeproj
    -scheme SettingsUI
    -configuration Release
    -destination 'generic/platform=macOS'
)

print "Building SettingsUI (Release)"
xcodebuild -quiet "${build_args[@]}" build

settings=$(xcodebuild "${build_args[@]}" -showBuildSettings -json)
product_dir=$(plutil -extract 0.buildSettings.TARGET_BUILD_DIR raw - <<< "$settings")
product_name=$(plutil -extract 0.buildSettings.FULL_PRODUCT_NAME raw - <<< "$settings")
built_app="$product_dir/$product_name"
codesign --verify --all-architectures --deep --strict "$built_app"

# Restart only this build if it is already running.
executable="$product_dir/$(plutil -extract 0.buildSettings.EXECUTABLE_PATH raw - <<< "$settings")"
for pid in $(pgrep -x SettingsUI || true); do
    if [[ "$(ps -p "$pid" -o comm=)" == "$executable" ]]; then
        kill "$pid"
    fi
done

print "Launching $built_app"
open -n "$built_app"
