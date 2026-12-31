# Stage 54 — 桌下细白结构线 & 舞台背景板卡通插画

分支 `visual/broadcast-ultra`
基线 A = `55e8f66a231ba40c1cc97d8bd7f31421df27e520`（Stage53 报告提交）
改动 B = `11516f11138778569d7ec57ba4987b327e9ab527`
证据提交 = `70353985f026d204a9cf85554a38e1d11a3c92a8`（分支 `automation/local-test-agent`
路径 `automation/local-agent/reports/stage54c-arena-ab-20261231/`，7 文件，36,040,717 B）

本阶段只做 §9.5「一眼就像游戏的残留」清单里的两项，不触碰物理、规则、AI、联机、击球参数、自动更新。

---

## 1. 两个现象与本阶段的根因定位

### 1.1 桌下几根发亮细白线

`assets/table_ultra_data.bin`（GLB，17 个 mesh 节点）里只有两个部件完全位于台面之下：

| 部件 | kind | y 范围（米） |
| --- | --- | --- |
| Hardware | 10 | −0.281 … −0.104 |
| Bracket | 11 | −0.282 … −0.078 |

`table_finish.gdshader` 原先把这两个 kind 当成亮蓝金属：

```
c = kind==10 ? vec3(.21,.203,.207) : vec3(.53,.63,.75);
rough=.29; METALLIC=.48; spec=.52;
EMISSION = c * (.43 + .3*abs(normalize(face).y));
```

即 albedo 已经偏亮，再叠 **0.43～0.73 的自发光**，被台口三盏顶灯一打就在暗色桌肚里
变成几根发光的白线——真人转播里桌下只会是压暗的金属结构剪影，不会有自发光。

### 1.2 舞台背景板是卡通插画

`arena.gd::_build_stage_display()` 原先 `load("res://media/screen.jpg")`，把一张
「枫之谷 / 冒险岛风格」的卡通城堡插画放大裁切贴成 4.88 m 宽的 UNHANDLED 面板，
放在 `center=(0,1.29,5.56)`，背面还 duplicate 了一份。

`crop_screen.png`（2× 放大）确认画面内容是卡通彩虹城堡与卡通角色，与克鲁斯堡转播里
「深色赛事背景板 + 金色赛事字标」完全不是一类东西，是全景里最大的一块「一眼是游戏」。

---

## 2. 改法

### 2.1 `table_finish.gdshader`（kind 10 / 11）

```
c = kind==10 ? vec3(.135,.128,.122) : vec3(.055,.053,.051);
rough = kind==10 ? .45 : .62;
METALLIC = kind==10 ? .35 : .22;
spec = kind==10 ? .30 : .16;
EMISSION = c * .12;
```

Hardware 变成深铁灰（略高于纯黑，能在暗部读出一条结构线），Bracket 压到接近黑，
自发光从 0.43～0.73 降到 0.12，桌肚里不再出现发光白线。

### 2.2 `arena.gd::_build_stage_display()` 重写

- 去掉 `media/screen.jpg` 与背面 duplicate，改为两块同尺寸 QuadMesh 双面暗板。
- 边框 `trim`：`_material("#1a2230", 0.55)`，比面板略亮一档，让板的四边有边界感。
- 面板材质换成新增的 `_board_material()`（内联 ShaderMaterial，`unshaded, cull_disabled`）：
  - 上下渐变基色 `mix(vec3(.026,.032,.042), vec3(.062,.074,.094), uv.y)`
  - 字标背后一圈暖色晕 `vec3(.60,.46,.24) * halo * 0.13`（halo 为以 UV (0.5,0.54) 为中心的
    椭圆衰减），让板读成「有背光的赛事板」而不是一块死黑
  - 四周 10% 边缘轻微压暗 + 极轻颗粒（±0.004）
- 字标沿用 `_screen_text()`：
  - `LUCID SNOOKER` font 62 / pixel_size 0.0032 / `#8e703f`
  - `WORLD CHAMPIONSHIP` font 26 / pixel_size 0.0024 / `#4a4438`

### 2.3 中间版本（记录，不作为交付）

| 探针 | 内容 | 结论 |
| --- | --- | --- |
| `_probe-s54a` | kind10/11 改暗 + 面板纯 `#070a10` 平涂，字标 font 112 / pixel 0.0050 | 白线消失；字标巨大且溢出面板 → 否决 |
| `_probe-s54b` | 同上，字标缩到 62 / 0.0032 与 26 / 0.0024 | 字标尺寸合理；但纯平涂面板在远景里读成「墙上的黑洞」 |
| `_probe-s54c` | 面板改 `_board_material()`（渐变 + 暖晕 + 颗粒） | **定版** |
| 官方 `stage54-arena-ab-20261231` | 用 `63ce898f`（= s54b 内容）跑过一次完整 A/B | 被 s54c 取代，不作为交付，仅留档 |

---

## 3. 官方 A/B 指标（A `55e8f66a` vs B `11516f11`）

