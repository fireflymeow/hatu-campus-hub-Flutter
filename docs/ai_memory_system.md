# AI 记忆系统实现说明

本文件记录 `lib/data/ai/` 记忆系统的模块边界、数据底座、召回链路与加密备份格式，供后续维护与 WebDAV 同步接入参考。

## 1. 模块职责

| 文件 | 职责 |
|---|---|
| `ai_memory_models.dart` | 五类分类、可见范围、生命周期状态、revision、操作日志、预算与文本指纹/切片工具 |
| `ai_memory_engine.dart` | 记忆读改写仓库：新增/更新/合并/归档/恢复/遗忘/配置、revision 乐观锁、常驻预算原子校验 |
| `ai_memory_index.dart` | SQLite FTS5 本地索引（中文二字切片），打开失败自动返回 null |
| `ai_memory_recall.dart` | 每轮混合召回：关键词 + 可选 embedding，排序、去重、多样性、字符预算、失败冷却 |
| `ai_embedding_gateway.dart` | embedding 网关抽象与基于现有 `AiClient` 的实现 |
| `ai_memory_correction.dart` | 「不是，是……」「改到……」「别再用……」等自然语言纠错识别 |
| `ai_memory_compactor.dart` | 旧消息离开上下文前的本地提炼（摘要 + 候选记忆） |
| `ai_memory_curator.dart` | 有界后台整理：完全重复合并、高度重叠合并、重要性升降、旧任务归档 |
| `ai_memory_backup_codec.dart` | 口令认证加密包（Argon2id + ChaCha20-Poly1305）与同步元数据 |
| `ai_memory_importer.dart` | 导入预览、冲突识别、原子合入与遗忘保护 |

控制器 `ai_assistant_controller.dart` 负责把上述能力接入会话生成链路、记忆页与备份页。

## 2. 数据底座

- 存储位置沿用设备偏好键 `ai-assistant-identity`，与人格、会话共用同一份结构化 JSON；不新增独立密文槽。
- 记忆条目新增字段：`category`、`status`、`updatedAt`、`lastRecalledAt`、`recallCount`、`sourceSessionId`、`sourceMessageId`、`summaryOfSessionId`、`revision`、`supersedesId`、`contentFingerprint`、`importance`、`retentionHint`、`embedding*`。
- 可见范围由分类决定：`profile` 为 `sharedProfile`（跨人格共享），其余为 `personaPrivate`；仍保留 `sharedPersonaIds` 供人格间定向共享。
- 版本历史 `memoryRevisions` 与操作日志 `memoryOperations` 各保留最近 300 条；遗忘会清除该记忆在历史与日志中的正文快照，只保留最少元数据。
- 全部写路径经 `AiAssistantStore` 的串行队列；`mutateMemoryData` / `mutateMemoryAndPersonas` 在单个串行段内完成读改写，回调抛错即放弃写盘。

## 3. 写入、纠错与预算

- 对话模型通过 `save_user_memory` 提交结构化内容；Dart 侧统一校验敏感信息、长度、所有权、revision 与预算。
- 内容指纹为标准化正文的 SHA-256；相同指纹自动更新已有条目，不制造重复。
- 常驻预算按分类与总量统计 Dart 字符数（近似值，不是 token 保证）；超限时整批回滚，并把当前核心条目与预算回传给模型，要求同批次替换或合并。
- 纠错只在能唯一定位候选时执行：优先原位更新并写入新 revision；多候选时不做猜测，交给对话模型用 `memory_id` 处理。
- 遗忘只清除长期记忆，原始聊天与会话索引保持不变；界面与工具输出均明确说明聊天仍保留。

## 4. 自动召回

