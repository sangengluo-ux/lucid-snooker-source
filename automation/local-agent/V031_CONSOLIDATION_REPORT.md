# V0.3.1 — 本地自动测试代理集中修复与端到端验收报告

日期：2026-12-30（UTC）
范围：`%LOCALAPPDATA%\LucidSnookerTestAgent\v0.3` 本地代理（队列驱动 → A/B 实机截图 → 像素统计 → 证据打包 → 上传 GitHub → 状态恢复 → 通知）
方式：先整体诊断，再一次集中修复，用 Stage 29 做一次完整端到端验收；不再逐 bug 打补丁。

## 1. 诊断结论（接手时的实际状态）

- 无 Godot 进程、无代理后台进程；`agent.pid` 不存在，`stop.request` 存在，`agent.log` 末行为 `AGENT_STOP requested_by_user`，上一次运行已干净退出。
- `state.json` = `CAPTURE_FAILED_PRESERVED`，task=`stage29-clearcoat-roughness-range-ab-20261230`，attempt=1，run 目录仅 2 个文件、0 张截图、无 report、无上传回执。
- 日志时间线：`TASK_ACCEPTED` → `STAGING_A_B_SOURCE` → 1 秒后 `AGENT_ERROR type=WebException ... (403) 已禁止` → `CAPTURE_FAILED_PRESERVED`；随后每 60 秒 `TASK_NOT_REPEATED`，直到用户停止。
- 远端队列 `automation/queue/current.json` 仍为 `status=queued`；Stage 29 身份核验（A/B 存在性、父子关系、单行 diff、blob 哈希、祖先关系、指令文件）全部通过，失败点在“下载/校验”环节，不是任务本身。
- 复现：匿名 `api.github.com` 读分支返回 403（限额耗尽），而当时代理的 staging 校验走匿名 REST，主脚本又把已经拿到的 token 丢掉。

## 2. 认定为根因的故障

| 编号 | 故障 | 直接后果 |
|---|---|---|
| F1 | staging 校验用匿名 REST，主脚本丢弃 token，403 不在瞬时重试集合 | 每次 staging 必挂，Stage 29 无法开始 |
| F2 | 状态机死锁：`CAPTURE_FAILED_PRESERVED` 不在可重试集合，且每 60 秒写一条 `TASK_NOT_REPEATED` | 任务永不重试，日志无限增长 |
| F3 | 控制面板 1.5 秒定时器在刷新时弹模态 MessageBox，去重键在弹窗关闭后才落盘 | 模态循环内重入 → 无限弹窗（用户实际遇到） |
| F4 | 回填对历史 run 反复报 `TASK_ID_MISMATCH/NOT_APPLIED` | 每轮轮询刷错误日志，永不收敛 |
| F5 | 安装清单与磁盘实际文件不一致（`Install-LucidTestAgentV03.ps1`） | 自检无法判断版本真实状态 |
| F6 | 多版本并存：桌面 3 个快捷方式、`HKCU\Run` 还挂着根目录旧监控脚本 | 用户不知道点哪个，且两套代理同时写 state/log |
| F7 | 证据包/上传体积上限与 bundle 目录复用问题 | Stage 28 曾卡两小时（已由 EmptyLogBundleFix 缓解） |
| F8 | 历史 `Replace` 4 参数调用导致 `AGENT_FATAL`（路径不合法） | 旧版本直接崩溃；当前版本未复现 |

## 3. 集中修复内容

