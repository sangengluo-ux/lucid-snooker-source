# 露西德斯诺克 · 音频素材署名与许可

## 台面撞击与落袋录音（v5.1.9 重新采集）

以下素材全部取自 **CC0 1.0** 的真实斯诺克/台球录音（公有领域贡献，可自由使用、改写与再分发）。素材筛选参考了 GitHub 开源项目 `liuxiaogang-com/desktop-icon-billiards` 的 CC0 录音清单，并回到 Freesound 核对原始录音与许可。

- [snooker.wav · huubjeroen（Freesound 218168）](https://freesound.org/people/huubjeroen/sounds/218168/)：欧洲巡回赛职业斯诺克比赛现场调音台录音（48 kHz / 16 bit / 立体声，6:51）。本项目从公开高品质试听音轨截取 11 个互不相同的真实球与球碰撞瞬间，转为 48 kHz 单声道 16 bit WAV，只做首尾淡入淡出、峰值归一与轻微低切：
  - `media/impact/ball_0.wav` ～ `ball_10.wav`（对应录音时间 11.21 / 12.03 / 35.38 / 36.54 / 147.31 / 183.11 / 183.90 / 285.24 / 306.83 / 342.67 / 384.00 s）
- [Potting snooker balls.mp3 · Caitlin_100（Freesound 365525）](https://freesound.org/people/Caitlin_100/sounds/365525/)：斯诺克球杆皮头击打白球的真实录音，用于柔和、中等力度击球声 `media/impact/cue_0.wav`、`cue_1.wav`（录音 0.17 s / 0.57 s）。
- [pool-ball-strike.wav · mccarthy@bedmas.com（Freesound 42365）](https://freesound.org/people/mccarthy%40bedmas.com/sounds/42365/)：球杆发力击球的真实录音，用于发力击球声 `media/impact/cue_2.wav`。
- [pool-ball-bounce-off-rail.wav · mccarthy@bedmas.com（Freesound 42364）](https://freesound.org/people/mccarthy%40bedmas.com/sounds/42364/)：球撞击橡胶库边的真实回弹录音，用于库边与袋角声 `media/impact/rail_0~3.wav`、`corner_0~3.wav`、`side_0~3.wav`；通过自然重采样音高与轻微高频均衡区分软/硬、中袋/角袋，并统一响度。
- [B_1 pool ball falling.wav · Yarmonics（Freesound 441857）](https://freesound.org/people/Yarmonics/sounds/441857/)：球落入袋口的真实闷响，用于 `media/impact/pocket_0.wav`。
- [Pool Ball Sinking · ChloePieterse（Freesound 763601）](https://freesound.org/people/ChloePieterse/sounds/763601/)：球落袋后在袋兜/球道内滚动的真实录音，用于 `media/impact/pocket_1.wav`、`pocket_2.wav`，低通去掉链网状高频以贴近斯诺克皮袋口。

落袋声独立于库边碰撞声：`table_physics.gd` 用事件类型 4 上报落袋，`match_audio.gd` 播放 `pocket_0~2.wav`。

## 裁判语音

计分（0–155）、局分、犯规与警告口令均使用微软 Edge 神经网络语音 **en-GB-OliverNeural**（英式男声）合成后裁剪、归一化，不含第三方真人录音：
`media/1.wav … 155.wav`、`v0.wav … v11.wav`、`ref_foul4~7.wav`、`ref_miss.wav`、`ref_free.wav`、`ref_quiet.wav`。

## 其他

观众掌声与背景音乐沿用原有素材，不在本次替换范围内。