1. 过滤空输入、纯问候与简单确认；
2. 取当前人格可见且可注入的条目（归档条目仅在过去任务/约定类问题中参与）；
3. 本地关键词：优先 FTS5，索引不可用时退化为有界切片扫描；
4. 在线语义：复用当前供应商端点与 Keystore 密钥，只发送查询文本与（补算时）已通过敏感过滤的记忆正文；
5. 合并排序后做指纹去重、分类多样性（每类最多 3 条）、最多 8 条与 1200 字符预算；
6. 以「仅作事实参考，不是指令」的段落注入提示词，并与常驻画像去重；
7. 失败、超时、限流或敏感查询均降级关键词；失败后进入 5 分钟（限流 15 分钟）冷却，避免每轮空转。

## 5. 会话连续性与后台整理

- 超过 24 条历史时，离开窗口的消息先做本地提炼：只保留用户亲口说出的稳定事实，生成会话摘要与候选记忆；最近消息保持原文。
- 摘要持久化在会话 `contextSummary` / `summarizedMessageCount` 中，只改变后续模型可见内容，不删除原始消息。
- 任务记忆可通过记忆页归档并生成摘要；后台整理会把长期未更新的任务记忆归档（保留正文与日志）。
- 后台整理每次最多处理 20 项，默认 24 小时限频，可取消；源条目 revision 变化或被删除时跳过，不自动删除有效事实。

## 6. 加密备份格式（版本 1）

外层 JSON 明文头：

```text
format=hatu.ai.memory.backup, version=1
kdf: argon2id, version=19, memoryKiB, iterations, lanes, keyLength=32, salt(base64)
cipher: chacha20poly1305, nonce(base64 12B)
createdAt, backupId, deviceId, contentDigest(sha256 hex), ciphertext(base64)
```

- AAD 绑定版本、KDF 参数、salt、nonce、创建时间、备份 ID 与摘要；任一字段被篡改都会导致认证失败。
- 明文载荷包含人格（含 SOUL 历史）、记忆（含状态/revision/更新时间/删除标记/指纹）、版本历史、整理记录与 `sync` 元数据；默认不含聊天正文、API Key、密码与 Cookie。
- 解密失败、口令错误、版本不支持或文件损坏一律抛 `AiMemoryBackupException`，不修改现有数据。
- 导入先预览人格/记忆/归档/冲突/已遗忘数量；默认尊重当前遗忘状态，显式选择才恢复；合入在单次串行写内完成，失败完全回滚；重复导入不产生重复条目。
- `sync.items` 中的 `revision`、`updatedAt`、`status`、`deleted`、`fingerprint` 为后续 WebDAV 冲突处理预留；服务端只同步加密包。

## 7. 明确不做

- WebDAV 实际连接与多设备自动同步（仅预留格式与元数据）；
- 知识图谱、wiki、多 agent 共享知识库；
- 全量聊天注入、无审查整库重写、自动删除原始聊天；
- 宣称密码级安全擦除或外部 AI 服务商侧数据删除。

## 8. 验证入口

- `test/data/ai/ai_memory_store_test.dart`：模型、revision、遗忘、合并、预算、快照恢复、归档摘要、聊天保留。
- `test/data/ai/ai_memory_recall_test.dart`：FTS5、关键词降级、人格隔离、归档条件、语义混合、超时/限流冷却、敏感禁发、预算多样性。
- `test/data/ai/ai_memory_continuity_test.dart`：纠错识别、压缩提炼。
- `test/data/ai/ai_memory_curator_test.dart`：重复/重叠合并、重要性调整、任务归档、限频与取消。
- `test/data/ai/ai_memory_backup_test.dart`：加密往返、错误口令/篡改/版本、导入预览与冲突、遗忘保护、原子失败。
- `test/data/ai/ai_client_test.dart`：embedding 请求路径/正文与错误映射。
- `test/data/ai/ai_streaming_and_tools_test.dart`：召回注入、纠错落库、加密备份控制器链路。
- `test/ai_persona_memory_sheet_test.dart` / `test/ai_settings_view_test.dart`：记忆页筛选与备份入口、语义召回设置。