### `Lucid-TestAgentV03.ps1`（主循环）
- 保留并透传 `$script:GitHubToken` 给 staging。
- 错误分类：网络/配额类（WebException、HttpRequestException、IOException、SocketException、TimeoutException，或 HTTP 403/408/429/5xx，或消息含超时/rate limit）→ 新状态 `CAPTURE_FAILED_RETRYABLE`（写入 `last_error` / `last_error_utc`）；身份或一致性问题仍为 `CAPTURE_FAILED_PRESERVED`。
- 队列分支把 `CAPTURE_FAILED_RETRYABLE` 加入可重试集合，重试一律使用新 attempt 目录（旧 attempt 保留）。
- `TASK_NOT_REPEATED` 改为一次性 `TASK_WAITING_FOR_MANUAL_REVIEW`（按 `task_id|status` 节流）。
- `TASK_ALREADY_COMPLETED` 同样按 `task_id|COMPLETED` 节流，不再每 60 秒刷一条（本轮验收中新发现并修复）。
- 回填增加 `report\reconcile-status.json` 标记：已上传回执的 run 只报一次，之后跳过。
- `Complete-PendingUpload` 增加幂等：发现有效 `report\upload-receipt.json` 直接置 COMPLETED，不重复上传。
- 新增 `events.jsonl` 状态事件流（状态迁移的单一事件源）。

### `Stage-LucidVisualAB.ps1`（A/B 执行器）
- 新增可选 `-Token`；新增 `Invoke-GitHubRest` 包装：403/429/5xx 有界退避重试，403 时探测 `rate_limit` 并打印剩余额度。
- REST 请求全部带 `Authorization: Bearer`；启动时打印 `GITHUB_RATE_LIMIT core=/ authMode=`。
- `Invoke-PinnedRawDownload` 的瞬时错误集合加入 403。

### `Lucid-TestAgentV03-Control.ps1`（控制面板）
- 模态 `Show-TaskNotice` 改为 `Show-NoticeOnce`：托盘气泡 + 持久化水位 `notify-watermark.json`，彻底移除定时器内的 MessageBox（无限弹窗根因消除）。
- 标题改 `V0.3.1`，窗体 760×700，新增“环境自检 Doctor”按钮与结果显示行。
- 关闭时释放托盘图标；文案改为“登录自启动已移除，只有这一个入口”。

### 新增 `Lucid-TestAgentV03-Doctor.ps1`（只读自检）
清单 blob 一致性、进程/pid、Godot 运行、state、队列对比（含死锁判定）、gh 认证与配额、runs 清单、最近错误、`HKCU\Run` 自启动、桌面快捷方式数、v0.2 遗留、`D:\Godot\test` 下 LUCID* 目录数；输出 `DOCTOR_SUMMARY PASS/FAIL failures/warnings`，exit 0/1。

