#!/bin/zsh
set -euo pipefail

project_dir="${0:A:h:h}"
app_dir="$project_dir/dist/划粥.app"
legacy_app_dirs=(
  "$project_dir/dist/断齑.app"
  "$project_dir/dist/Codex Limit Bar.app"
)
contents_dir="$app_dir/Contents"
build_dir="$project_dir/.build/web-release"
module_cache="$project_dir/.build/web-module-cache"
executable="HuazhouWebMenu"
selftest_home="$(mktemp -d /private/tmp/huazhou-selftest.XXXXXX)"
trap 'rm -rf "$selftest_home"' EXIT

required_files=(
  "$project_dir/Sources/WebMenuApp.m"
  "$project_dir/Sources/CLBWebMenuDelegateInternal.h"
  "$project_dir/Sources/CLBPanelInteraction.h"
  "$project_dir/Sources/CLBPanelInteraction.m"
  "$project_dir/Sources/CLBSelfTest.h"
  "$project_dir/Sources/CLBSelfTest.m"
  "$project_dir/Sources/CLBPlanningModel.h"
  "$project_dir/Sources/CLBPlanningModel.m"
  "$project_dir/Sources/CLBStatusBarView.h"
  "$project_dir/Sources/CLBStatusBarView.m"
  "$project_dir/Sources/CLBPanelViews.h"
  "$project_dir/Sources/CLBPanelViews.m"
  "$project_dir/Sources/CLBProvider.h"
  "$project_dir/Sources/CLBProvider.m"
  "$project_dir/Sources/CLBSettingsMenu.h"
  "$project_dir/Sources/CLBSettingsMenu.m"
  "$project_dir/Sources/CLBLocalization.h"
  "$project_dir/Sources/CLBLocalization.m"
  "$project_dir/Sources/QuotaReader.h"
  "$project_dir/Sources/QuotaReader.m"
  "$project_dir/Resources/WebInfo.plist"
  "$project_dir/Resources/HuazhouAppIcon.icns"
)
for required_file in "${required_files[@]}"; do
  [[ -f "$required_file" ]] || { print -u2 "缺少构建输入：$required_file"; exit 1; }
done

rm -rf "$app_dir" "${legacy_app_dirs[@]}"
mkdir -p "$build_dir" "$module_cache" "$contents_dir/MacOS" "$contents_dir/Resources"

clang \
  -fobjc-arc \
  -fmodules \
  -fmodules-cache-path="$module_cache" \
  -mmacosx-version-min=13.0 \
  -O2 \
  -Wall \
  -Wextra \
  -Werror \
  -framework AppKit \
  -framework Foundation \
  -I "$project_dir/Sources" \
  "$project_dir/Sources/WebMenuApp.m" \
  "$project_dir/Sources/CLBPanelInteraction.m" \
  "$project_dir/Sources/CLBSelfTest.m" \
  "$project_dir/Sources/CLBPlanningModel.m" \
  "$project_dir/Sources/CLBStatusBarView.m" \
  "$project_dir/Sources/CLBPanelViews.m" \
  "$project_dir/Sources/CLBProvider.m" \
  "$project_dir/Sources/CLBSettingsMenu.m" \
  "$project_dir/Sources/CLBLocalization.m" \
  "$project_dir/Sources/QuotaReader.m" \
  -o "$build_dir/$executable"

selftest_output="$(CFFIXED_USER_HOME="$selftest_home" "$build_dir/$executable" --self-test)"
print -r -- "$selftest_output"
[[ "$selftest_output" == *"WebMenuApp self-test: PASS"* ]] || {
  print -u2 "隔离自测未报告完成，构建中止"
  exit 1
}
cp "$build_dir/$executable" "$contents_dir/MacOS/$executable"
cp "$project_dir/Resources/WebInfo.plist" "$contents_dir/Info.plist"
cp "$project_dir/Resources/HuazhouAppIcon.icns" "$contents_dir/Resources/HuazhouAppIcon.icns"
chmod 755 "$contents_dir/MacOS/$executable"
/usr/bin/plutil -lint "$contents_dir/Info.plist"

if [[ -d "$contents_dir/Helpers" || -d "$contents_dir/Resources/Web" ]] \
  || [[ -n "$(find "$app_dir" -type f \( -iname '*HuazhouHookGate*' -o -name '*.jsonl' -o -iname '*session*' -o -iname '*pie*' \) -print -quit)" ]]; then
  print -u2 "发布包含禁止的 Hook/Web/session/pie 资源"
  exit 1
fi

/usr/bin/codesign --force --deep --sign - "$app_dir"
/usr/bin/codesign --verify --deep --strict --verbose=2 "$app_dir"
print "$app_dir"
