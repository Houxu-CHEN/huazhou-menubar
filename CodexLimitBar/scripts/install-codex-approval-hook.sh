#!/bin/zsh
set -euo pipefail

project_dir="${0:A:h:h}"
source_hook="$project_dir/scripts/codex-approval-hook.py"
support_dir="$HOME/Library/Application Support/划粥"
installed_hook="$support_dir/codex-approval-hook.py"
config_dir="$HOME/.codex"
config_file="$config_dir/hooks.json"

[[ -f "$source_hook" ]] || { print -u2 "缺少审批状态 Hook：$source_hook"; exit 1; }
mkdir -p "$support_dir" "$config_dir"
cp "$source_hook" "$installed_hook"
chmod 755 "$installed_hook"

/usr/bin/python3 - "$config_file" <<'PY'
import json
import os
from pathlib import Path
import sys
import tempfile
import time

config = Path(sys.argv[1])
if config.exists():
    with config.open(encoding="utf-8") as stream:
        data = json.load(stream)
else:
    data = {}
hooks = data.setdefault("hooks", {})
if not isinstance(hooks, dict):
    raise SystemExit("hooks.json 中的 hooks 字段不是对象，未修改配置")

def command(action):
    return f'/usr/bin/python3 "$HOME/Library/Application Support/划粥/codex-approval-hook.py" {action}'

entries = {
    "PermissionRequest": "request",
    "PostToolUse": "clear",
    "Stop": "clear",
    "Interrupt": "clear",
    "UserPromptSubmit": "clear",
    "SessionEnd": "clear",
}
marker = "codex-approval-hook.py"
for event, action in entries.items():
    groups = hooks.setdefault(event, [])
    if not isinstance(groups, list):
        raise SystemExit(f"hooks.{event} 不是数组，未修改配置")
    cleaned = []
    for group in groups:
        if not isinstance(group, dict):
            cleaned.append(group)
            continue
        handlers = group.get("hooks")
        if not isinstance(handlers, list):
            cleaned.append(group)
            continue
        group["hooks"] = [item for item in handlers
                          if not (isinstance(item, dict)
                                  and marker in str(item.get("command", "")))]
        if group["hooks"]:
            cleaned.append(group)
    cleaned.append({"hooks": [{"type": "command", "command": command(action), "timeout": 3}]})
    hooks[event] = cleaned

config.parent.mkdir(parents=True, exist_ok=True)
if config.exists():
    backup = config.with_name(f"hooks.json.backup-{time.strftime('%Y%m%d-%H%M%S')}")
    backup.write_bytes(config.read_bytes())
fd, temporary = tempfile.mkstemp(prefix=".hooks-", dir=config.parent)
try:
    with os.fdopen(fd, "w", encoding="utf-8") as stream:
        json.dump(data, stream, ensure_ascii=False, indent=2)
        stream.write("\n")
    os.replace(temporary, config)
finally:
    if os.path.exists(temporary):
        os.unlink(temporary)
PY

print "Codex 审批状态 Hook 已配置：$config_file"
print "在 Codex 中运行 /hooks，审查并信任 Huazhou 审批状态 Hook 后生效。"
