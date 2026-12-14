# Huazhou

**English** | [简体中文](README.zh-CN.md)

Huazhou is a native macOS menu bar app for planning Codex usage across the current seven day quota cycle. Choose the days you expect to work, reserve a portion for unexpected tasks, and keep an eye on your weekly and daily balance.

## Features

- Plan usage across the current quota cycle; daily allocations are calculated from the selected days.
- Keep a configurable reserve for work outside your plan.
- View weekly, daily, and five hour quota data in the menu bar and popover.
- Monitor Codex, Gemini, and Claude with independent planning settings.
- Choose the app language in Settings: follow macOS, Simplified Chinese, or English.

## Requirements

- macOS 13 or later. The app has been tested on Apple silicon; Intel has not been verified.
- Xcode Command Line Tools to build from source.
- Codex local quota data for Codex monitoring. Gemini monitoring also requires the `agy` CLI to be installed and signed in.

## Build

```sh
zsh CodexLimitBar/scripts/build-web-app.sh
open 'CodexLimitBar/dist/划粥.app'
```

The build runs the native self test, checks the app bundle, signs it locally, and verifies the signature. It does not create a notarized distribution. macOS may ask you to confirm the first launch in Finder.

## Data and privacy

Huazhou reads quota data from local Codex files and, when available, the local account quota endpoint. Gemini usage is read by running `agy usage --json`. Claude quota data can be read from a local JSON file. Planning preferences are stored in macOS UserDefaults. Huazhou does not upload conversation content or package local session files and credentials in the app.

Huazhou is an independent project and is not affiliated with or endorsed by OpenAI, Google, or Anthropic. Product names and trademarks belong to their respective owners. Quota data formats and local CLI behavior may change without notice.

For security or privacy issues, see [SECURITY.md](SECURITY.md). Please do not include session files, credentials, or identifying account information in an issue.

## License

[MIT](LICENSE)
