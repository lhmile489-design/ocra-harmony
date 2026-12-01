# harmonyos-dev-guide

本目录是面向鸿蒙开发侧 AI Agent 的**精简 skill 子集**，包含 5 个核心 skill 的兼容引用副本，配套 `CLAUDE.md` 场景路由表供鸿蒙专项 DevEco 环境直接加载。

## 定位说明

- **不计入全库正式 skill 统计**：这 5 个副本以顶层 `harmonyos/` 版本为权威来源，本目录仅作为引用层。
- **内容同步**：副本内容已于 2026-08-09 与顶层版本同步一致，后续修改应在顶层版本进行，再同步到本目录。
- **适用场景**：在鸿蒙专项开发工作区（如 DevEco Studio 项目根目录）将本目录复制过去，配合 `CLAUDE.md` 即可获得开箱即用的 ArkTS 开发 AI 辅助。

## 包含 Skill

| Skill | 功能 | 顶层来源 |
|-------|------|---------|
| `arkts-error-fixes` | ArkTS 编译错误修复 | `harmonyos/arkts-error-fixes/` |
| `arkts-grammar-standards` | ArkTS 语法规范 | `harmonyos/arkts-grammar-standards/` |
| `arkts-runtime-fix` | 运行时崩溃诊断 | `harmonyos/arkts-runtime-fix/` |
| `arkui-knowledge` | ArkUI 组件开发知识 | `harmonyos/arkui-knowledge/` |
| `deveco-create-project` | ArkTS 工程创建 | `harmonyos/deveco-create-project/` |

## 场景路由

见 `CLAUDE.md`，包含 build→start 工作流约束、ArkTS 语法铁律和 UI 校验门控规则。
