#!/bin/zsh
set -euo pipefail

project_dir="${0:A:h:h}"
build_script="$project_dir/scripts/build-web-app.sh"
dist_app="$project_dir/dist/划粥.app"
legacy_dist_apps=(
  "$project_dir/dist/断齑.app"
  "$project_dir/dist/Codex Limit Bar.app"
)
install_parent="${HUAZHOU_INSTALL_PARENT:-$HOME/Applications}"
install_app="$install_parent/划粥.app"
executable="HuazhouWebMenu"
bundle_identifier="io.github.Houxu-CHEN.Huazhou"
user_uid="$(id -u)"
launch_domain="gui/$user_uid"
launch_agent="$HOME/Library/LaunchAgents/$bundle_identifier.plist"
backup_root="${HUAZHOU_BACKUP_ROOT:-$HOME/Library/Application Support/划粥/Backups}"
full_verify=0

if [[ "${1:-}" == "--full-verify" ]]; then
  full_verify=1
elif [[ $# -gt 0 ]]; then
  print -u2 "用法：${0:t} [--full-verify]"
  exit 2
fi

native_inputs=(
  Sources/WebMenuApp.m
  Sources/CLBWebMenuDelegateInternal.h
  Sources/CLBPanelInteraction.h
  Sources/CLBPanelInteraction.m
  Sources/CLBSelfTest.h
  Sources/CLBSelfTest.m
  Sources/CLBPlanningModel.h
  Sources/CLBPlanningModel.m
  Sources/CLBStatusBarView.h
  Sources/CLBStatusBarView.m
  Sources/CLBPanelViews.h
  Sources/CLBPanelViews.m
  Sources/CLBProvider.h
  Sources/CLBProvider.m
  Sources/CLBSettingsMenu.h
  Sources/CLBSettingsMenu.m
  Sources/CLBLocalization.h
  Sources/CLBLocalization.m
  Sources/QuotaReader.h
  Sources/QuotaReader.m
  Resources/WebInfo.plist
  Resources/HuazhouAppIcon.icns
  scripts/build-web-app.sh
  scripts/deploy-local.sh
)
for input in $native_inputs; do
  [[ -f "$project_dir/$input" ]] || { print -u2 "缺少输入：$input"; exit 1; }
done

manifest_dir="$(mktemp -d /private/tmp/huazhou-manifest.XXXXXX)"
stage_root=""
trap '[[ -n "$stage_root" && -d "$stage_root" ]] && rm -rf "$stage_root"; rm -rf "$manifest_dir"' EXIT
native_manifest="$manifest_dir/native.sha256"

: > "$native_manifest"
for relative in $native_inputs; do
  hash="$(/usr/bin/shasum -a 256 "$project_dir/$relative" | /usr/bin/awk '{print $1}')"
  print -r -- "$relative\t$hash" >> "$native_manifest"
done
/usr/bin/sort "$native_manifest" -o "$native_manifest"

installed_manifest="$install_app/Contents/Resources/HuazhouNativeInputs.sha256"
mode="native"
changed_files=("首次记录构建输入")
if [[ -f "$installed_manifest" ]]; then
  if cmp -s "$native_manifest" "$installed_manifest"; then
    mode="no-op"
    changed_files=()
  else
    changed_files=(${(f)"$(comm -3 "$installed_manifest" "$native_manifest" \
      | sed 's/^[[:space:]]*//' | sed 's/\\t.*//' | sort -u)"})
  fi
fi

assert_release_package() {
  local app="$1"
  /usr/bin/plutil -lint "$app/Contents/Info.plist" >/dev/null
  /usr/bin/codesign --verify --deep --strict "$app"
  [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Contents/Info.plist")" == "$bundle_identifier" ]]
  [[ -f "$app/Contents/Resources/HuazhouAppIcon.icns" ]]
  [[ ! -d "$app/Contents/Helpers" ]]
  [[ ! -d "$app/Contents/Resources/Web" ]]
  [[ -z "$(find "$app" -type f \( -iname '*HuazhouHookGate*' -o -name '*.jsonl' \
    -o -iname '*session*' -o -iname '*pie*' \) -print -quit)" ]]
}

install_launch_agent() {
  local candidate="$manifest_dir/$bundle_identifier.plist"
  mkdir -p "${launch_agent:h}"
  /usr/bin/python3 -c 'import plistlib, sys; plistlib.dump({"Label": sys.argv[3], "LimitLoadToSessionType": ["Aqua"], "ProcessType": "Interactive", "ProgramArguments": ["/usr/bin/open", "-g", sys.argv[2]], "RunAtLoad": True}, open(sys.argv[1], "wb"), fmt=plistlib.FMT_XML)' \
    "$candidate" "$install_app" "$bundle_identifier"
  /usr/bin/plutil -lint "$candidate" >/dev/null
  cmp -s "$candidate" "$launch_agent" || cp "$candidate" "$launch_agent"
  /bin/launchctl bootout "$launch_domain/$bundle_identifier" >/dev/null 2>&1 || true
  /bin/launchctl bootstrap "$launch_domain" "$launch_agent"
}

run_isolated_selftest() {
  local app="$1"
  local before="$manifest_dir/production-defaults-before.plist"
  local after="$manifest_dir/production-defaults-after.plist"
  local selftest_home="$manifest_dir/selftest-home"
  mkdir -p "$selftest_home"
  /usr/bin/defaults export io.github.Houxu-CHEN.Huazhou "$before" >/dev/null
  CFFIXED_USER_HOME="$selftest_home" "$app/Contents/MacOS/$executable" --self-test >/dev/null
  /usr/bin/defaults export io.github.Houxu-CHEN.Huazhou "$after" >/dev/null
  cmp -s "$before" "$after" || {
    print -u2 "self-test 改动了生产偏好，停止部署"
    exit 1
  }
}

build_seconds=0
sign_seconds=0
install_seconds=0
backup="—"
reader="未运行"

if [[ "$mode" == "native" ]]; then
  mkdir -p "$install_parent"
  stage_root="$(mktemp -d "$install_parent/.huazhou-deploy.XXXXXX")"
  staged_app="$stage_root/划粥.app"

  build_started="$(date +%s)"
  "$build_script" >/dev/null
  /usr/bin/ditto "$dist_app" "$staged_app"
  mkdir -p "$staged_app/Contents/Resources"
  cp "$native_manifest" "$staged_app/Contents/Resources/HuazhouNativeInputs.sha256"
  build_seconds=$(( $(date +%s) - build_started ))

  sign_started="$(date +%s)"
  /usr/bin/codesign --force --deep --sign - "$staged_app" >/dev/null
  assert_release_package "$staged_app"
  run_isolated_selftest "$staged_app"
  sign_seconds=$(( $(date +%s) - sign_started ))

  if [[ "${HUAZHOU_DEPLOY_FAIL_AFTER_STAGE:-0}" == "1" ]]; then
    print -u2 "测试注入：staging 完成后停止，现有安装未改动"
    exit 75
  fi

  install_started="$(date +%s)"
  timestamp="$(date +%Y%m%d-%H%M%S)"
  [[ -d "$install_app" ]] && backup="$install_parent/划粥.app.backup-$timestamp"
  /usr/bin/osascript -e 'tell application "划粥" to quit' >/dev/null 2>&1 || true
  /usr/bin/pkill -x -u "$user_uid" "$executable" >/dev/null 2>&1 || true
  for _ in {1..20}; do
    /usr/bin/pgrep -x -u "$user_uid" "$executable" >/dev/null || break
    sleep 0.1
  done
  [[ -d "$install_app" ]] && mv "$install_app" "$backup"
  if ! mv "$staged_app" "$install_app"; then
    [[ -d "$backup" && ! -d "$install_app" ]] && mv "$backup" "$install_app"
    print -u2 "覆盖安装失败，已恢复旧 App"
    exit 1
  fi
  rmdir "$stage_root"
  stage_root=""
  if ! /usr/bin/open -g "$install_app"; then
    failed_app="$install_parent/划粥.app.failed-$timestamp"
    mv "$install_app" "$failed_app"
    [[ -d "$backup" ]] && mv "$backup" "$install_app" && /usr/bin/open -g "$install_app"
    print -u2 "新 App 启动失败，已恢复旧 App；失败包：$failed_app"
    exit 1
  fi
  install_seconds=$(( $(date +%s) - install_started ))
fi

assert_release_package "$install_app"
[[ "$mode" == "native" ]] || run_isolated_selftest "$install_app"
install_launch_agent
/usr/bin/pkill -x -u "$user_uid" CodexLimitBar >/dev/null 2>&1 || true
reader="$($project_dir/scripts/test-quota-reader.sh --live | tail -n 1)"
for _ in {1..30}; do
  /usr/bin/pgrep -x -u "$user_uid" "$executable" >/dev/null && break
  sleep 0.1
done
running_pids="$(/usr/bin/pgrep -x -u "$user_uid" "$executable" 2>/dev/null || true)"
running_count="$(print -r -- "$running_pids" | /usr/bin/awk 'NF { count++ } END { print count + 0 }')"
running_path=""
if [[ "$running_count" == "1" ]]; then
  running_path="$(/bin/ps -p "$running_pids" -o command= | /usr/bin/sed 's/^[[:space:]]*//')"
fi
if [[ "$running_count" != "1" || "$running_path" != "$install_app/Contents/MacOS/$executable" ]]; then
  /usr/bin/pkill -x -u "$user_uid" "$executable" >/dev/null 2>&1 || true
  /usr/bin/pkill -x -u "$user_uid" CodexLimitBar >/dev/null 2>&1 || true
  /usr/bin/open -g "$install_app"
  for _ in {1..30}; do
    [[ "$(/usr/bin/pgrep -x -u "$user_uid" "$executable" 2>/dev/null | /usr/bin/wc -l | tr -d ' ' || true)" == "1" ]] && break
    sleep 0.1
  done
fi
running_pids="$(/usr/bin/pgrep -x -u "$user_uid" "$executable" 2>/dev/null || true)"
running_count="$(print -r -- "$running_pids" | /usr/bin/awk 'NF { count++ } END { print count + 0 }')"
[[ "$running_count" == "1" ]] || { print -u2 "预期一个划粥进程，实际为 $running_count"; exit 1; }
running_path="$(/bin/ps -p "$running_pids" -o command= | /usr/bin/sed 's/^[[:space:]]*//')"
[[ "$running_path" == "$install_app/Contents/MacOS/$executable" ]] || { print -u2 "运行的不是正式安装版本：$running_path"; exit 1; }
! /usr/bin/pgrep -x -u "$user_uid" CodexLimitBar >/dev/null || { print -u2 "旧版断齑仍在运行"; exit 1; }
ax_label="$(/usr/bin/osascript -e 'tell application "System Events" to tell process "HuazhouWebMenu" to get description of first menu bar item of menu bar 1' 2>/dev/null || true)"

screenshots="—"
if (( full_verify )); then
  screenshot_dir="${HUAZHOU_SCREENSHOT_DIR:-/private/tmp}"
  mkdir -p "$screenshot_dir"
  /usr/bin/osascript -e 'tell application "System Events" to tell process "HuazhouWebMenu" to click first menu bar item of menu bar 1' >/dev/null
  sleep 0.5
  first_shot="$screenshot_dir/huazhou-full-$(date +%Y%m%d-%H%M%S).png"
  /usr/sbin/screencapture -x "$first_shot"
  sleep 30
  /usr/bin/osascript -e 'tell application "划粥" to quit' >/dev/null 2>&1 || true
  sleep 0.5
  /usr/bin/open -g "$install_app"
  sleep 1
  /usr/bin/pgrep -x "$executable" >/dev/null
  screenshots="$first_shot"
fi

if [[ -d "$backup" ]]; then
  mkdir -p "$backup_root"
  backup_archive="$backup_root/划粥-$timestamp.tar.gz"
  /usr/bin/tar -czf "$backup_archive" -C "$install_parent" "${backup:t}"
  /usr/bin/tar -tzf "$backup_archive" >/dev/null
  rm -rf "$backup"
  backup="$backup_archive"
fi
rm -rf "$dist_app" "${legacy_dist_apps[@]}"

changed_summary="${(j:, :)changed_files:-无}"
version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$install_app/Contents/Info.plist")"
print "mode=$mode"
print "version=$version"
print "changed=$changed_summary"
print "time build=${build_seconds}s sign=${sign_seconds}s install=${install_seconds}s"
print "reader=$reader"
print "backup=$backup"
print "canonical=$install_app"
print "startup=$launch_agent"
print "processes=$running_count"
print "ax=${ax_label:-不可得}"
print "screenshots=$screenshots"
