# statsdeck

Panel sprzętowy na drugi monitor dla Hyprlanda, napisany w [Quickshell](https://quickshell.org).
Zajmuje górną część ekranu. Składa się z kilku szklanych płyt, które załamują tapetę pod spodem.

![statsdeck](docs/deck.png)

## Co pokazuje

| Część | Zawartość |
|---|---|
| Nagłówek | host, kernel, przełącznik AFK, zegar z datą, uptime, bateria słuchawek |
| CPU | wskaźnik temperatury Tctl, obciążenie, CCD, średnie i szczytowe taktowanie, load average, wykres 3D obciążenia wątków z ostatnich 40 s, pasek taktowania każdego wątku |
| GPU | temperatura rdzenia, obciążenie, animowany wentylator 3D, moc, VRAM, NVENC/NVDEC, zegary, P-state, PCIe, wykres obciążenia i mocy z 2 min |
| Pamięć | RAM użyty / cache / wolny, zram/swap |
| Dyski | każdy dysk NVMe: model, temperatura, punkt montowania, zajętość, odczyt i zapis na żywo |
| Sieć | interfejs i adres, prędkość pobierania i wysyłania z wykresem, transfer z dziś i z bieżącego miesiąca (vnstat) |
| Procesy | liczba zadań i wątków, 6 procesów z największym użyciem CPU, z RAM-em |

<p>
  <img src="docs/cpu.png" width="49%">
  <img src="docs/gpu.png" width="49%">
</p>

![pamięć, dyski, sieć, procesy](docs/system.png)

### Przełącznik AFK

![przełącznik AFK](docs/header-afk.png)

Gdy przełącznik jest włączony, komputer nie przyciemnia ekranu, nie blokuje go, nie wygasza monitorów i nie usypia się.
Przełącznik używa tej samej blokady logind co komenda w terminalu:

```sh
systemd-inhibit --what=idle:sleep --why="AFK (panel)" sleep infinity
```

hypridle i inne demony bezczynności respektują tę blokadę.

- Kliknięcie włącza blokadę bez limitu. Drugie kliknięcie ją wyłącza.
- Strzałka obok otwiera wybór czasu: 30 min, 1 h, 2 h, 4 h albo bez limitu.
- Stan pochodzi z systemu, nie z panelu. Panel widzi też blokadę uruchomioną w terminalu i może ją wyłączyć.
- Blokada działa dalej po restarcie panelu. Blokada na czas kończy się sama.

## Skąd są dane

Odczyt działa tylko wtedy, gdy panel jest widoczny. Co 2 s panel czyta pliki z `/proc` i `/sys` przez `FileView`, bez uruchamiania procesów.

| Dane | Źródło | Co ile |
|---|---|---|
| obciążenie CPU i wątków, przełączenia kontekstu | `/proc/stat` | 2 s |
| taktowanie, model CPU | `/proc/cpuinfo` | 2 s |
| pamięć, swap | `/proc/meminfo` | 2 s |
| load, liczba wątków, uptime | `/proc/loadavg`, `/proc/uptime` | 2 s |
| ruch sieciowy | `/proc/net/dev` | 2 s |
| odczyt i zapis dysków | `/proc/diskstats` | 2 s |
| temperatury | `/sys/class/hwmon` (`k10temp` Tctl/Tccd1, `coretemp` Package) i hwmon dysków NVMe | 2 s |
| GPU | `nvidia-smi -lms 2000`, jeden długo działający proces | 2 s |
| procesy | `top -b -d 2`, jeden długo działający proces | 2 s |
| wykrywanie czujników i dysków, `df`, interfejs i IP, vnstat, governor i EPP | skrypt `sh` | 60 s |
| bateria słuchawek | `headsetcontrol -b -o json` | 60 s |

`nvidia-smi` i `top` działają przez `setpriv --pdeathsig TERM`, więc kończą się razem z panelem.
Animacje działają w 24 fps i wyłączają się, gdy w GNOME animacje są wyłączone (`org.gnome.desktop.interface enable-animations`).

## Instalacja

```sh
git clone git@github.com:OppaiHacker/statsdeck.git ~/.local/share/statsdeck && ~/.local/share/statsdeck/install.sh
```

Gdy repo jest prywatne, klonowanie wymaga klucza SSH z dostępem do repo. Gdy repo jest publiczne, działa też adres `https://github.com/OppaiHacker/statsdeck`.

Instalator wykonuje te kroki:

1. Sprawdza zależności i ostrzega o brakujących.
2. Linkuje repo do `~/.config/quickshell/statsdeck`.
3. Tworzy `~/.config/statsdeck/config.json` i pyta, na którym monitorze ma być panel.
4. Instaluje i uruchamia usługę użytkownika `statsdeck.service`, powiązaną z `graphical-session.target`.

Monitor można podać bez pytania: `install.sh --monitor DP-2`.
Odinstalowanie: `~/.local/share/statsdeck/install.sh --uninstall`. Plik `config.json` zostaje.
Aktualizacja: `git -C ~/.local/share/statsdeck pull && systemctl --user restart statsdeck`.

Ręczne uruchomienie: `qs -c statsdeck`.

### Wymagania

- Hyprland lub inny kompozytor z wlr-layer-shell
- `quickshell` (wersja 0.3 lub nowsza)
- czcionki JetBrainsMono Nerd Font i Fira Sans
- dla części GPU: karta NVIDIA z `nvidia-smi`
- opcjonalnie: `vnstat` dla transferu dziennego i miesięcznego, `headsetcontrol` dla baterii słuchawek, `imagemagick` z `awww` lub `swww` dla szkła z tapetą

Arch:

```sh
pacman -S quickshell ttf-jetbrains-mono-nerd ttf-fira-sans vnstat imagemagick
```

## Konfiguracja

Ustawienia są w pliku `~/.config/statsdeck/config.json`. Panel obserwuje ten plik, więc zmiany działają od razu, bez restartu.
Brakujący klucz dostaje wartość domyślną. Pełny przykład jest w [config.example.json](config.example.json).

| Klucz | Domyślnie | Opis |
|---|---|---|
| `monitor` | `"auto"` | nazwa wyjścia, np. `"DP-2"` (lista: `hyprctl monitors`); `"auto"` = każdy monitor oprócz największego, więc przy jednym monitorze panelu nie ma |
| `layer` | `"top"` | warstwa layer-shell: `background`, `bottom`, `top`, `overlay` |
| `exclusive` | `true` | rezerwuje miejsce, żeby okna nie wchodziły pod panel |
| `margin` | `12` | odstęp od krawędzi ekranu (px) |
| `gap` | `10` | odstęp między płytami (px) |
| `headerHeight` | `50` | wysokość nagłówka |
| `rowHeight` | `318` | wysokość płyt CPU i GPU |
| `systemHeight` | `240` | wysokość dolnej płyty: pamięć, dyski, sieć, procesy |
| `locale` | `"pl_PL"` | język daty i nazw miesięcy |
| `colorsFile` | `"~/.config/ml4w/colors/colors.json"` | płaski JSON z kolorami Material (matugen); obserwowany, więc zmiana tapety zmienia kolory |
| `wallpaper` | `""` | obraz za szkłem; pusty = bieżąca tapeta z `awww query` / `swww query` |
| `palette` | Miku | kolory przypięte ponad `colorsFile`, np. `{"primary": "#39c5bb"}`; `{}` = tylko kolory z pliku |

Całkowita wysokość panelu to `margin + headerHeight + gap + rowHeight + gap + systemHeight`. Szerokość jest zawsze równa szerokości monitora.

Ponowne wczytanie kolorów i tapety, np. po zmianie tapety z poziomu skryptu:

```sh
qs -c statsdeck ipc call statsdeck reload
```

## Układ plików

```
shell.qml                 wejście: ShellRoot ze StatsWindow i IPC
StatsApp/Stats.qml        wszystkie odczyty i historia (singleton)
StatsApp/StatsWindow.qml  okno i układ płyt
StatsApp/AfkSwitch.qml    przełącznik AFK
StatsApp/*.qml            Gauge, CoreScape (3D wątki), Fan3D, Spark, Meter, Island...
CustomTheme/Config.qml    wczytywanie config.json
CustomTheme/Theme.qml     kolory, tapeta, wybór największego ekranu
CustomTheme/LiquidGlass.qml + shaders/   szkło (shader z gotowym .qsb)
shared/icons/             ikony SVG
install.sh                instalator
```

Jeśli zmienisz `liquidglass.frag`, skompiluj go ponownie:
`qsb --qt6 -o CustomTheme/shaders/liquidglass.frag.qsb CustomTheme/shaders/liquidglass.frag`.

## Ograniczenia

- Część GPU obsługuje tylko karty NVIDIA. Na AMD i Intelu jest pusta.
- Temperatura CPU: AMD (`k10temp`) i Intel (`coretemp`).
- Panel pokazuje tylko dyski NVMe.
- Teksty interfejsu są po polsku.
