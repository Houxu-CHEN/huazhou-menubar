# Huazhou (划粥)

**English** | [简体中文](README.zh-CN.md)

Huazhou is a native macOS menu bar app (Objective-C / AppKit) for pacing weekly AI coding quotas (**Codex**, **Gemini**, and **Claude**) across a 7-day cycle so you never burn through your weekly allowance mid-week.

<p align="center">
  <img src="docs/images/huazhou-ui-en.png" alt="Huazhou quota panel (English)" width="320" />
</p>

## Highlights

- **Visual 7-Day Quota Planner**:
  - Set each day's target tier (**Off / Low / Med / High**, defaulting to **Med**) with `+` / `−` steppers and watch the **absolute-height daily bar chart** and **cumulative integral curve** update live.
  - One-click presets right above the chart: **Clear** (zero out draft), **Med** (reset all 7 days to medium), and **Copy ▾** (copy another model's confirmed schedule & reserve).
  - Reserve slider for unexpected tasks, draft preview with **Cancel / Apply**, and **Undo** after replanning.
- **Unified Menu Bar Status Windows**:
  - Pick any combination of **Day**, **5h**, and **Week** once in Settings (`Status Windows`) — applied uniformly across all visible models.
  - Fixed-width tabular slots keep rings, batteries, and the 5-hour clock rock-steady with zero horizontal jitter.
  - Supports **Battery** or **Ring** styles, **Color** or **Mono** modes, **Split** or **Rotate** multi-model layouts, and per-model accent colors (reflected in both the menu bar and the panel's quota bars).
- **Independent Models & 3P Claude Tracking**:
  - Show or hide **Codex**, **Gemini**, and **Claude** independently; hiding official Claude removes its tab from the panel without affecting **3P Claude** tracking inside Gemini.
- **Instant Bilingual Switching**:
  - Switch between **System**, **中文**, and **English** live in Settings without restarting.

## Requirements

- macOS 13 or later (tested on Apple Silicon; Intel has not been verified).
- Xcode Command Line Tools to build from source.
- Local Codex quota data for Codex monitoring; `agy` CLI (`agy usage --json`) installed and signed in for Gemini monitoring; optional local JSON snapshot for Claude.

## Build & Run

```sh
zsh CodexLimitBar/scripts/build-web-app.sh
open 'CodexLimitBar/dist/划粥.app'
```

The build compiles with `-Wall -Wextra -Werror`, runs isolated native self-tests, checks bundle hygiene, ad-hoc signs the app, and runs strict `codesign --verify`.

## Data & Privacy

- Reads local quota snapshots / local account quota endpoints and `agy usage --json`.
- Stores planning preferences locally in macOS `UserDefaults`.
- Never uploads conversation content and never packages session files, JSONL logs, or credentials inside the app bundle.
- Independent open-source project, not affiliated with or endorsed by OpenAI, Google, or Anthropic.
- For security or privacy reports, see [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE)
