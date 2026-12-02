# CRT小蟹闯塔记

**[下载 Windows 64 位试玩包](https://github.com/Qisi3344/clawd-crt-tower/releases/download/playtest-2026.12.02-r2/CRT-Crab-Tower-Windows-x64.zip)**。完整解压 ZIP，双击 `CRT-Crab-Tower.exe`。首次试玩欢迎记录在哪台电脑第一次卡住、当时想做什么，以及最喜欢哪个机关。[提交试玩反馈](https://github.com/Qisi3344/clawd-crt-tower/issues/new?template=playtest.md)

错误隔离区前厅有一块 1P 装甲靶。引猫头鹰俯冲命中，可拿到玩家一号小蟹。下层 A 门接通后，沿亮起的线路可回前厅。现在五条探索路线可以解锁服装，暂停即可原地换装。[入口、出招动图和试玩待办](CRT_CRAB_Code/crt_crab_devkit/docs/CHAPTER_WORKSHOPS.md)

首轮试玩与设备验收见[11 月 30 日交接清单](CRT_CRAB_Code/crt_crab_devkit/docs/HANDOFF_2026-11-30.md)，里面有首轮试玩安排、待验收的设备和 BOOT 美术 PR，以及改完后的回归命令。

六关现已改为连续的分层地图，加入键鼠/触屏选择、横屏双指操作、渐进教程、探索地图、区域复位与旧存档迁移；原剧情、九箱及核心 A→B→C 保留。[本轮交付与通关录像](CRT_CRAB_Code/crt_crab_devkit/docs/EXPLORATION_CONTROLS_REPORT.md)。Windows 仍使用原 `PLAY.cmd` 启动。

当前默认启用复古游戏厅氛围：全场轻三渲二、实体灯具与屏幕局部光、房间围合及稀疏墙地面装饰，音响改为粉紫并加宽约 15%。主菜单设置与暂停菜单可关闭“游戏厅氛围”。[改造对比与验收](CRT_CRAB_Code/crt_crab_devkit/docs/ARCADE_HALL_UPDATE.md)。

当前工程位于 `CRT_CRAB_Code/crt_crab_devkit/`，以该包的完整手册和 `docs/参考图/` 五张图为准。

Windows 打开 `CRT_CRAB_Code/crt_crab_devkit/PLAY.cmd`。引擎、操作、验证与已知限制见工程内 README.md。

当前新增电脑塔周边维修、电玩、供电与梁架四区；真实模型来源、对照图和回归记录见 [环境升级记录](CRT_CRAB_Code/crt_crab_devkit/docs/ENVIRONMENT_CHANGELOG.md) 与 [验收证据](CRT_CRAB_Code/crt_crab_devkit/docs/ENVIRONMENT_QA.md)。

第二阶段加入正式主菜单、四款衣橱、晶体消费、v3 存档兼容与三段传送，详见 [交付与验证](CRT_CRAB_Code/crt_crab_devkit/docs/STAGE_TWO_REPORT.md)。
