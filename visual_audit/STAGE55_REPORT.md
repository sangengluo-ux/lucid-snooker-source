# Stage 55 — 选手座椅绒面 & 悬空侧桌

分支 `visual/broadcast-ultra`
基线 A = `32d882057bf5691d06db21728b49d2a59eae407c`（Stage54 报告提交）
改动 B = `f082e313a19719095b46442c6597e725a87d8457`
证据提交 = `3c06a30f90e3bbce9c3ead166b9ce70e297e9686`（分支 `automation/local-test-agent`
路径 `automation/local-agent/reports/stage55-chair-ab-20261231/`，7 文件，35,814,451 B）
`changed_files=1`（仅 `arena.gd`）

本阶段处理 §9.5 清单里「右侧椅背蓝色亮斑」与它在同一画面里牵出的悬空圆桌。

---

## 1. 两个现象与根因

### 1.1 椅背的亮蓝色鼓包

选手座椅挂在 `_seating()` 的 `textile` 着色器上，原代码：

```
float rim = pow(1.-abs(dot(NORMAL,VIEW)),3.);
vec3 col = tone*weave*(.7+.3*smoothstep(-.83,-.30,pt.y));
EMISSION = ALBEDO*(.05+.04*rim);
ROUGHNESS=.86; SPECULAR=.14;
```

- `rim` 是掠射角项：靠背转到与视线接近垂直时 `rim → 1`，`EMISSION` 抬到 albedo 的 0.09；
- `ROUGHNESS=.86` 又让顶灯的宽瓣高光铺满整个靠背曲面；
- 两个叠加正好落在靠背左侧的鼓包上，读成一块发光的塑料蓝。

`ALBEDO` 本身也被 `(.7+.3*smoothstep(-.83,-.30,pt.y))` 抬亮：越靠靠背上沿越亮。

### 1.2 悬浮的金色圆饼

侧桌是 `media/side.bin` 进来的 `tea` 模型，`_seating()` 里被复制两份放在
`(±2.1, FLOOR_Y-0.018, 4.27)`、缩放到 `0.00093`。它的问题不是模型本身：

- 桌腿在暗场里几乎不掉任何光，等同于消失；
- 只剩一块带颗粒织纹的深棕桌面 + 金色包边悬在空中；
- 位置正好压在围屏 `LUCID SNOOKER` 的「NOOKER」上，把字标遮掉一半。

世锦赛选手座椅旁边本来也没有这种小圆桌。

---

## 2. 改法（全部在 `arena.gd`）

### 2.1 `_seating()` 的 `textile` 着色器

```
vec3 col = tone*weave*(.62+.38*smoothstep(-.83,-.36,pt.y));
ALBEDO = OUTPUT_IS_SRGB ? col : pow(col, vec3(2.2));
EMISSION = ALBEDO*.026;
ROUGHNESS=.95; SPECULAR=.05;
```

- 删掉 `rim` 掠射自发光，`EMISSION` 变成常量 0.026（只保证暗场里还有一点体积感）；
- `ROUGHNESS .86→.95`、`SPECULAR .14→.05`：绒面变哑，顶灯不再在靠背上铺宽瓣高光；
- 竖向梯度权重由 `.7+.3` 收到 `.62+.38` 且分界抬到 `-0.36`，靠背上沿不再被抬亮。

### 2.2 `_chair_theme()` 绒面基色压深一档

| 座位 | 改前 base | 改后 base | 改前 cushion | 改后 cushion |
| --- | --- | --- | --- | --- |
| PlayerChairA | `#1f2d44` | `#1a2436` | `#16233a` | `#141d2d` |
| PlayerChairB | `#22304a` | `#1d2740` | `#19263c` | `#16203a` |

### 2.3 撤掉侧桌

删除 `_seating()` 里的 `desk` 三行（`tea.duplicate()` / `add_child` / `position`+`scale`），
保留 `tea.free()`。`media/side.bin` 仍在 allowlist 内、仍会被读入，只是不再实例化。