### 单一入口归并
- 两个 v0.2 桌面快捷方式与根目录旧监控脚本移入 `%LOCALAPPDATA%\LucidSnookerTestAgent\_legacy\`（移动+备份，未删除）。
- `HKCU\Run` 的 `LucidSnookerTestAgent` 先 `reg export` 备份到 `_legacy\legacy-run-key-20261230-185734.reg`，再删除；现 `Run` 仅剩 NeXuS、SignalRgb。
- 结果：桌面 Lucid 入口 1 个，指向 V0.3.1 控制面板。

### 状态修复
`state.json` 由 `CAPTURE_FAILED_PRESERVED` 改为 `CAPTURE_FAILED_RETRYABLE`，并写入 `repaired_utc` / `repaired_reason`（Stage 29 attempt-1 死于匿名 REST 403，属网络/配额类，应在新的 attempt 目录重试）。

## 4. 端到端验收证据

### 自检
```
OK      MANIFEST   version=0.3.1 all blobs match
OK      AGENT      not running (no agent.pid)
OK      GAME       no Godot process
OK      STATE      status=CAPTURE_FAILED_RETRYABLE task=stage29... attempt=1
OK      QUEUE      status=queued task=stage29... stage=29
OK      GITHUB_AUTH / GITHUB_QUOTA core remaining=5000/5000
OK      AUTOSTART  no login autostart entry
OK      DESKTOP    lucid shortcuts=1
WARN    LOG_ERRORS / LEGACY_V02
DOCTOR_SUMMARY PASS failures=0 warnings=2
```

### Stage 29 全流程（一次通过）
```
10:58:00Z GITHUB_AUTH_READ_CHECK_OK token_available=True
10:58:00Z BACKFILL_RECONCILE_MARKED (preview-204426-00, stage28-attempt-02)   <- 回填噪声收敛
10:58:01Z TASK_RETRY_START attempt=2 after=CAPTURE_FAILED_RETRYABLE
10:58:01Z STAGING_A_B_SOURCE
10:58:30Z STARTING_LOCAL_AB_CAPTURE
10:58:50Z CAPTURE_COMPLETE_BUILDING_EVIDENCE_BUNDLE
10:58:51Z UPLOADING_EVIDENCE_TO_GITHUB
10:59:02Z TASK_COMPLETED_AND_UPLOADED commit=51fddf4899c3b0659ff0f5a8262ad282691fbe61
```
staging 日志：`GITHUB_RATE_LIMIT core=5000/5000 authMode=token`，A/B 各 56 个文件、46638678 字节，`changed_files=1`。
产物：run 目录含 A/B captures、`ab-stage-manifest.json`、`report\REPORT.md`、`report\report.json`(READY_FOR_VISUAL_REVIEW, paired_count=1)、`report\pixel-audit.json`（22 个球 ROI）、`evidence-bundle.zip`(5.1MB)、`upload-receipt.json`。
远端：`automation/local-agent/reports/stage29-clearcoat-roughness-range-ab-20261230-attempt-02/`（REPORT.md、report.json、pixel-audit.json、evidence-bundle.zip、A/B contact sheets），raw 回读 200 OK。
完成后轮询：仅一条 `TASK_ALREADY_COMPLETED`，之后静默；状态文件不再被反复改写。

### 控制面板真实交互
面板打开即显示“自动测试代理正在运行 / 当前任务 stage29 第 2 次尝试 / 全部完成：测试报告和证据已成功上传 GitHub”，`notify-watermark.json` 记录 `stage29...|COMPLETED` 一条水位；持续观察 25 秒无任何模态弹窗，窗口数恒为 1。

## 5. 已知限制 / 未做项

- 面板关闭后不发送系统通知；只有面板在前台时才有托盘气泡，代理在后台完成时用户需主动打开面板才看到结果。
- Stage 29 报告目录名带 `-attempt-02` 后缀（与文档写的无后缀路径不同），这是“重试必须新目录”的既有约定，本次沿用未改。
- `report.json` 未内嵌 p99 帧时间与 >10ms 帧数（Stage 29 文档只要求 mean/p05 FPS 与 p95 帧时间）。
- `Upload-LucidVisualEvidence.ps1` 仍无“远端回执预检查”，幂等只靠代理侧本地回执，极端情况下可能产生第二个证据提交。
- `REPORT.md` 内 em dash 存在双重编码的乱码字符（纯显示问题，不影响哈希校验与内容）。

## 6. 回滚方式

- 三份被改脚本的原版：`*.pre-v031-20261230-185734.bak`（`TASK_ALREADY_COMPLETED` 节流前的版本另存 `Lucid-TestAgentV03.ps1.pre-already-completed-throttle-20261230-190500.bak`）。
- 自启动恢复：`_legacy\legacy-run-key-20261230-185734.reg` 导回注册表。
- 旧的 v0.2 快捷方式在 `_legacy\desktop\`。
- 代理停止：写入 `v0.3\stop.request`（内容 `stop-agent-v03`），代理每 5 秒检查一次。

## 7. V0.3.2 增量（同日补完剩余缺口）

版本号：安装清单 `version=0.3.2`，文件 16 项，全部 blob 与磁盘一致（`DOCTOR MANIFEST OK`）。

### 完成通知（面板关闭也能收到）
- 新增独立脚本 `Show-LucidTaskNotice.ps1`：屏幕上方居中的深色卡片，显示“测试已完成，证据已上传 GitHub / 任务名 / commit 前 8 位”，10 秒自动关闭，可手动关闭。
- 由代理在任务完成（新采集上传、回执幂等推进、回填状态恢复三种路径）时拉起；与面板共用 `notify-watermark.json` 水位，同一事件只弹一次。
- 关键实现细节：必须用 `ProcessStartInfo` + `CreateNoWindow` 拉起（`powershell.exe -WindowStyle Hidden` 会让 WinForms 窗口不可见），且卡片不能放在屏幕右下角（在隐藏主机会被遮挡），改为顶部居中。
- 实测：`COMPLETION_TOAST_SHOWN` 写入日志，截图确认卡片真实显示，水位记录 `stage29...|COMPLETED`。

### 上传前远端回执预检查
- `Upload-LucidVisualEvidence.ps1` 上传前先算本地 `report.json` 的 Git blob SHA，与远端同路径 blob 比对；一致则直接复用已有提交，输出 `GITHUB_EVIDENCE_PREEXISTING` + `GITHUB_EVIDENCE_COMMIT=<sha>` 并成功退出，不再产生重复证据提交。
- 同时新增 `-Token` 参数：代理把已验证的令牌直接传入，不再每次依赖 Git Credential Manager（在无控制台主机里会失败）。
- 实测：对 Stage 29 已上传的 run 运行，返回 `commit=51fddf4899c3b0...`，远端分支头未变（无重复提交）。

### 回填噪声收敛
- 已上传回执、且本地状态已是同一提交的 run，现在也会写 `report\reconcile-status.json`（`state_recovery=ALREADY_COMPLETED`），不再每轮回填重复报 `BACKFILL_STATE_RECOVERY_ALREADY_COMPLETED`。

### 编码修复
- `New-LucidVisualReport.ps1`、`New-LucidEvidenceBundle.ps1`、`Lucid-TestAgentV03-Doctor.ps1` 原为无 BOM 的 UTF-8，PowerShell 5.1 按 ANSI 解析导致 `REPORT.md` 里 em dash 变成 `鈥?`。现在统一保存为 UTF-8 BOM，后续报告不再乱码（不影响已有报告哈希与内容）。

### 自检结果（V0.3.2）
```
OK   MANIFEST   version=0.3.2 all blobs match
OK   AGENT      running pid=14508
OK   GAME       no Godot process
OK   STATE      COMPLETED stage29 attempt=2 commit=51fddf48
OK   QUEUE      queued stage29（与本地完成态并存，属已知状态）
OK   GITHUB_AUTH / GITHUB_QUOTA 4965/5000
WARN LOG_ERRORS（仅历史 403 记录）/ LEGACY_V02（保留回滚）
DOCTOR_SUMMARY PASS failures=0 warnings=2
```

### 仍存在
- 队列里的 `status=queued` 需要你或 ChatGPT 在队列仓更新（代理每会话只报一次 `TASK_ALREADY_COMPLETED`，不会重复执行）。

## 8. 补完性能字段（V0.3.3）

之前 `report.json` 只有 mean / p05 FPS 与 p95 帧时间，缺 p99 和“超过 10ms 的帧数”。现在由代理从每帧毫秒样本（120 帧）自行派生，游戏侧采集代码完全未改：

- `p99_frame_ms`、`max_frame_ms`
- `frames_over_10ms`、`frames_over_16_67ms`
- 附带 `p95_recomputed_frame_ms`，用于交叉校验游戏侧上报的 p95 是否一致

在 Stage 29 的真实采样上复算（A=0.17 / B=0.30）：

| 指标 | A | B |
|---|---|---|
| P95 帧时间 | 4.08 ms | 3.76 ms |
| P99 帧时间 | 4.31 ms | 3.82 ms |
| 最大帧时间 | 4.42 ms | 3.84 ms |
| >10ms 帧数 | 0 / 120 | 0 / 120 |
| >16.67ms 帧数 | 0 / 120 | 0 / 120 |

自算 p95（4.076 / 3.764）与采集侧上报值完全吻合，说明派生逻辑正确；这条也说明 Stage 29 两档都没有掉帧风险。

验证方式：在代理运行根内建临时合成目录跑一遍报告生成器，确认 `REPORT.md` 出现新行、`report.json` 出现新字段，验证后已删除临时目录（运行根仍为 9 个）。安装清单随之为 `version=0.3.3`，`DOCTOR_SUMMARY PASS failures=0 warnings=2`。

### 仍存在
- 队列 `status=queued` 仍需你在队列仓更新为 completed。
- `report.json` 仍不含 p99 与 >10ms 帧数（Stage 29 文档未要求）。
