# Stage56｜库端面（袋口侧）着色 + 奖杯底座石材化

- 分支：`visual/broadcast-ultra`
- 代码提交：`69348e3766924738264b3f07fea37e4bd53b87d0`（父 `12489b134379c4c971ee2b1539caee8537ccacdd`）
- 官方 A/B：`stage56-jawplinth-ab-20261231`（A=`12489b13`，B=`69348e37`，changed_files=2）
- 改动文件：`table_finish.gdshader`、`trophy.gdshader`

## 1. 现象与根因

两项都属于「远景/中景里一眼读成塑料」的残留。

**① 袋鼻端（cushion cut end）30cm 极近景是硬边**
`table_finish.gdshader` 的 kind5（库边）只有 `bevel`（鼻尖圆角）和 `contact_band`（底部接触带），袋口侧那一刀切平的端面完全没有处理：法线沿库边轴向、颜色与库侧一致、边界零过渡。30cm 近景里读成一块被一刀切下的绿色塑料块（`_probe-s53p0/pk.png`）。

**② 奖杯底座是一整块平涂藏蓝色箱**
`trophy.gdshader` 的 `k==41`（柱身，y −0.82…0.09，x ±0.28）与 `k==44`（顶板）走同一行常量：`c=vec3(.052,.079,.145)*(.55+light)`。unshaded 下 ALBEDO 直接出图，sRGB 后约 RGB(64,78,105)，在近乎全黑的舞台区里**比周围亮 3–4 倍**，是一块无纹理、无渐变、无落地感的亮蓝箱（对照图 `s56_official_plinth.png` 左）。

## 2. 改法

**① 端面着色（只改着色，不改网格）**：插入四行，端面压暗 + 交界圆边亮带，伪造包布卷边：

```glsl
vec3 fn5=normalize(face);
float cap=abs(end_rail?fn5.x:fn5.z);
float cap_zone=smoothstep(.42,.86,cap);              // 朝轴向的整块端面
float cap_roll=(1.-smoothstep(.86,1.0,cap))*smoothstep(.30,.72,cap);  // 端面与顶/立面交界带
c*=1.-.26*cap_zone;
c*=1.+.13*cap_roll;
```

**② 底座石材化**：常量 → 深石灰黑石材，竖向渐变 + 高频细颗粒 + 顶面微亮 + 底部压深 + 掠射微光：

```glsl
float hgt=clamp((p.y+0.82)/0.91,0.,1.);
float grain2=sin(p.x*317.+p.y*463.)*sin(p.z*331.-p.y*289.);  // 高频，避免出现可见条带
vec3 stone=mix(vec3(.013,.015,.020),vec3(.038,.044,.056),.28+.72*hgt);
stone+=vec3(.0045,.0042,.0038)*grain2;
stone*=mix(.58,1.,smoothstep(.0,.09,hgt));   // 落地暗部
stone+=vec3(.005,.005,.006)*smoothstep(.85,.99,abs(n.y));  // 顶面
stone*=.92+.08*light;
c=stone+vec3(.055,.048,.038)*f*.45;          // 掠射微光
```

中间版 `_probe-s56b` 被否决：颗粒频率取 `p.x*37` 量级，在 ±0.28m 的箱体上变成**斜向宽条纹**（`s56b_plinth.png`），底座读成灰条纹箱。改为 300 量级高频后才消失。

## 3. 官方 A/B 指标

| 指标 | A (`12489b13`) | B (`69348e37`) |
| --- | --- | --- |
| MEAN_ABS_CHANNEL_DIFF | — | **0.1674** |
| CHANGED_PIXEL_FRACTION_OVER_8 | — | **0.820%** |
| panorama mean | 24.64 | 24.43 |
| panorama p50 / p90 / p99 | 6.0 / 59.0 / 187.0 | 6.0 / 58.0 / 187.0 |
| panorama ≥250 / 纯255 | 0.023% / 0.0204% | 0.023% / 0.0204% |
| 台呢 mean RGB | 84.7 / 162.8 / 102.2 | 84.6 / 162.7 / 102.1 |
| 台呢 sat | 0.481 | 0.481 |
| w1 mean（近景） | 153.64 | 153.64（完全不变） |
| 白球 ≥250 | 23.881% | 23.881% |

方向性符合预期：只有全景（含底座）发生变化，p90 −1；近景 `w1` 与台呢读数**逐位不变**，球与台呢零影响，属隔离良好的两部件改动。

## 4. 否决记录

- 端面处理**不动网格**：真正的圆角化需要改 `table_assets` 的 Cushions 网格（12343 顶点），会触及物理袋口外形，本轮不做，只做着色错觉。
- 底座第一版（`_probe-s56b`）：低频颗粒 → 斜向宽条纹，否决。
- 底座**不做**成大marble带脉络：远景 200px 宽，脉络必然变成噪点；只保留竖向渐变 + 高频颗粒。

## 5. 已知残留

- 端面着色只是「暗化 + 亮带」的错觉，**剪影仍然是硬边**；30cm 极近景仍能看出是平面切割。
- 底座侧立面目前几乎是均匀暗色（无 AO、无环境反射），25cm 以内近景会读成「哑光黑箱」；真值里这类展台是**深色石材 + 顶部一道扫光**，需要加一盏极低强度顶侧补光（属布光改动，未做）。
- 官方 A/B 的 6 个视角（panorama / w1 / cw / r1 / sr / colors）**不含袋口近景**，端面改动只能用探针 `pk` 视角验证（`_probe-s56c`）。

## 6. 复现命令

```powershell
# 探针（含 pk/pm 袋口视角）
.\run_probe.ps1 -Tag s56c

# 官方 A/B
Stage-LucidVisualAB.ps1 -RunDirectory D:\Godot\test\LucidSnookerTestAgent\runs\stage56-jawplinth-ab-20261231 `
  -CommitA 12489b134379c4c971ee2b1539caee8537ccacdd -CommitB 69348e3766924738264b3f07fea37e4bd53b87d0 -Token <token>
Invoke-LucidVisualAB.ps1 -RunDirectory D:\Godot\test\LucidSnookerTestAgent\runs\stage56-jawplinth-ab-20261231 -Stage 56 -ConfirmNonGamingSession
```
