# 划粥

[English](README.md) | **简体中文**

**人类手写区**

划粥是一款能手动规划Codex每日额度的工具，减少快到周末而额度耗尽的尴尬。

现在支持 Gemini 和 Claude 了，以及可以设置自己每天的用量，还做了一个比较有巧思的小界面。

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
- 与 OpenAI、Google 均不存在官方隶属或授权关系；状态栏中的模型来源指示图形均为自绘几何矢量，相关品牌名称与商标归原权利人所有
- 首次发布只提供源码，不提供 DMG 或预编译 App
- Bundle ID：`io.github.Houxu-CHEN.Huazhou`
- 使用 Objective-C、AppKit 与 Foundation
- 不使用 WebKit，不包含 Web 界面或网页运行时
- 不拦截请求，不发送系统通知，也不关闭 Codex 或 Gemini CLI

正式 App 包不包含：

- Codex session 或 JSONL 文件
- Web 资源
- 饼图资源
- 用户的额度规划数据

## 系统要求

- macOS 13 或更高版本
- 已在 Apple Silicon Mac 上实际测试
- 本机使用过 Codex（产生本地额度快照或账户额度），如需同时监控 Gemini 需本机已安装并登录 `agy` CLI（`agy usage --json`）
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

状态栏支持全局多选 **日 / 5h / 周** 任意 1–3 个窗口组合，并保留五小时双针表盘与计时值（默认倒计时）。每个窗口采用固定最小数字槽宽与右对齐排版，数值变化或模型轮换时圆环、电池与时钟不左右跳动。弹出面板顶部仅显示已开启的官方模型切换标签（关闭官方 Claude 后自动隐藏其标签，且完全不影响 Gemini 内的第三方 Claude 追踪），各模型规划、保留额度与草稿独立保存，周额度条、每日柱状图与档位色跟随当前模型配色实时切换。

面板「每日用量」区域提供：

- **绝对档位柱状图 + 累计积分曲线**：7 天柱高按 `无 / 低 / 中 / 高` 绝对刻度绘制（默认全「中」档），叠加实时累计配额折线与面积，一眼看清每日节奏与休息日平台。
- **三个一键快捷操作**：**清零**（草稿全置零方便从 0 点 `+` 挑选）、**中额度**（一键恢复 7 天中档）、**复用 ▾**（从其他模型一键复制已确认的工作日、保留额度与每日档位）。
- 修改草稿后可通过底部对齐的 **取消 / 确定** 应用或撤回；再次规划后提供 **撤销再次规划** 按钮。

通过状态栏右键菜单的「设置」子菜单，或面板底部齿轮按钮打开设置弹窗，可按四组独立选项自由组合：

- **显示模型**：
  - 独立勾选 **Codex** / **Gemini** / **Claude**，以及独立的 **追踪 Gemini 中的第三方 Claude**
  - 多模型排布可选 **同屏（双色/中缝）** 或 **定时轮转**（可自定义轮换间隔）
- **状态栏窗口（全局多选）**：
  - 统一勾选 **日**、**5h**、**周**（至少保留 1 项，默认 `日 + 5h`），所有可见模型按同一窗口组合在状态栏渲染，各窗口独立绘制各自圆环/电池
- **外观与配色**：
  - 图标形态支持 **电池** / **环形**
  - 配色支持 **彩色** / **纯白**（自适应深浅色菜单栏）
  - **Codex / Gemini / Claude (3P)** 各自提供 8 组预设色，亮色模式下自动加深对比度
- **语言 / Language**：
  - 支持 **跟随系统 / 中文 / English**，切换后无需重启即时刷新面板、图表、设置弹窗与菜单

状态栏第三项保留五小时双针表盘和计时值。选择 `5h` 后，展开面板会在“5h 重置时间”旁显示同一双针钟，底部提供“倒计时 / 正计时”开关。倒计时显示剩余时间，正计时显示本周期已流逝时间；双模型模式下数字四舍五入取整并按双边宽度对齐、计时统一 `XhXX` 格式，避免轮换时状态栏左右抖动。

