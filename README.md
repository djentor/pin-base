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
`S` sewer shot (no switch yet), `Esc` quits. Set `fullscreen=true` in `gmc.cfg` for the backbox.

## Layout
- `config/config.yaml`: OPP platform + COM ports, switches, coils, flippers, slings, scoring
- `machine_code/charge_launcher.py`: launch button. Starts a game from attract, then is a
  hold-to-charge ball launcher (power by hold time)
- `modes/attract`, `modes/base`: attract mode (bench screen) and base game mode (scoring)
- `modes/game_over`: end of game. Holds the game open so the last drain clip plays out, then
  shows GAME OVER (`slides/game_over.tscn`, final scores) for 3 s, then starts the high score check
- `modes/high_score`: top 5 scores (a score must beat 5th place and be above 0) (MPF's built-in mode, saved in `data/high_scores.yaml`).
  A top 5 score at game end opens initials entry (`slides/high_score.tscn`): flippers move,
  launch button picks (it never fires the coil there), DEL / END. 60 s to finish or the score
  isn't saved; END with no letters uses a random Losers Club name
- `modes/ss_georgie`: game-start mode (each player's first ball): launch, Hi Georgie, PW Teeth
- `project.godot`, `gmc.cfg`: Godot display project (1920x1080 backglass)
- `slides/`: display slides from the Figma "IT Pinball UI" file: `attract` = trailer video with
  the LOSERS CLUB top 5 high scores (slide in from the bottom, replay every 20 s) and a
  flashing PRESS START; `main` = in-game screen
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
  4. All three sewer drop targets down: they stay down and a 10 s hurry-up starts: HIT SEWER
     with a countdown under it (each number fades out, the next scales in). Sewer shot in time:
     SS GEORGIE JACKPOT / Bonus / 1,000,000 for 3 s (1,000,000 points), then SS Georgie ends,
     no PW Teeth. (Later: starts the underground sewer mode on the lower playfield.)
  5. After 1:28, if the hurry-up runs out, or if the ball drains: `pw_teeth` plays once, full
     screen over everything.
  6. Then normal play: no mode text or callouts, still image background.

  Music: during a game, `Music/music_track_1`, `_2`, … (.mp3/.ogg/.wav) play in number order and
  loop back to track 1 (`scenes/ui/music_player.gd` on the main slide). The music ducks 18 dB
  while any background or drain video plays, and comes back up when it stops. Kept local, like
  the videos.

  Ball drain: a random `drain_*.ogv` clip plays once, full screen (any file named `drain_…` is
  picked up; never the same one twice in a row). Exceptions: during Hi Georgie it's `pw_teeth`,
  and a playing `pw_teeth` isn't interrupted.

Preview the attract screen without MPF (fake scores; R replays the slide-in, N new scores):
```powershell
& "C:\Users\amp\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe" --path . res://scenes/ui/attract_preview.tscn
```

Preview initials entry without MPF (Z / `/` move, Space picks):
```powershell
& "C:\Users\amp\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe" --path . res://scenes/ui/high_score_preview.tscn
```

Preview the main screen without MPF. B ball ready, hold/release Space to charge and launch,
H first hit (Hi Georgie), G Georgie over (PW Teeth), D drain, S score, 1-4 players, N next player:
```powershell
& "C:\Users\amp\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe" --path . res://scenes/ui/main_preview.tscn
```

## Screen layout rules
Normal practice for every screen (1920x1080):
- **At least 8 px** of empty space between any two lines of text.
- **16–24 px** between lines that belong together (e.g. a player number and its score).
- **24 px or more** between different sections (title, scores, entry area, hints).
- Measure the *drawn* text, not the Label boxes: the drippy fonts, strokes and scaled
  letters draw well outside their boxes.

Check a slide with the measuring tool: it renders each element alone at 1920x1080, prints its
drawn top/bottom and the gap to the next one, and flags anything under 8 px:
```powershell
& "C:\Users\amp\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe" --path . res://tools/measure_slide.tscn -- res://slides/high_score.tscn - AB
```
(`-` = no screenshot, or give a .png path; `AB` = letters to type on the initials screen.)

## Bench state
- Flippers (dual-wound, J6 Bank A) and slings (autofire, 10 points each, max once a second)
  run without a game.
- Upper right flipper: main winding on 0-0-14 (18 ms), fired by the right flipper button. Its
  hold winding shares the right flipper's hold wire, so the right hold driver holds both.
- Launch button: press in attract to start a game. In a game, hold to charge (10–15 ms, full
  after 2 s and stays full), release to fire; auto-fires at full power after 6 s. Tune in `config.yaml` under
  `c_auto_launch`.
- 3-bank drop targets: opto board powered from the 5 V LED output (not 12 V), switches on J2
  pins 1-3 (0-0-27, 0-0-26, 0-0-25) set to `type: NC` (the optos read closed while a target is
  up), reset coil `c_drop_reset`
  on 0-0-15 (Bank B, fuse F2, 26 ms). Resets 1 s after all three are down, at every ball
  start and when MPF starts. During SS Georgie dropped targets stay down (even all three, which
  starts the sewer hurry-up) until SS Georgie ends; the rest of the time a single dropped target resets 0.5 s later, unless all
  three went down within that 0.5 s (one sweeping shot), which counts as a full bank
  (`machine_code/drop_bank_rules.py`). 100 points each, 1,000 for the bank; they count as
  playfield hits.
- No trough yet: `machine: min_balls: 0` lets a game start with no balls counted.
- Drain switch `s_drain` (0-0-11, last pin of the switch connector): ends the current ball, but
  only once that ball has been launched (`modes/drain` arms it 1 s after the launcher fires;
  re-triggers within 1 s are ignored). `D` on the display ends the ball any time.

Docs: https://missionpinball.org/latest/hardware/opp/cobrapin/ ·
https://missionpinball.org/latest/gmc/
