# Stage53 袋口着色修正 + 视觉袋口收窄

- 日期：2026-12-31
- A（改前）：`0c51d12421a006ae11bb102b01f184080ce7f848`
- B（改后）：`95aa440f5e98019234ee08eca8aaa73b558cdb0f`
- 官方 A/B run：`stage53-pocket-ab-20261231`
- 证据分支：`automation/local-test-agent` @ `a9d826af3c2b96b8a1c2c8618bc9b0c3d86b0cb9`
- A/B 变化文件：2（`table_finish.gdshader`、`table_pro.gd`）

## 1. 用户提出的两个现象与根因

### 1.1 袋角一圈「荧光绿」

不是贴图问题，是自发光过头。`table_finish.gdshader` 里：

- kind 5（库边）：`EMISSION = c*(0.160+0.112*smoothstep(0, rail_top, pos.y))`，库鼻倒角再叠 `wall_face*bevel*.16` 与 `top_face*bevel*.20`；
- kind 4（袋口包布）：更极端，`EMISSION = c*(1.0+.10*crown*topf)` ≈ 全自发光。

自发光是 RGB 同时加，台呢绿本身 R 低，一加就被洗成浅薄荷绿，于是袋角出现一圈发光的亮绿 + 塑料感。改前实测库边 RGB 105,156,123（台呢 55,133,74，B/G 比 0.79 对 0.55）。

修正：

| 位置 | 改前 | 改后 |
| --- | --- | --- |
| 库边自发光 | `0.160+0.112` | `0.082+0.050` |
| 库鼻倒角 | `.16` / `.20` | `.07` / `.09` |
| 袋口包布自发光 | `1.0` | `.34` |

### 1.2 中袋整块全黑

kind 4 里中袋是**单独一个 `if(mid)` 分支**，整块压成 `vec3(.0145,.0135,.0125)` 近黑 + `EMISSION=dk*.85` + `rough=.86`；角袋走的是另一条路（包布绿袋角 + 外侧牛皮带 + 袋喉沉影）。同一张桌子两种材质，所以角袋绿、中袋黑。

修正：中袋并入角袋分支（`odir = mid ? vec2(0., sign(q.y)) : normalize(vec2(sign(q.x), sign(q.y)))`），并在袋喉加两段过渡——先留约 30mm 被顶灯余光扫到的暗绿布（`clothdeep = cloth*vec3(.46,.50,.47)`），再沉进袋底黑影：

```
col = mix(col, clothdeep, clamp(smoothstep(.014, -.010, pos.y)*.88, 0., 1.));
col = mix(col, cave, smoothstep(-.014, -.052, pos.y)*.95);
```

## 2. 袋口几何收窄（方案 A 本体）

### 2.1 量测

用 Python 直接解析 `assets/table_ultra_data.bin`（GLB，18,305,076 B，17 个 mesh 节点）：

- 库边内表面 z=±0.889 / x=±1.7845；
- 中袋鼻尖 |x|=89.5mm（顶部带）→ **中袋口 179mm**；
- 角袋鼻尖：长库侧距角 138.5mm、短库侧距角 140.1mm → **对角开口 197mm**。

物理侧 `table_physics.gd`：`SIDE_MOUTH=0.110`、`CORNER_MOUTH=0.096`。也就是视觉袋口比物理袋口宽了近一倍。

### 2.2 做法

袋口形状烘在 GLB 网格里、没有可调参数，也无法只重建可见件（袋口与库边是同一块几何），所以改为**运行时顶点收缩**：在 `table_pro.prepare()` 里对 `Cushions` 的 surface arrays 做按袋心的径向压缩，重建 ArrayMesh。

