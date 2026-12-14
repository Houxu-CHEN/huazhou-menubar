# 项目协作规则

## 范围与项目

- 本文件适用于整个仓库；子目录中更具体的规则在其范围内补充本文件。
- 划粥是 macOS 原生菜单栏应用，主要代码位于 `CodexLimitBar/`。
- 正式构建使用 Objective-C、AppKit 和 Foundation；历史文件名含 `Web` 不代表使用 Web 运行时。
- 开始修改前阅读相关源码和脚本，保留已有用户改动；文档与源码冲突时核对实际实现。
- 从仓库根目录运行以下命令。不要把真实会话、凭据或个人额度数据放进仓库。

## 强制验证

每次交付均运行以下四条命令，记录实际结果；失败先修复并重新验证，不得跳过。

```sh
zsh CodexLimitBar/scripts/test-quota-reader.sh
zsh CodexLimitBar/scripts/test-core.sh
zsh CodexLimitBar/scripts/test-hook-gate.sh
zsh CodexLimitBar/scripts/build-web-app.sh
```

- 构建脚本必须保留 `-Wall -Wextra -Werror`、隔离的 `--self-test` 和严格 codesign 校验。
- 验证应覆盖本次改动的实际行为；仅当现有测试确实无法覆盖时补充必要测试。
- 脚本若只报告整体成功，应如实按命令或测试套件计数，不编造用例数。
- 环境或权限阻碍验证时，明确报告失败或未完成及原因，不得声称已通过。

## 测试隔离

- 所有 `--self-test`、UI 测试和截图脚本，都必须设置指向临时隔离目录的 `CFFIXED_USER_HOME`。
- 例如使用 `mktemp -d /private/tmp/huazhou-selftest.XXXXXX` 创建目录，结束后清理。
- 严禁测试读写或污染生产 UserDefaults 域 `io.github.Houxu-CHEN.Huazhou`。
- 测试或截图须启动隔离环境中的进程；不要对正式运行中的应用执行 UI 测试或截图。
- 部署脚本的 `--full-verify` 会操作正式运行中的应用，不能代替上述隔离 UI 验证。
- 构建产物与临时测试数据不是正式安装；使用真实账户数据的检查须明确标识。

## 本机部署

- 唯一正式部署入口：`zsh CodexLimitBar/scripts/deploy-local.sh`。
- 正式目标是 `/Users/cataster/Applications/划粥.app`；禁止手拷 `.app` 或绕过脚本部署。
- 部署后核对脚本输出 `processes=1`，并确认运行的是正式安装路径。
- 核对安装包内 `Contents/Resources/HuazhouNativeInputs.sha256` 与当前原生输入一致。
- 脚本可用环境变量改安装位置以供测试；替代路径不是正式部署目标。
- 只有任务需要部署时才运行部署脚本；不要把构建或验证擅自扩大为部署。

## 原生输入同步

- 在 `CodexLimitBar/Sources/` 新增、重命名或删除源码、头文件时，同步检查并更新：
  - `CodexLimitBar/scripts/build-web-app.sh` 的 `required_files` 与 clang 输入；
  - `CodexLimitBar/scripts/deploy-local.sh` 的 `native_inputs` 数组。
- 头文件应列入必需文件和部署摘要；clang 输入按实际编译需要列入源文件。
- 同步后执行强制验证；需要部署时再核对安装包中的输入摘要。

## 零回归红线

- 未经用户明确要求，不得改动既有 `Huazhou*` UserDefaults key。
- 未经用户明确要求，不得改动 Bundle ID `io.github.Houxu-CHEN.Huazhou`。
- 未经用户明确要求，不得改动既有快捷键或无障碍标签。
- 发布包禁止包含 `Helpers`、`Resources/Web`、`*HuazhouHookGate*`、`*.jsonl`、`*session*`、`*pie*` 资源。
- 保留构建和部署脚本中的发布包检查，不以绕过检查的方式交付。
- 未经用户明确要求，不执行 `git push`。

## 交付证据

- 遵循 [prove-it](/Users/cataster/.agents/skills/prove-it/SKILL.md)：以实际验证结果交差。
- 交付时列出实际运行的测试命令及通过、失败计数；有未完成验证须说明原因。
- UI 改动须实际操作改动流程并提供截图路径；截图与 UI 测试遵守上述隔离纪律。
- 验证失败先修复并重跑；不能验证时如实说明，不得将未验证工作描述为通过。

## 规则拦截表

| 规则 | 由什么拦住 |
|---|---|
| 四项强制验证与交付计数 | 上述命令的实际结果和交付检查 |
| self-test、UI 与截图隔离 | 临时 `CFFIXED_USER_HOME` 和执行前人工核对 |
| 唯一正式部署、单进程与输入摘要 | `deploy-local.sh`、输出及摘要核对 |
| 原生输入同步 | 两个脚本的清单和 clang 输入人工核对 |
| 编译、签名及发布包禁用资源 | `build-web-app.sh` 与 `deploy-local.sh` 检查 |
| key、Bundle ID、快捷键及无障碍标签不擅改 | 改动审查；Bundle ID 另由部署脚本校验 |
| UI 证据及未经要求不 push | 交付证据检查和人工审查 |
