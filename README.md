# Lucid Snooker（源码仓库）

Godot 4.7（Forward Plus）斯诺克游戏的私有源码仓库。公开的更新分发在
`lucid-snooker-updates` 仓库，本仓库只放源码与素材源文件。

主场景：`practice.tscn`（脚本 `practice.gd`）。

## 主要模块（根目录）

| 文件 | 职责 |
| --- | --- |
| `practice.gd` | 主玩法编排：模式、回合流程、输入、出杆、相机、HUD、在线对局状态同步 |
| `practice_helpers.gd` | `practice.gd` 的无状态辅助：力度曲线、瞄准基、HUD 控件构建（纯函数/静态函数） |
| `snooker_rules.gd` | 斯诺克规则与计分 |
| `table_physics.gd` | 球台物理模拟 |
| `table_view.gd` / `base_view.gd` / `table_pro.gd` | 球台与场景渲染、球杆/瞄准线表现 |
| `computer_player.gd` | 电脑 AI 对手（选球、走位、安全球评估） |
| `camera_director.gd` | 镜头调度 |
| `aim_geometry.gd` / `shot_preview.gd` | 瞄准几何与击球预览 |
| `arena.gd` | 赛场环境与观众 |
| `main_menu.gd` / `match_scoreboard.gd` / `match_stats.gd` / `match_final.gd` | 菜单、记分牌、统计与结算 |
| `online.gd` / `online_lobby.gd` | 在线大厅与对局（Epic Online Services，见 `addons/`） |
| `update_service.gd` | 客户端更新检查与下载 |
| `match_audio.gd` | 对局音效（素材出处见 `AUDIO_CREDITS.md`） |
| `chalk_rig.gd` / `cue_tip_control.gd` / `spin_icon.gd` | 巧克粉、杆头落点与旋转指示 |
| `*.gdshader` | 球、台呢、球杆、观众、瞄准带等自定义着色器 |

## 版本约定

提交信息形如 `v5.2.6: <本次改动一句话>`，小步快跑、每版可玩。

## 整理建议（未实施，供后续参考）

几个大文件（`practice.gd`、`base_view.gd`、`computer_player.gd`）仍在根目录。
建议后续按职责分目录时，一次只搬一个模块并同步更新所有 `preload("res://...")`
引用与 `.uid` 文件，搬完在 Godot 里完整跑一局再合并；不要一次性大搬家。
