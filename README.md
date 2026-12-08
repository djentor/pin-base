# IT
An IT-themed pinball game built on Mission Pinball Framework (0.81) for a CobraPin controller,
with a full-screen video backglass driven by Godot (MPF-GMC). Repo: `pin-base`.

## Requirements
- **Python 3.10 – 3.14** (this project uses 3.13). Python 3.15 is *not* supported: Pillow has
  no prebuilt wheel for it, so `pip install mpf` fails trying to build Pillow from source.
- CobraPin board (OPP gen2 firmware), connected over USB.
- **Godot 4.5+** (standard build; developed on 4.7.2) for the display. The MPF-GMC 1.0.1
  plugin is vendored in `addons/mpf-gmc`.

## Setup (Windows / PowerShell)
```powershell
py -3.13 -m venv .venv
.\.venv\Scripts\python.exe -m pip install --upgrade pip
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\.venv\Scripts\Activate.ps1      # then `mpf` is on PATH
mpf --version
```
Install Godot from https://godotengine.org (this PC: `C:\Users\amp\Tools\Godot`). Open this
folder in Godot once so it imports the project.

## Running
Start the display first, then MPF (MPF connects to the display on port 5050):
```powershell
& "C:\Users\amp\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe" --path .   # display
mpf game            # real CobraPin hardware + display
mpf game -x         # virtual hardware + display
mpf game -b         # real hardware, no display
mpf monitor         # switch/coil/light monitor GUI (run in another terminal)
```
Or run `.\tools\run_it.ps1` (add `-Virtual` for no hardware). It starts the display, waits for it,
then starts MPF; closing the MPF window closes the display. The "IT Pinball" desktop shortcut
runs it.

Display bench keys (click the window first): `A` / `'` slings, `Space` launch button
(starts a game in attract), `Z` / `/` flipper buttons, `D` drain (ends the current ball),
`Esc` quits. Set `fullscreen=true` in `gmc.cfg` for the backbox.

## Layout
- `config/config.yaml`: OPP platform + COM ports, switches, coils, flippers, slings, scoring
- `machine_code/charge_launcher.py`: launch button. Starts a game from attract, then is a
  hold-to-charge ball launcher (power by hold time)
- `modes/attract`, `modes/base`: attract mode (bench screen) and base game mode (scoring)
- `modes/ss_georgie`: game-start mode (each player's first ball): launch, Hi Georgie, PW Teeth
- `project.godot`, `gmc.cfg`: Godot display project (1920x1080 backglass)
- `slides/`: display slides (`attract` = trailer video, `main` = in-game screen from the
  Figma "IT Pinball UI" file)
- `widgets/callout.tscn`: centre pop-up text (tokens `title`, `subtitle`)
- `scenes/ui/`: main-screen pieces (balloon ball tracker, blood power meter, score banner, font loader)
- `assets/ui/`: images exported from Figma; `fonts/`: the game's .ttf/.otf files
- `videos/`: background clips as Ogg Theora `.ogv` (Godot can't play .mp4/.mov). Convert with
  `.\tools\convert_videos.ps1 -Source <folder>` (needs ffmpeg: `winget install Gyan.FFmpeg`).
  `trailer` loops in attract. SS Georgie flow on the main screen:
  1. Ball ready: `boat_start` loops, "SS GEORGIE" top left, LAUNCH BALL / Hit the boat to stop it,
     power meter.
  2. Launched: LAUNCH BALL and the power meter fade out; the subtitle stays.
  3. First playfield hit (any switch tagged `playfield_hit`; never tag the moving boat drop
     target): `hi_georgie`, GET THE BOAT / Hit the sewer targets.
  4. After 1:28, or if the ball drains: `pw_teeth` plays once, full screen over everything.
  5. Then normal play: no mode text or callouts, still image background.

Preview the main screen without MPF. B ball ready, hold/release Space to charge and launch,
H first hit (Hi Georgie), G Georgie over (PW Teeth), D drain, S score, 1-4 players, N next player:
```powershell
& "C:\Users\amp\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe" --path . res://scenes/ui/main_preview.tscn
```

## Bench state
- Flippers (dual-wound, J6 Bank A) and slings (autofire, 10 points each) run without a game.
- Launch button: press in attract to start a game. In a game, hold to charge (10–15 ms, ramps
  every 2 s), release to fire; auto-fires at full power after 6 s. Tune in `config.yaml` under
  `c_auto_launch`.
- No trough yet: `machine: min_balls: 0` lets a game start with no balls counted, and a ball
  never drains on its own: press `D` on the display to end the ball.

Docs: https://missionpinball.org/latest/hardware/opp/cobrapin/ ·
https://missionpinball.org/latest/gmc/