| 项目 | A | B | 门槛 | 判定 |
| --- | --- | --- | --- | --- |
| MEAN_ABS_CHANNEL_DIFF | — | 0.0811 | 记录项 | — |
| CHANGED_PIXEL_FRACTION_OVER_8 | — | 0.116% | 记录项 | — |
| 白球 ≥250 占比 | 23.881% | 23.881% | 见 §5 说明 | 无变化 |
| 红球均值裁切率 | 0.000% | 0.000% | 记录项 | 无变化 |
| panorama mean | 32.146 | 24.633 | 记录项 | 面板去卡通后整体下移 |
| panorama p1 / p5 | 3 / 3 | 3 / 3 | ≤5 / ≤20 | 过 |
| panorama p50 | 9 | 6 | §3.1 要求 45–75（与该机位冲突，见 §5） | 不适用 |
| panorama p90 | 111 | 59 | 135–170（同上） | 不适用 |
| panorama p99 | 230 | 186 | 225–245 | A 过；B 因面板压暗落到 186 |
| panorama ≥250 | 0.0227% | 0.0227% | ≤0.05% | 过 |
| panorama ≥245 | 0.0454% | 0.0332% | ≤0.15% | 过 |
| panorama pure 255 | 0.02035% | 0.02035% | ≤0.005% | 两组同值（既有偏差，非本阶段引入） |
| 台呢均值 RGB | 84.8 / 162.9 / 102.4 | 84.7 / 162.8 / 102.2 | R 45–110、G 160–190、B 45–110 | 过 |
| 台呢饱和度 | 0.480 | 0.481 | 0.40–0.78 | 过 |
| `w1.png` mean | 153.638 | 153.635 | 记录项 | 球体链路未受影响 |
| `w1.png` ≥250 | 0.2003% | 0.2002% | 见 §5 | 无变化 |
| 背景板带（右上 760×440）mean | 57.6 | 14.6 | 记录项 | 卡通插画 → 暗色赛事板 |
| 背景板带 max | 246 | 224 | 记录项 | 最亮点由插画高光变为字标/灯环 |

> p90 / p99 的下降全部来自「背景板不再是一块高饱和卡通插画」这一处。用同样的
> 760×440 面板窗口量，A 是 mean 57.6 / max 246（插画），B 是 mean 14.6 / max 224（赛事板）。

> `pixel-audit` 的 0.0811 / 0.116% 是在 `lucid_visual_capture.png`（主视角）上算的，
> 该视角不含背景板，所以这个数字**只反映桌下结构线的变化**，不能用来代表本阶段的全部差异；
> 全景差异见上表。

---

## 4. 观感验证

- `s54_under_ab.png`（桌下 420×200 区域 2×，BEFORE/AFTER 并排）：A 里桌肚有四根发光的
  斜白线（Bracket 斜撑、Hardware 横梁），B 里同一位置只剩压暗的深铁色结构线，不再发光。
- `s54_board_ab.png`（右上 760×440，BEFORE/AFTER 并排）：A 是一整块彩虹卡通城堡插画，
  B 是深藏青面板 + 暖色晕 + 金色 `LUCID SNOOKER` 字标，四边有窄边框。
- 主视角 `lucid_visual_capture.png` 两组几乎一致（mean 差 0.003），说明改动没有波及
  台面、球体、观众席的正常曝光。

---

## 5. 已知残留

1. `pixel-audit` 的 `WHITE_BALL_CLIPPED`（23.881%）与验收标准 §3.3「白球 ≥250 ≤3.5%」
   口径不一致：前者是球 ROI 内裁切像素占比，后者是全帧占比。两组数值完全相同，说明
   本阶段没有引入回归；口径统一仍挂在 Stage52 遗留项上，等用户确认后再改 §3.3 文字。
2. panorama `p50 / p90` 永远够不到 §3.1 的 45–75 / 135–170，因为该门槛是按
   转播机位（近台、低角度、台呢占画面 40%+）定的，而当前 `panorama` 是高位全景。
   要真正判定这两条，得等 §4 转播机位改造。
3. 背景板现在整体偏暗（面板带 mean 14.6）。它读成「有背光的深色赛事板」，但如果后续
   要让这块板更接近克鲁斯堡实景，可以再加一条底部 uplight 光带把 mean 提到 25–35。
4. 背景板在 `panorama` 这种超广角高位机位下会以一块矩形切过右侧观众席，边缘是硬直线。
   这是机位几何造成的，主视角看不到；若以后加转播机位需要复核。
5. Stage53 的两处残留仍在：`Collars` 布拱仍按 197 mm 原宽度、袋鼻端在 30 cm 级极近景是硬边。
6. 右侧椅背的蓝色亮斑（`stage45-crowdedupe-ab-20261231/crop_right.png`）本阶段未处理。

---

## 6. 复现

```
# 探针（本地副本 D:\Godot\test\LUCID-s2probe，40–60 秒一轮）
run_probe.ps1 -Tag s54c

# 官方 A/B（先建目录，再 stage、invoke、bundle、upload）
Stage-LucidVisualAB.ps1 -RunDirectory <rd> -CommitA 55e8f66a... -CommitB 11516f11... -Token <tok>
Invoke-LucidVisualAB.ps1 -RunDirectory <rd> -Stage 54 -ConfirmNonGamingSession
New-LucidEvidenceBundle.ps1 -RunDirectory <rd>
Upload-LucidVisualEvidence.ps1 -RunDirectory <rd> -Token <tok>
```
