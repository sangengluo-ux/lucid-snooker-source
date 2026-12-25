# 露西德斯诺克 · 音频素材署名与许可

## 台面撞击与落袋录音（v5.2.0 更新）

以下素材全部取自真实台球/斯诺克录音（48 kHz，截取为单声道 16 bit WAV），均可商用；各素材的许可与署名如下。

- [snooker.wav · huubjeroen（Freesound 218168）](https://freesound.org/people/huubjeroen/sounds/218168/)：欧洲巡回赛职业斯诺克比赛现场调音台录音（6:51）。从公开高品质试听音轨截取 11 个互不相同的真实球与球碰撞瞬间，用于 `media/impact/ball_0.wav` ～ `ball_10.wav`（对应录音时间 11.21 / 12.03 / 35.38 / 36.54 / 147.31 / 183.11 / 183.90 / 285.24 / 306.83 / 342.67 / 384.00 s）。只做首尾淡入淡出、峰值归一与轻微低切。许可：CC0 1.0（公有领域）。
- [S02-22 Billiards cue stick hits ball.wav · craigsmith（Freesound 675330）](https://freesound.org/people/craigsmith/sounds/675330/)：台球厅球杆皮头击打白球的近距录音（116 s，多次干净击球）。截取 3 个清晰、无二次杂音的击球瞬间（录音 0.26 / 3.82 / 7.23 s），用于 `media/impact/cue_0.wav`、`cue_1.wav`、`cue_2.wav`（软/中/发力三档）。处理：2 ms 淡入、90–110 ms 淡出、75 Hz 低切与轻微低架，峰值归一至 -2.5 dBFS。许可：CC0 1.0（公有领域）。
- [SPRTIndor-BILLIARDS_Dropping Ball In Pocket 01_KVV AUDIO_FREE · KVV_Audio（Freesound 851090）](https://freesound.org/people/KVV_Audio/sounds/851090/)：球落入袋口的近距录音（3 次干净落袋）。截取 3 个互不相同的落袋瞬间（录音 0.16 / 1.67 / 3.18 s），用于 `media/impact/pocket_0.wav`、`pocket_1.wav`、`pocket_2.wav`。处理（已改动原素材）：55 Hz 低切、7.2 kHz 低通、180 Hz 低架 +2.5 dB、首尾淡入淡出并归一至 -2.5 dBFS，以贴近斯诺克皮袋口的短促闷响。许可：[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)；署名：**KVV_Audio / Freesound**。
- [pool-ball-bounce-off-rail.wav · mccarthy@bedmas.com（Freesound 42364）](https://freesound.org/people/mccarthy%40bedmas.com/sounds/42364/)：球撞击橡胶库边的真实回弹录音，用于库边与袋角声 `media/impact/rail_0~3.wav`、`corner_0~3.wav`、`side_0~3.wav`；通过自然重采样音高与轻微高频均衡区分软/硬、中袋/角袋，并统一响度。许可：CC0 1.0（公有领域）。

落袋声独立于库边碰撞声：`table_physics.gd` 用事件类型 4 上报落袋，`match_audio.gd` 播放 `pocket_0~2.wav`。

## 裁判语音

计分（0–155）、局分、犯规与警告口令均使用微软 Edge 神经网络语音 **en-GB-OliverNeural**（英式男声）合成后裁剪、归一化，不含第三方真人录音：
`media/1.wav … 155.wav`、`v0.wav … v11.wav`、`ref_foul4~7.wav`、`ref_miss.wav`、`ref_free.wav`、`ref_quiet.wav`。

## 其他

观众掌声与背景音乐沿用原有素材，不在本次替换范围内。