---

## 3. 官方 A/B 指标（A `32d88205` vs B `f082e313`）

| 项目 | A | B | 门槛 | 判定 |
| --- | --- | --- | --- | --- |
| MEAN_ABS_CHANNEL_DIFF | — | 0.1875 | 记录项 | — |
| CHANGED_PIXEL_FRACTION_OVER_8 | — | 0.811% | 记录项 | — |
| 白球 ≥250 占比 | 23.881% | 23.881% | 见 Stage54 §5 | 无变化 |
| 红球均值裁切率 | 0.000% | 0.000% | 记录项 | 无变化 |
| panorama mean | 24.633 | 24.642 | 记录项 | 无变化 |
| panorama p1 / p5 | 3 / 3 | 3 / 3 | ≤5 / ≤20 | 过 |
| panorama p90 | 59 | 59 | （与机位冲突，见 Stage54 §5） | 无变化 |
| panorama p99 | 186 | 187 | 225–245 | 与 A 同档（Stage54 已降到 186） |
| panorama ≥250 | 0.0227% | 0.0227% | ≤0.05% | 过 |
| panorama ≥245 | 0.0332% | 0.0332% | ≤0.15% | 过 |
| panorama pure 255 | 0.02035% | 0.02035% | ≤0.005% | 两组同值（既有偏差） |
| 台呢均值 RGB | 84.7 / 162.8 / 102.2 | 84.7 / 162.8 / 102.2 | R 45–110、G 160–190、B 45–110 | 过 |
| 台呢饱和度 | 0.481 | 0.481 | 0.40–0.78 | 过 |
| `w1.png` mean | 153.635 | 153.635 | 记录项 | 球体链路未受影响 |
| `w1.png` ≥250 | 0.2002% | 0.2002% | 见 Stage54 §5 | 无变化 |

结论：进场与球体链路完全没被波及，0.811% 的变化像素集中在座椅与侧桌一块。

---

## 4. 观感验证

`s55_official_chair.jpg`（全景裁切 360×250，2× 放大，A/B 并排）：

- A：靠背左上有一个发亮的蓝色鼓包，且右侧一块金色圆饼盖住「NOOKER」。
- B：靠背变成哑光深藏青，没有掠射亮斑；金色圆饼消失，围屏「LUCID SNOOKER」完整可读。

---

## 5. 已知残留

1. 靠背现在偏暗（在有顶灯的场次里几乎只剩轮廓）。这是「先把假的部分拿掉」的做法，
   真值里选手椅是有侧向补光轮廓的；若要更接近实拍，下一步该给座椅区加一盏低强度侧补光，
   而不是把 albedo 提回去。
2. `media/side.bin` 现在读入但未使用，属死资源；是否彻底从 `_seating()` 去掉那次 load 留到清理阶段。
3. Stage53 残留仍在：`Collars` 布拱按 197 mm 原宽度、袋鼻端 30 cm 级极近景硬边。
4. Stage54 残留仍在：背景板面板带 mean 14.6 偏暗；超广角下背景板硬边切过右侧观众席。
5. `pixel-audit` 的 `WHITE_BALL_CLIPPED`（23.881%）与 §3.3「白球 ≥250 ≤3.5%」口径不一致
   （前者是球 ROI 内占比，后者是全帧占比），等用户确认后再改 §3.3 文字。

---

## 6. 复现

```
run_probe.ps1 -Tag s55a    # 只改绒面着色器
run_probe.ps1 -Tag s55b    # 再撤侧桌（定版）

Stage-LucidVisualAB.ps1 -RunDirectory <rd> -CommitA 32d88205... -CommitB f082e313... -Token <tok>
Invoke-LucidVisualAB.ps1 -RunDirectory <rd> -Stage 55 -ConfirmNonGamingSession
New-LucidEvidenceBundle.ps1 -RunDirectory <rd>
Upload-LucidVisualEvidence.ps1 -RunDirectory <rd> -Token <tok>
```
