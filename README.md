# 划粥

**人类手写区**

划粥是一款能手动规划Codex每日额度的工具，减少快到周末而额度耗尽的尴尬。

目前只支持 Mac 使用。

## Mac 界面

状态栏显示较长，建议搭配状态栏管理软件使用。

> 以下截图来自当前源码构建，后续版本的界面可能变化。

![划粥菜单栏与额度面板](docs/images/huazhou-ui.png)

## 划粥能做什么

- 从当前七天额度周期中选择计划使用 Codex 的日期，划粥会自动分配每天的额度
- 预留一部分额度，应对计划之外的任务
- 在 Mac 顶部状态栏显示本周剩余的 Codex 额度和今日余额

## 免责声明

- 本项目只是 Mac 上的一个小玩具，不保证及时处理 issue 或 PR，也不承诺长期支持

<details>
<summary><strong>AI 编写区</strong></summary>

> 本节由 AI 根据仓库源码整理。若本节与当前源码冲突，以源码为准。

## 项目状态

- 非官方、本地运行的 macOS 菜单栏应用
- 与 OpenAI 不存在官方隶属或授权关系
- 首次发布只提供源码，不提供 DMG 或预编译 App
- Bundle ID：`io.github.Houxu-CHEN.Huazhou`
- 使用 Objective-C、AppKit 与 Foundation
- 不使用 WebKit，不包含 Web 界面或网页运行时
- 无 Hook、helper、请求拦截、提醒或关闭 Codex 的功能

正式 App 包不包含：

- Codex session 或 JSONL 文件
- Web 资源
- 饼图资源
- Hook 或 helper
- 用户的额度规划数据

## 系统要求

- macOS 13 或更高版本
- 已在 Apple Silicon Mac 上实际测试
- 本机使用过 Codex，并已产生额度快照
- 从源码构建时需要 Xcode Command Line Tools

尚未验证 Intel Mac。

## 额度规划

划粥根据 Codex 本地额度快照中的 `resets_at` 和 `window_minutes` 确定当前额度周期。

界面显示当前周期内的七个日期。用户选择计划使用 Codex 的日期后，计划日数量由已选日期数自动产生，不需要另外设置工作段数。

修改日期或保留额度时，界面会先显示草稿。用户可以确定或取消，未确定的草稿不会覆盖当前规划。

保留额度使用滑块设置。设已选日期数量为 `N`，可设置范围为：

```text
0%–(100-N)%
```

扣除保留额度后，其余额度按整数百分比分配给已选日期。无法整除的部分优先分配给较早的日期。

官方周期进入第七日时，尚未使用的保留额度会释放到最后一个日期槽。该变化只影响当前周期的有效规划，不修改最初保存的设置。

## 状态栏与面板

状态栏固定显示两组数值：

- `周`：本周额度快照的剩余比例
- `日`：按照个人规划计算的今日余额

状态栏与面板使用同一个今日余额值。

今日余额不是 OpenAI 提供的独立每日额度，而是根据累计规划计算的结果：

```text
（截至今天累计计划额度 − 当前周已用额度）
÷ 今日计划额度 × 100%
```

因此，今日余额可能：

- 大于 100%：此前日期存在结余
- 位于 0%–100%：仍在当前计划内
- 小于 0%：已超出当前累计计划
- 显示 `—`：当天没有被选为计划使用日

面板使用一根方向条表示额度状态：

- 绿色：处于日常计划内
- 黄色：正在使用保留额度
- 红色：已经穿透保留额度
- 灰色：尚未开放或未分配额度的日期

旧版本生成过“再次规划”历史时，面板只提供一次撤销入口；当前版本不再提供新的“再次规划”操作。

## 数据来源与隐私

划粥不调用 OpenAI API 查询额度。它只读扫描：

```text
~/.codex/sessions/**/*.jsonl
```

应用从 `event_msg → token_count → rate_limits` 记录中提取：

- `used_percent`
- `window_minutes`
- `resets_at`
- `limit_id`

读取器优先选择 `limit_id=codex` 的账户级额度记录，并忽略模型专属额度。

为了定位额度快照，应用需要扫描本地 JSONL 文件，但不会上传会话内容，也不会把会话文件复制进 App。

用户选择的日期、保留额度和周期规划保存在本机 `UserDefaults` 中。

相关实现：

- [QuotaReader.m](CodexLimitBar/Sources/QuotaReader.m)
- [WebMenuApp.m](CodexLimitBar/Sources/WebMenuApp.m)

## 构建

安装 Xcode Command Line Tools：

```bash
xcode-select --install
```

从仓库根目录执行：

```bash
zsh CodexLimitBar/scripts/build-web-app.sh
```

构建产物：

```text
CodexLimitBar/dist/划粥.app
```

启动：

```bash
open CodexLimitBar/dist/划粥.app
```

`build-web-app.sh` 和 `WebMenuApp.m` 是历史遗留文件名。当前构建只使用原生 AppKit 与 Foundation，不链接 WebKit，也不打包 Web 资源。

构建过程会执行：

- 原生 self-test
- `Info.plist` 检查
- 敏感资源检查
- ad-hoc 签名
- 严格签名验证

## 额度读取检查

运行隔离测试：

```bash
zsh CodexLimitBar/scripts/test-quota-reader.sh
```

读取本机真实额度快照：

```bash
zsh CodexLimitBar/scripts/test-quota-reader.sh --live
```

请勿在 issue 或 PR 中粘贴完整会话文件或包含账号信息的输出。

## 签名与分发

当前源码构建使用 ad-hoc 签名，没有 Apple Developer ID，也没有经过 Apple 公证。

macOS 可能阻止首次启动。遇到提示时，可以在 Finder 中右键点击 App，再选择“打开”。

当前项目不应被描述为已经签名、公证或适合普通分发的正式安装包。

## 已知限制

- 只支持 macOS
- 只在 Apple Silicon Mac 上完成实测
- 依赖 Codex 当前的本地 JSONL 数据结构
- OpenAI 修改字段或存储方式后，额度读取可能失效
- 本地快照可能晚于其他额度页面显示的状态
- 不提供独立的官方每日额度
- 不包含提醒、强制模式、Hook 或请求拦截

## 安全问题

安全与隐私问题请按照 [SECURITY.md](SECURITY.md) 提交。

不要公开提交：

- 完整的 `~/.codex/sessions` 文件
- Cookie、Access Token 或 API Key
- 私人会话内容
- 能识别个人账号的信息

## License

本项目采用 [MIT License](LICENSE)。

```text
Copyright (c) 2026 Houxu-CHEN
```

</details>
