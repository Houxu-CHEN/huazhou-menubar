# 划粥

“划粥”是本机原生 macOS 菜单栏额度 App。它从 QuotaReader 只读获取官方周期快照，在状态栏显示周/当前工作段双电池，并用紧凑面板展示计划、保留与危险区。

## 计划模型

- “每周期工作段数”可选 1–7，默认 7，长期保存在 `HuazhouSegmentCountV1`。
- 官方周期按 `windowSeconds / N` 等分；当前段使用精确秒边界计算。
- 正常额度固定 70%、保留 30%；整数余数从靠前工作段依次补 1%。例如 N=5 为 `[14,14,14,14,14] + 保留30`。
- 同一官方周期的每个 N 使用独立 profile；重规划只改 active plan，撤销恢复 immutable initial plan。
- 进入最终段时只派生显示：保留并入最终段，不改底层 initial/active。

## 构建

全量构建但不安装：

```bash
zsh scripts/build-web-app.sh
```

编译使用系统 clang、AppKit、WebKit 与 Foundation，无第三方依赖；构建会运行原生 self-test、检查 plist、ad-hoc 签名并做严格签名验证。

## 本机增量上线

日常使用快速模式：

```bash
zsh scripts/deploy-local.sh
```

它按输入 hash 自动选择：

- `no-op`：输入未变，不备份、不重启。
- `web-only`：只有 `frontend-demo/` 变化，复用现有可执行文件，只同步 Web 资源并重新签名。
- `native`：原生源码、Reader、plist 或构建脚本变化，调用全量构建再安装。

每次有变化都会先在 staging 完成 self-test、plist、签名、资源与敏感文件检查，再创建可恢复备份并覆盖 `/Users/cataster/Applications/划粥.app`。失败发生在 staging 时不会触碰现有安装；历史备份不会自动删除。

发布前或需要真实交互证据时使用完整验收：

```bash
HUAZHOU_SCREENSHOT_DIR=/absolute/output/path zsh scripts/deploy-local.sh --full-verify
```

完整模式在快速检查外增加真实点击、截图、30 秒刷新等待与退出重启。Release 普通路径不显示或执行前端的模拟额度重置，且安装包拒绝任何 session/JSONL 文件。

Reader 独立回归：

```bash
zsh scripts/test-quota-reader.sh
zsh scripts/test-quota-reader.sh --live
```
