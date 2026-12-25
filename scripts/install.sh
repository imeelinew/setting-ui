#!/bin/zsh
set -euo pipefail

# Build a Release copy of SettingsUI in Xcode's default DerivedData cache,
# verify its code signature, install atomically into /Applications, and launch it.

script_dir="${0:A:h}"
repo_root="${script_dir:h}"
app_name="SettingsUI"
installed_app="/Applications/${app_name}.app"

cd "$repo_root"

built_app=$(python3 "$script_dir/xcode-path.py" Release)

if pgrep -xq "$app_name"; then
    print "Quitting $app_name"
    osascript -e "tell application \"$app_name\" to quit" >/dev/null 2>&1 || true
    for _ in {1..20}; do
        pgrep -xq "$app_name" || break
        sleep 0.5
    done
    if pgrep -xq "$app_name"; then
        pkill -x "$app_name" 2>/dev/null || true
        sleep 0.5
    fi
fi

print "Building Release"
xcodebuild \
    -quiet \
    -project "$repo_root/${app_name}.xcodeproj" \
    -scheme "$app_name" \
    -configuration Release \
    -destination 'generic/platform=macOS' \
    build

[[ -d "$built_app" ]] || {
    print -u2 "Built app not found: $built_app"
    exit 70
}

print "Installing to $installed_app"
stage_dir=$(mktemp -d "/Applications/.${app_name}-install.XXXXXX")
trap 'rm -rf "$stage_dir"' EXIT
/usr/bin/ditto "$built_app" "$stage_dir/${app_name}.app"
/usr/bin/codesign --verify --all-architectures --deep --strict "$stage_dir/${app_name}.app"

if [[ -e "$installed_app" ]]; then
    mv "$installed_app" "$stage_dir/Previous.app"
fi
mv "$stage_dir/${app_name}.app" "$installed_app"
if ! /usr/bin/codesign --verify --all-architectures --deep --strict "$installed_app"; then
    mv "$installed_app" "$stage_dir/Failed.app"
    [[ ! -e "$stage_dir/Previous.app" ]] || mv "$stage_dir/Previous.app" "$installed_app"
    exit 70
fi

print "Installed: $installed_app"
/usr/bin/open "$installed_app"