- 中袋：`t=|x|`，`t<=89.5mm` 按 0.6145 缩放（鼻尖 89.5→55.0mm），`89.5~164.5mm` 平滑回落，之外完全不动；
- 角袋：`d = 半长-|x|`（或 `半宽-|z|`），`d<=138.5mm` 按 0.4903 缩放（138.5→67.9mm），`138.5~228.5mm` 回落；
- 两套映射由 `d<=0` 自我保护、互不重叠，因此可对每个顶点无条件顺序施加；
- 法线按逆矩阵近似修正（`n.x/kx, n.y, n.z/kz` 再归一化），避免收缩区出现假高光；
- 收缩后仍要过 `prepare()` 的 Baize/Cushions AABB 与 `RAIL_TOP` 校验，超差就 `push_warning` 并回退内置表——保证这条路不会破坏桌子整体。

结果：**中袋 179→110mm、角袋 197→96mm，视觉袋口与物理袋口一致。**

## 3. 官方 A/B 结果

```
MEAN_ABS_CHANNEL_DIFF = 0.3665
CHANGED_PIXEL_FRACTION_OVER_8 = 1.463%
```

变化集中在袋口区域，符合「只改袋口」的预期。

| 指标 | A | B | 门槛 | 判定 |
| --- | --- | --- | --- | --- |
| panorama p1 | 3 | 3 | ≤5 | 通过 |
| panorama p90 | 114 | 111 | [135,170] | 未过（机位依赖，见 §5） |
| panorama p99 | 230 | 230 | [225,245] | 通过 |
| panorama mean | 32.28 | 32.15 | — | 无漂移 |
| ≥250 占比 | 0.0227% | 0.0227% | ≤0.05% | 通过 |
| 纯 255 占比 | 0.02035% | 0.02035% | ≤0.005% | 未过（LED 大屏贡献，见 §5） |
| 台呢 RGB | 87.5 / 165.4 / 105.0 | 84.8 / 162.9 / 102.4 | R 45–110、G 160–190、B 45–110 | 通过 |
| 台呢饱和度 | 0.472 | 0.480 | [0.40, 0.78] | 通过 |

`w1.png`（白球近景，不含袋口）A/B 完全一致，确认本次改动没有波及球体与球影链路。

## 4. 试过但否决

- **Collars（袋兜布拱）同步收窄**：布拱按同一套映射收缩后，布拱与新袋鼻之间露出一条黑缝，袋口读成「悬空的耳机拱 + 两根刀片」，比不收更假。已关闭，保留 `JAW_NARROW_COLLARS=false` 作为开关留档。
- **直接编辑 GLB 二进制**：18.3MB 二进制入库、且改完无法用参数复现，改为运行时装调。
- **只重建可见袋口部件 / 加包边补件**：用户已明确否决自造盖板类补件，且袋口与库边同属一块几何，无法只重建局部。

## 5. 已知残留（未在本阶段处理）

1. **布拱宽度**：`Collars` 仍按 197mm 原宽度，近景（30cm 级机位）能看到布拱略宽于新袋口。正常击球/转播机位不出现。
2. **袋鼻端硬边**：原厂模型鼻端本就没有圆角，收到 96mm 后在极近景读成薄刀口。要圆角需重做几何，不属本阶段。
3. **p90 与纯 255 两项未过**：都与 §3.7 背景/LED 大屏和当前全景机位绑定（p50∈[45,75] 亦为已知机位冲突），要等 §4 转播机位改造后统一复测。
4. 桌下细白结构线、右侧椅背蓝色亮斑仍未定位。

## 6. 复现

```
# 探针（单轮 40–60 秒，含袋口近景 pk / pm）
run_probe.ps1 -Tag s53c

# 官方 A/B
Stage-LucidVisualAB.ps1 -RunDirectory <dir> -CommitA 0c51d124... -CommitB 95aa440f... -Token <tok>
Invoke-LucidVisualAB.ps1 -RunDirectory <dir> -Stage 53 -ConfirmNonGamingSession
New-LucidEvidenceBundle.ps1 -RunDirectory <dir>
Upload-LucidVisualEvidence.ps1 -RunDirectory <dir> -Token <tok>
```
