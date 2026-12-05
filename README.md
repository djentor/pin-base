# pin-base
MPF Base Pinball: a Mission Pinball Framework (0.81) starter game for a CobraPin controller,
with a full-screen video backglass driven by Godot (MPF-GMC).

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
Display bench keys (click the window first): `A` / `'` slings, `Space` launch button,
`Z` / `/` flipper buttons, `Esc` quits. Set `fullscreen=true` in `gmc.cfg` for the backbox.

## Layout
- `config/config.yaml`: OPP platform + COM ports, switches, coils, flippers, slings, scoring
- `machine_code/charge_launcher.py`: hold-to-charge ball launcher (power by hold time)
- `modes/attract`, `modes/base`: attract mode (bench screen) and base game mode
- `project.godot`, `gmc.cfg`: Godot display project (1920x1080 backglass)
- `slides/`: display slides (`attract` = bench score, `base` = in-game score)
- `scenes/`: reusable display pieces (launch power meter, score pop)

## Bench state
- Flippers (dual-wound, J6 Bank A) and slings (autofire, 10 points each) run without a game.
- Launch button: hold to charge (10–15 ms, ramps every 2 s), release to fire; auto-fires at
  full power after 6 s. Tune in `config.yaml` under `c_auto_launch`.
- No start button or trough yet, so sling points go to a bench score (`bench_score`).

Docs: https://missionpinball.org/latest/hardware/opp/cobrapin/ ·
https://missionpinball.org/latest/gmc/
