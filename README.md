# statsdeck

A hardware monitor deck for a second monitor on Hyprland, built with [Quickshell](https://quickshell.org).
It sits across the top of the screen as a set of glass panels that refract the wallpaper behind them.

![statsdeck](docs/deck.gif)

## What it shows

| Part | Contents |
|---|---|
| Header | hostname, kernel, AFK switch, clock and date, uptime, headset battery |
| CPU | Tctl temperature gauge, load, CCD temperature, average and peak clock, load average, 3D chart of per-thread load over the last 40 s, per-thread clock bars |
| GPU | core temperature, load, animated 3D fan, power, VRAM, NVENC/NVDEC, clocks, P-state, PCIe link, load and power chart over 2 min |
| Memory | RAM used / cache / free, zram or swap |
| Drives | every NVMe drive: model, temperature, mount point, usage, live read and write rates |
| Network | interface and address, download and upload rates with a chart, traffic today and this month (vnstat) |
| Processes | task and thread counts, the top 6 processes by CPU, with their RAM |

### AFK switch

![AFK switch](docs/header-afk.gif)

While the switch is on, the computer does not dim, lock, turn off the screens or suspend.
The switch takes the same logind lock as this terminal command:

```sh
systemd-inhibit --what=idle:sleep --why="AFK (panel)" sleep infinity
```

hypridle and other idle daemons respect this lock.

- A click turns the lock on with no time limit. A second click turns it off.
- The arrow next to it opens time presets: 30 min, 1 h, 2 h, 4 h or no limit.
- The state comes from the system, not from the deck. The deck also shows a lock started from a terminal and can end it.
- The lock survives a deck restart. A timed lock ends by itself.

## Where the data comes from

The deck reads data only while it is shown. Every 2 s it reads files in `/proc` and `/sys` through `FileView`, without starting processes.

| Data | Source | Interval |
|---|---|---|
| CPU and per-thread load, context switches | `/proc/stat` | 2 s |
| clocks, CPU model | `/proc/cpuinfo` | 2 s |
| memory, swap | `/proc/meminfo` | 2 s |
| load, thread count, uptime | `/proc/loadavg`, `/proc/uptime` | 2 s |
| network traffic | `/proc/net/dev` | 2 s |
| drive reads and writes | `/proc/diskstats` | 2 s |
| temperatures | `/sys/class/hwmon` (`k10temp` Tctl/Tccd1, `coretemp` Package) and NVMe hwmon | 2 s |
| GPU | `nvidia-smi -lms 2000`, one long-running process | 2 s |
| processes | `top -b -d 2`, one long-running process | 2 s |
| sensor and drive discovery, `df`, interface and IP, vnstat, governor and EPP | `sh` script | 60 s |
| headset battery | `headsetcontrol -b -o json` | 60 s |

`nvidia-smi` and `top` run under `setpriv --pdeathsig TERM`, so they exit together with the deck.
Animations run at 24 fps and stop when GNOME animations are off (`org.gnome.desktop.interface enable-animations`).

## Install

```sh
git clone https://github.com/OppaiHacker/statsdeck ~/.local/share/statsdeck && ~/.local/share/statsdeck/install.sh
```

The installer does these steps:

1. Checks dependencies and warns about missing ones.
2. Links the repo to `~/.config/quickshell/statsdeck`.
3. Creates `~/.config/statsdeck/config.json` and asks which monitor gets the deck.
4. Installs and starts the user service `statsdeck.service`, bound to `graphical-session.target`.

With three or more monitors, pick one by name. To move the deck later, run `install.sh` again: it lists your monitors, shows the current one and keeps it on Enter. Your other settings stay. Without the question: `install.sh --monitor DP-2`. You can also edit `"monitor"` in `config.json`, and the deck moves at once.
To uninstall: `~/.local/share/statsdeck/install.sh --uninstall`. Your `config.json` stays.
To update: `git -C ~/.local/share/statsdeck pull && systemctl --user restart statsdeck`.

To run it by hand: `qs -c statsdeck`.

### Requirements

- Hyprland or another compositor with wlr-layer-shell
- `quickshell` 0.3 or newer
- fonts JetBrainsMono Nerd Font and Fira Sans
- for the GPU panel: an NVIDIA card with `nvidia-smi`
- optional: `vnstat` for daily and monthly traffic, `headsetcontrol` for headset battery, `imagemagick` with `awww` or `swww` for the wallpaper behind the glass

Arch:

```sh
pacman -S quickshell ttf-jetbrains-mono-nerd ttf-fira-sans vnstat imagemagick
```

## Configuration

Settings live in `~/.config/statsdeck/config.json`. The deck watches this file, so changes apply at once, without a restart. A `layer` change recreates the window.
A missing key gets its default value. See [config.example.json](config.example.json) for a full example.

| Key | Default | Description |
|---|---|---|
| `monitor` | `"auto"` | output name, e.g. `"DP-2"` (list them with `hyprctl monitors`); `"auto"` = the first monitor that is not the largest, so a single-monitor setup gets no deck |
| `layer` | `"top"` | layer-shell layer: `background`, `bottom`, `top`, `overlay` |
| `exclusive` | `true` | reserve the space so windows do not go under the deck |
| `margin` | `12` | gap to the screen edge (px) |
| `gap` | `10` | gap between panels (px) |
| `headerHeight` | `50` | header height |
| `rowHeight` | `318` | height of the CPU and GPU panels |
| `systemHeight` | `240` | height of the bottom panel: memory, drives, network, processes |
| `locale` | `"en_US"` | language of the date and month names, e.g. `"pl_PL"` |
| `colorsFile` | `"~/.config/ml4w/colors/colors.json"` | flat JSON of Material colors (matugen); watched, so a wallpaper change recolors the deck |
| `wallpaper` | `""` | image behind the glass; empty = current wallpaper from `awww query` / `swww query` |
| `palette` | Miku | colors pinned over `colorsFile`, e.g. `{"primary": "#39c5bb"}`; `{}` = colors from the file only |

Total deck height is `margin + headerHeight + gap + rowHeight + gap + systemHeight`. Width always equals the monitor width.

To reload colors and wallpaper, e.g. from a wallpaper script:

```sh
qs -c statsdeck ipc call statsdeck reload
```

## Files

```
shell.qml                 entry point: ShellRoot with StatsWindow and IPC
StatsApp/Stats.qml        all readings and history (singleton)
StatsApp/StatsWindow.qml  window and panel layout
StatsApp/AfkSwitch.qml    AFK switch
StatsApp/*.qml            Gauge, CoreScape (3D threads), Fan3D, Spark, Meter, Island...
CustomTheme/Config.qml    config.json loader
CustomTheme/Theme.qml     colors, wallpaper, largest-screen pick
CustomTheme/LiquidGlass.qml + shaders/   glass (shader with prebuilt .qsb)
shared/icons/             SVG icons
install.sh                installer
```

If you change `liquidglass.frag`, rebuild it:
`qsb --qt6 -o CustomTheme/shaders/liquidglass.frag.qsb CustomTheme/shaders/liquidglass.frag`.

## Limitations

- The GPU panel supports NVIDIA cards only. On AMD and Intel it stays empty.
- CPU temperature: AMD (`k10temp`) and Intel (`coretemp`).
- The deck shows NVMe drives only.
