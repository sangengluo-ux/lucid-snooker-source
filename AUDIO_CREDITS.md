# 露西德斯诺克 · 音频素材署名与许可

## 台面撞击与落袋录音

以下录音取自开源台球物理项目 **Pooltool**（https://github.com/ekiefl/pooltool，Apache License 2.0，`pooltool/sounds/` 目录）。本项目对其做了截取、音高微调、均衡、叠层与短混响处理，不代表原作者对本游戏的背书。

- `ball.ogg` → 球与球的碰撞音（`media/impact/ball_0~3.wav`）
- `cue.ogg` → 球杆皮头击打白球音（`media/impact/cue_0~2.wav`）
- `cushion.ogg` → 库边橡胶回弹及袋角碰撞音（`media/impact/rail_0~3.wav`、`corner_0~3.wav`、`side_0~3.wav`）
- `pocket.ogg` → 球落入袋兜的闷响，叠加轻微袋内球道余振（`media/impact/pocket_0~2.wav`）

落袋声现在独立于库边碰撞声：`table_physics.gd` 用事件类型 4 上报落袋，`match_audio.gd` 播放 `pocket_0~2.wav`。

## 裁判语音

计分（0–155）、局分、犯规与警告口令均使用微软 Edge 神经网络语音 **en-GB-OliverNeural**（英式男声）合成后裁剪、归一化，不含第三方真人录音：
`media/1.wav … 155.wav`、`v0.wav … v11.wav`、`ref_foul4~7.wav`、`ref_miss.wav`、`ref_free.wav`、`ref_quiet.wav`。

## 其他

观众掌声与背景音乐沿用原有素材，不在本次替换范围内。