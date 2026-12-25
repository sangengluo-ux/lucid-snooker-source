# 露西德斯诺克 · 音频素材署名与许可

## 台面撞击与落袋录音

以下素材全部取自 **真实台球/斯诺克录音**，原始录音页面均声明为 **CC0 1.0**（公有领域贡献，可自由使用、改写与再分发，无需署名；这里仍列出作者与来源便于追溯）。素材筛选参考了 GitHub 开源项目 `liuxiaogang-com/desktop-icon-billiards` 的 CC0 录音清单，并回到 Freesound 核对原始录音与许可。

- [snooker.wav · huubjeroen（Freesound 218168）](https://freesound.org/people/huubjeroen/sounds/218168/)：欧洲巡回赛职业斯诺克比赛现场调音台录音（48 kHz / 16 bit / 立体声，6:51）。本项目从公开高品质试听音轨截取单次击球、球与球碰撞片段，转为 48 kHz 单声道 16 bit WAV，做峰值/响度归一与首尾淡入淡出：
  - 球杆皮头击打白球：`media/impact/cue_0.wav`（213.641 s，柔和）、`cue_1.wav`（306.824 s，中等）、`cue_2.wav`（383.994 s，发力）
  - 球与球碰撞：`media/impact/ball_0.wav`（148.362 s）、`ball_1.wav`（183.907 s）、`ball_2.wav`（229.157 s）、`ball_3.wav`（279.417 s）、`ball_4.wav`（265.990 s）
- [Pool_Table_Ball_Hit.WAV · AmberdeMeillon（Freesound 443067）](https://freesound.org/people/AmberdeMeillon/sounds/443067/)：球落进袋兜的真实录音（5.218 s 起），用于落袋声 `media/impact/pocket_0~2.wav`。仅做法定音高微调（约 -7% / 0 / +7%，对应不同袋口与入袋速度）与响度归一。
- [pool-ball-bounce-off-rail · mccarthy@bedmas.com（Freesound 42364）](https://freesound.org/people/mccarthy%40bedmas.com/sounds/42364/)：球撞击橡胶库边的真实回弹录音（0.376 s 起），用于库边与袋角声 `media/impact/rail_0~3.wav`、`corner_0~3.wav`、`side_0~3.wav`；通过重采样音高、轻微高频均衡区分软/硬与中袋/角袋袋角，并统一响度。

落袋声独立于库边碰撞声：`table_physics.gd` 用事件类型 4 上报落袋，`match_audio.gd` 播放 `pocket_0~2.wav`。本项目不再使用 Pooltool 自带音效。

## 裁判语音

计分（0–155）、局分、犯规与警告口令均使用微软 Edge 神经网络语音 **en-GB-OliverNeural**（英式男声）合成后裁剪、归一化，不含第三方真人录音：
`media/1.wav … 155.wav`、`v0.wav … v11.wav`、`ref_foul4~7.wav`、`ref_miss.wav`、`ref_free.wav`、`ref_quiet.wav`。

## 其他

观众掌声与背景音乐沿用原有素材，不在本次替换范围内。