# 产品总览：Orca 鸿蒙版

> 状态：草案，由 agent 根据 orca 仓库现有资料整理，**尚未经用户确认**。
> 产品名称：待确认（暂称“Orca 鸿蒙版”）。负责人：待确认。最近整理：2026-12-01。
> 当前迭代的详细需求写入 [docs/PRD.md](docs/PRD.md)。

## 1. 一句话定位

草案：为已在电脑上使用 Orca 的开发者，提供一个 HarmonyOS 原生的手机遥控端，离开电脑时也能查看 agent 进展、在 agent 等待输入时及时回复。

依据：`../../docs/site/content/docs/mobile.mdx` 对现有移动端的描述——“a remote control for the desktop you already have running”。

## 2. 背景与核心问题

| 问题 | 受影响用户与场景 | 当前做法或替代方案 | 已有证据 / 待验证假设 |
| --- | --- | --- | --- |
| HarmonyOS 原生设备无法安装现有 Android 版 | 使用纯血鸿蒙手机的 Orca 用户 | 无可用客户端，只能回到电脑前 | 用户本轮要求迁移；鸿蒙用户数量与需求强度无数据，属假设 |
| agent 在电脑上等待输入时无人响应 | 离开工位的开发者 | 回到电脑或远程桌面 | Android 版已提供该能力（mobile.mdx “What you can do from mobile”） |

## 3. 目标用户与场景

- 主要用户：已安装并使用 Orca 桌面（或 Remote Orca Server）的开发者，持有 HarmonyOS 手机。
- 不服务的用户：没有 Orca 桌面或服务器的用户；手机端不能独立运行 agent。
- 典型场景：通勤或离开工位时查看 agent 状态、回复“continue / yes”、看终端输出、接收完成通知、做小的提交。
- 用户关系：单人使用为主；一台手机可配对多台主机（Android 版现状）。不预设团队、组织或多租户。

## 4. 核心价值与长期目标

- 相对现状的改善：让鸿蒙手机用户获得与 Android 版对等的遥控能力（对等到什么程度，待 PRD 确认）。
- 产品原则（沿用 Android 版，待确认）：
  - 桌面是数据与 agent 的唯一来源，手机只是视图与输入端。
  - 手机不是完整编辑器。
  - 配对即授权：配对后的手机可读工作区文件、发送终端输入、控制 agent，安全边界与 Android 版一致。
- 价值判断方式：待确认；没有数据时不虚构基线。

## 5. 核心概念与术语

以下术语来自 orca 现有实现与文档，鸿蒙版沿用其含义。

| 概念 | 业务含义 | 与其他概念的关系 | 需避免的歧义 |
| --- | --- | --- | --- |
| 主机（Host） | 手机配对的 Orca 桌面或 Remote Orca Server | 一台手机可保存多个主机 | 不是 SSH 主机列表本身 |
| 配对（Pairing） | 通过配对码或二维码在手机与主机间建立设备授权 | 产生设备令牌，主机端可撤销 | 删除手机上的主机记录不等于主机端撤销 |
| 连接路径 | 直连（局域网 / Tailscale，默认端口 6768）或 Orca Relay | 同一主机可在路径间切换 | Relay 需要桌面登录 |
| 工作区（Worktree / Workspace） | 主机上一个独立的代码工作目录，可运行 agent | 属于某个项目与主机；不一定是 git worktree | 不同于手机本地文件夹 |
| 会话（Session）与标签页 | 工作区内的终端、聊天、浏览器、Markdown 等标签 | 终端标签承载 agent CLI | — |
| Agent 状态 | working / done / waiting on input 等 | 驱动列表状态与通知 | 手机显示状态可能滞后于桌面 |
| Chat UI | 以聊天形式查看并回复受支持 agent 的会话 | 与原始终端可互相切换 | 仍由桌面 agent 执行，不是云端 agent |
| Bots | Orca 的机器人能力（Slack / Linear / GitHub 等触发） | Android 版有对应页面 | 首期是否包含待确认 |

## 6. 产品边界与原则

- 长期做什么：在鸿蒙手机上提供对 Orca 主机的安全遥控。
- 长期不成为什么：独立 IDE、独立 agent 运行环境、绕过桌面授权的数据通道。
- 不可违背的限制：
  - 不削弱现有配对与端到端加密模型；与桌面的协议兼容规则见 `../../mobile/README.md`“Protocol Version Compatibility”。
  - 遵守 HarmonyOS 权限、隐私与上架规范（具体条款待技术设计与发布清单核对）。
- 当前迭代暂不做的内容：写在 PRD 的非目标中。

## 7. 未决问题

| 问题 | 当前证据或选项 | 影响 | 是否阻断下一步 | 需要谁确认 |
| --- | --- | --- | --- | --- |
| 鸿蒙版的目标是与 Android 版功能对等，还是先做核心子集 | 已定：先做核心子集，后续按切片补齐（decisions D-002） | 决定首期范围与里程碑数量 | 否 | 已定 |
| 用途：个人自用、团队内部分发，还是上架 AppGallery / 贡献回上游 | 影响包名、签名、合规、推送网关改造 | 决定发布路径与外部依赖 | 是 | 用户 |
| 是否可以修改 orca 桌面端与共享契约（如增加 HarmonyOS 推送平台） | 推送平台当前只有 `ios`、`android`（`src/shared/notifications/mobile-push-contract.ts`）；网关契约在仓库外 `cloud/packages/push-contract` | 推送是否可用 | 影响通知能力 | 用户 |
| 产品与工程命名：`ocraHarmony` 是否改为 `orcaHarmony`，bundleName 取什么 | 当前为模板值 `com.example.ocraharmony` | 上架后不可随意改包名 | 发布前阻断 | 用户 |
| 目标设备：仅手机，还是含平板 / 折叠屏 | 当前工程 `deviceTypes` 仅 `phone`；Android/iOS 版支持宽屏布局 | 影响布局与验收 | 影响设计 | 用户 |

## 8. 文档入口与完成条件

- 当前需求：[docs/PRD.md](docs/PRD.md)。
- 工作流：[WORKFLOW.md](WORKFLOW.md)。
- UI 契约：[DESIGN.md](DESIGN.md)。
- 技术方案：[docs/技术设计.md](docs/技术设计.md)。

完成条件：用户、问题、价值、核心概念与长期边界获确认；本草案中的“草案 / 待确认”逐项消除或明确接受。