检测到 Codex 即将请求人工审批时，状态栏会在额度与橙色 `!N` 提示之间每 1.5 秒切换。`N` 统计有待响应审批的 Codex 会话数。审批标记会在工具完成、回合停止/中断、新消息或会话结束时清除；额度变化不用于推断审批已响应，遗留超过七天的标记不显示。首次使用需运行 `zsh CodexLimitBar/scripts/install-codex-approval-hook.sh`，再在 Codex 中打开 `/hooks` 并审查、信任“划粥”审批状态 Hook。Hook 只写入经哈希处理的会话标识和创建时间，不读取或保存会话内容。

选择 `5h` 后，点击状态栏打开面板即可在重置时间旁查看五小时双针钟。没有重置字段时，表盘和重置时刻显示不可用状态。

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

- **Codex 额度**：优先通过本机 `~/.codex/auth.json` 查询账户额度接口，并在不可用时回退只读扫描 `~/.codex/sessions/**/*.jsonl` 中的 `event_msg → token_count → rate_limits`（优先选择 `limit_id=codex` 的账户级记录）。
- **Gemini 额度**：在独立后台队列中调用本机 `agy usage --json`（带超时保护），解析 `Gemini Models` 的周窗口与 5 小时窗口；命令不可用或失败时保留上次有效缓存或显示 `—`，不阻塞 Codex 刷新。
- **Claude 额度**读取本机 `~/Library/Application Support/io.github.Houxu-CHEN.Huazhou/claude-quota.json`。可以给划粥进程设置 `HUAZHOU_CLAUDE_QUOTA_FILE` 指定其他路径。默认文件缺失时尝试从 `agy` 取得 Claude 额度。Gemini 的第三方额度继续读取 `agy`。
- 划粥不会上传会话内容，也不会把会话文件或凭据复制进 App。用户的日期规划、保留额度、显示模式与色调偏好仅保存在本机 `UserDefaults` 中。

相关实现：

- [QuotaReader.m](CodexLimitBar/Sources/QuotaReader.m)
- [WebMenuApp.m](CodexLimitBar/Sources/WebMenuApp.m)

### Claude 额度接口和模拟器

```json
{
  "source": "mock",
  "weekly": {"used_percent": 28, "window_minutes": 10080, "resets_at": 1797600000},
  "five_hour": {"used_percent": 35, "window_minutes": 300, "resets_at": 1797160000},
  "updated_at": 1797142000
}
```

`weekly` 是必需窗口，`five_hour` 可以省略。也可分别使用 `secondary` 和 `primary`。窗口可以提供 `used_percent`、`remaining_percent`（均为 0–100）或 `remaining_fraction`（0–1）。`resets_at` 接受 Unix 秒或 ISO-8601 时间，`window_minutes` 缺省时分别为 10080 和 300。`updated_at` 缺省时使用读取时间。`source` 是可选的来源说明。

从仓库根目录启动模拟器。浏览器面板默认在 `http://127.0.0.1:18492`，调整控件后即写入文件。

```sh
python3 CodexLimitBar/tools/claude-quota-simulator.py
python3 CodexLimitBar/tools/claude-quota-simulator.py --once --weekly-used 32 --five-hour-used 48 --weekly-reset-hours 96 --five-hour-reset-minutes 180
```

用 `--file` 或 `HUAZHOU_CLAUDE_QUOTA_FILE` 指定模拟器写入路径。Web 模式支持 `--port` 和 `--no-open`。写入方可在原子替换后发送分布式通知 `io.github.Houxu-CHEN.Huazhou.ClaudeQuotaDidChange` 以触发即时刷新。通知可附带绝对文件路径作为对象，划粥会检查它和当前读取路径是否一致。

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
- 不提供系统通知、强制模式或请求拦截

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
