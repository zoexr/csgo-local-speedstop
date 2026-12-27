# Local SpeedStop · CS:GO Legacy 单机急停

[English](README.md) · 简体中文

这是一个用于 **CS:GO Legacy 单人机器人练习** 的 SourceMod 插件。松开最后一个移动键后，插件根据实际水平移速、当前枪械和开镜状态决定是否反向减速。速度降到目标线就停止补键，再次按下移动键就交还控制权。

实机测试环境为 Windows、CS:GO Legacy 1.38.8.1、SourceMod 1.11.0.6956 和 128 tick 本地主机。只对 1 号位的本地主机玩家生效，有其他真人加入时自动暂停。不支持专用服务器和 CS2。

## 安装

1. 先安装 [Metamod:Source](https://www.metamodsource.net/) 和带 SDKTools 的 [SourceMod](https://www.sourcemod.net/)。在本地地图的控制台输入 `sm plugins list`，确认能列出插件。
2. 退出其他急停脚本。把 `local_speedstop.smx` 放进 `csgo/addons/sourcemod/plugins/`。如果下载了 **Local-SpeedStop-v1.0.0.zip**，也可以直接把压缩包里的 `addons` 文件夹合并到游戏的 `csgo` 目录，保留原有插件。
3. 启动本机机器人对局。已在地图内时，可以输入 `sm plugins load local_speedstop` 或切换地图。
4. 切到步枪，输入 `sm_jt_info`。看到 **JT ON**、枪名和两组速度就说明已启用。实时显示默认隐藏。

## 常用命令

控制台命令和聊天命令任选一种。插件沿用游戏里的按键绑定。

| 控制台 | 游戏聊天 | 用途 |
| --- | --- | --- |
| `sm_jt_info` | `!jt_info` | 查看当前状态和上一次急停结果，不改变开关。 |
| `sm_jt_show` | `!jt_show` | 显示或隐藏实时数据，不影响急停。 |
| `sm_jt` | `!jt` | 开关急停。插件加载后默认开启，首次输入会关闭。 |

## 读懂屏幕上的两行数字

第一行显示开关、当前武器、实时水平移速和目标速度线，单位为游戏单位每秒。枪名旁的 `ALT` 表示开镜或副模式。第二行保留最近一次急停记录，下一次松手后才会更新。

```text
JT ON  AK-47  62.0 / 73.0 u/s
已达速度线  215.0 -> 65.3  (73.0)  9 ticks
```

这段实机记录里，玩家松手时速度为 215.0。插件补了 9 条反向移动指令，在速度降到 65.3 时停止补键。界面刷新时速度已经继续降到 62.0。按 128 tick 换算，9 条指令约持续 70 毫秒，不含最初等待换向的时间。

“非枪械 / 暂停”表示当前物品不支持急停。“手动接管”表示玩家重新按下了方向键。“超时停止”表示反向输入达到保护时限。

## 工作方式与限制

- 插件在每条移动指令上读取水平速度向量和当前武器。内置数据来自 Legacy 版的 `csgo/scripts/items/items_game.txt`，涵盖 34 把枪。切枪和开镜时自动更新目标速度。
- 目标线按当前武器模式最高移速的 **34%** 计算。AK-47 约为 73.1，两款 M4 均为 76.5，AWP 未开镜为 68，开镜为 34。受数字显示精度影响，屏幕上的数值有时会低 0.1。
- 松开最后一个移动键后，插件先给手动换向留出时间。首次松手时，64 tick 等 1 条指令，128 tick 等 2 条。连续点按 A/D 时，等待时间会参考最近一次换向间隔。期间如果已经自然减速到目标线以内，就不补键。
- 仍然超速时，插件会结合当前视角，朝实际速度的反方向施加一条移动指令，随后重新检查速度。手动输入优先。受到持续外力时，单次补键约 0.2 秒后停止。

静步和蹲下同样按实测速度判断。完全蹲稳后松手可能显示 0 ticks，全速跑时刚蹲下仍有惯性，可能需要继续减速。持刀、拿手雷、跳跃、离地、爬梯、按使用键等情况下暂停补键。

界面每秒刷新约 10 次。客户端预测和服务器状态可能短暂不同步，已经执行的移动无法撤回。插件只处理移动导致的额外散布，枪械固有散布、后坐力和落地惩罚仍然存在。它不会瞄准或开枪。

## 排查与移除

- **未知命令**　输入 `sm plugins list` 查找 **Local SpeedStop**。如果连 `sm` 都无法识别，检查 [SourceMod 安装](https://wiki.alliedmods.net/Managing_your_Sourcemod_installation)。加载错误可查看 `csgo/addons/sourcemod/logs/`。
- **没有补键**　先用 `sm_jt_info` 检查开关。确认你是本地房间里唯一的真人，处于 1 号位、存活、站在地面上并持有支持的枪械。
- **卸载**　输入 `sm plugins unload local_speedstop` 可立即卸载。长期停用时退出游戏，把 `local_speedstop.smx` 从 `plugins/` 移到 `plugins/disabled/`。

## 从源码编译

把 `local_speedstop.sp` 放到 SourceMod 的 `scripting` 目录，在该目录打开 PowerShell，使用自带编译器和标准头文件。

```powershell
.\spcomp64.exe -E "-iinclude" "-olocal_speedstop.smx" "local_speedstop.sp"
```

按上方安装步骤放置新生成的 `local_speedstop.smx`。编译时间和调试路径可能使不同构建的文件校验值不同。

## 许可

采用 [GNU GPL v3](LICENSE)，附 [SourceMod 许可例外](SOURCEMOD-NOTICE.txt)。详见 [AlliedModders 许可说明](https://www.sourcemod.net/license.php)。发布包同时提供 SourcePawn 源码和编译文件。
