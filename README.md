# Local SpeedStop

English · [简体中文](README.zh-CN.md)

A SourceMod plugin for **solo bot practice in CS:GO Legacy**. Release your movement keys and the plugin briefly applies counter-movement until your measured horizontal speed reaches the threshold for your current weapon. Press a movement key again to take control immediately.

**Tested with** CS:GO Legacy 1.38.8.1 on Windows, SourceMod 1.11.0.6956 and a 128-tick listen server. This build targets the local host in slot 1. It disables assistance when another human joins. Dedicated servers and CS2 are unsupported.

## Install

1. Start with a working [Metamod:Source](https://www.metamodsource.net/) and [SourceMod](https://www.sourcemod.net/) installation, including SDKTools. On a local map, run `sm plugins list` in the game console to check that SourceMod is running.
2. Close any other counter-strafe scripts. Copy `local_speedstop.smx` into `csgo/addons/sourcemod/plugins/`. If you downloaded **Local-SpeedStop-v1.0.0.zip**, merge its `addons` folder into the game's `csgo` folder instead. Keep your existing plugins.
3. Start a local bot match. If you're already on a map, run `sm plugins load local_speedstop` or change maps.
4. Equip a rifle and run `sm_jt_info`. Look for **JT ON**, the weapon name and two speeds. The live HUD starts hidden.

## Commands

Use the console command or its chat equivalent. No key binding changes are required.

| Console | Chat | Action |
| --- | --- | --- |
| `sm_jt_info` | `!jt_info` | Check the current state and the last stop without changing anything. |
| `sm_jt_show` | `!jt_show` | Show or hide the live HUD. Assistance stays in its current state. |
| `sm_jt` | `!jt` | Toggle counter-movement. It starts **on** when the plugin loads. |

## Read the HUD

The first line shows the live state, weapon, horizontal speed and threshold in game units per second. `ALT` indicates a scoped or alternate weapon mode. The second line keeps the most recent stop on screen until another one occurs.

```text
JT ON  AK-47  62.0 / 73.0 u/s
已达速度线  215.0 -> 65.3  (73.0)  9 ticks
```

In this recorded example, the player released movement at 215.0 u/s. The plugin applied reverse input for nine commands and stopped at 65.3 u/s. The live speed had already fallen to 62.0 u/s when the HUD refreshed. Nine ticks at 128 tick/s is about 70 ms of counter-input, excluding the initial wait.

The in-game messages in v1.0.0 are in Chinese.

| HUD text | Meaning |
| --- | --- |
| 待命 · 减速中 | Ready · Slowing down |
| 已达速度线 | Speed reached the threshold or fell below it. |
| 手动接管 | Your movement input took over. |
| 超时停止 · 已中止 | Time limit reached · Stop cancelled |
| 非枪械 / 暂停 | The current item is unsupported. Counter-movement is paused. |

## How it works

- The server reads the player's horizontal velocity and active weapon on each movement command. The weapon table covers 34 firearms from the Legacy `csgo/scripts/items/items_game.txt` file. Switching weapons or scoping updates the threshold automatically.
- The target is **34% of the weapon's maximum movement speed** in its current mode. Typical thresholds are about 73.1 u/s for an AK-47, 76.5 for either M4 and 68 or 34 for an unscoped or scoped AWP. The HUD can display a tenth less due to numeric formatting.
- After you release your last movement key, the plugin briefly waits for a direction change. The initial wait is one command at 64 tick/s or two at 128. During repeated A/D taps it adapts to the recent gap. If friction already slowed you enough, the stop uses zero counter-input commands.
- When you are still above the threshold, the plugin opposes the actual velocity vector relative to your view. It checks again after movement. Each correction lasts one command. A new movement input takes priority, and a safety limit ends a correction after about 0.2 seconds.

Walking and crouching use the same speed check. A settled crouch may require no correction. Crouching during a run can leave enough momentum to trigger one. Assistance pauses for knives, grenades, jumps, airborne movement, ladders, using objects and other unsupported states.

The HUD refreshes about ten times a second. Server movement and client prediction can briefly disagree. A completed movement step cannot be undone. The threshold addresses movement-related inaccuracy only. Weapon spread, recoil and landing penalties still apply. The plugin never aims or fires.

## Troubleshooting and removal

- **Unknown command** — Check `sm plugins list` for **Local SpeedStop**. If `sm` itself is unknown, check your [SourceMod installation](https://wiki.alliedmods.net/Managing_your_Sourcemod_installation). For load errors, inspect `csgo/addons/sourcemod/logs/`.
- **No counter-movement** — Confirm that you're the only human, hosting a local match in slot 1, alive, on the ground and holding a supported firearm. Check `sm_jt_info` before using the toggle.
- **Unload now** — Run `sm plugins unload local_speedstop`. To keep it disabled after a map change, close the game and move `local_speedstop.smx` from `plugins/` into `plugins/disabled/`.

## Build from source

Place `local_speedstop.sp` in SourceMod's `scripting` directory. Open PowerShell there and run the bundled compiler with the standard includes.

```powershell
.\spcomp64.exe -E "-iinclude" "-olocal_speedstop.smx" "local_speedstop.sp"
```

Install the resulting `local_speedstop.smx` as described above. Compiler timestamps and debug paths can change the file hash between builds.

## License

[GNU GPL v3](LICENSE) with the [SourceMod licensing exceptions](SOURCEMOD-NOTICE.txt). See the [AlliedModders license FAQ](https://www.sourcemod.net/license.php). The SourcePawn source is distributed alongside the compiled plugin.
