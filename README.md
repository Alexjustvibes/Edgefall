# EDGEFALL

**First-Person Sky-Citadel Platform Fighter** built in Godot 4.7.

Knock your rival off the floating sky-citadel 3 times to claim victory — using a directional drag-compass moveset (left-click normals, right-click specials, distinct aerials) in **VS Bot**, local **2-Player Split-Screen** (Keyboard + Mouse vs. Controller), or **1v1 LAN Multiplayer** (Host / Auto-Discovery / Direct IP).

## Interactive Menu & Game Modes
- **VS BOT** — Click any of the 7 fighter cards, pick your Rival Bot (`HAMMER` … `RESTLESS GAMBLER` or `RANDOM`), cycle the Arena Theme (**Golden Citadel**, **Astral Night**, **Ember Dusk**), and click **FIGHT!**.
- **2P SPLIT-SCREEN** — Local 1v1 on one PC (P1 Keyboard + Mouse on top, P2 Controller on bottom); pick fighters for both P1 and P2 directly from the character select grid.
- **LAN MULTIPLAYER** — Built-in 1v1 networking over ENet + UDP LAN auto-discovery (default game port `7777`, discovery port `7778`):
  - **Host a LAN Game**: displays your local LAN IPv4, lets you pick your fighter & arena theme, advertises your lobby automatically on the local network, and starts the match (and instant rematches) once your rival joins.
  - **Join a LAN Game**: auto-scans and lists open EDGEFALL lobbies on your network with one-click **JOIN**, or enter a Host IP (e.g. `192.168.x.x` or `127.0.0.1` to test two windows locally) + Port to direct-connect, pick your fighter, and **READY UP**.
  - **Pause Menu (`Esc`)**: clickable **RESUME**, **AUDIO: ON/MUTED**, and **MAIN MENU** buttons.

## Fighters
- **HAMMER** — Battle-forged Rune Warhammer all-rounder with sweeping heavy arcs, upward recovery, and devastating knockback.
- **WIZARD-RANGER** — Curved Rune Dagger & Spell Tome in the left hand, crystal-tipped Wand in the right: Fireball, Icicles, Arcane Pop, Mana Burst, Mana Shot (with recoil hover), Rippling Fire, Water Stream, Thunder Ball, Homing Magic Missile, Blast-Off recovery, Grasping Hand grab/throw, and mid-air Float.
- **THE BENDER** — Stone, rime, cinder and gust: four elements, one pair of hands. Curve your shots with the drag.
- **SPIDER-GUY** — A light, quick acrobat with silk lines: snare, reel them in, zip to the ledge. A hunch warns him of hits.
- **MASTER CAPTAIN GUY** — An armored super-soldier: burst carbine, charged arc pistol, grenades, an arc blade. A barrier soaks hits.
- **CUBE GUY** — A blocky builder-brawler: places solid cubes for cover and footing, burrows, and drops like a ton of bricks.
- **RESTLESS GAMBLER** — Three playing cards tucked between the fingers of his left fist, a lucky die pinched in his right: Poker Chips, Card Uppercut, Kickslam, Left/Right Hooks, Slot Machine random buffs (Speed / Strength / Extra Jump / 777 Jackpot), Card Splash recovery, Card Explosion, overhead Roulette Table drop, and escalating 6-chamber Russian Roulette.

## Controls
- **Move / Sprint / Jump**: `WASD` · `Shift` · `Space` (double-jump; hold as Wizard to Float)
- **Attack**: Hold **LMB** (normal) or **RMB** (special), drag `↑ ↓ ← →` or release neutral to swing
- **Controller**: Left stick move · Right stick look · `A` jump · `LB` sprint · `RT`/`LT` + right-stick flick to attack
- **Menu Shortcuts**: Mouse click any card/button · `↑ / ↓` switch mode · `← / →` switch fighter · `Q / E` rival bot · `T` arena theme · `Enter` / `A` fight
- **Pause / Mute Audio**: `Esc` · `M`

## Building & Testing (Godot 4.7+)
```powershell
# Export Windows build into .\build\EDGEFALL.exe + EDGEFALL.pck
.\build_windows.ps1

# Export universal macOS build (Apple Silicon + Intel) into .\build\EDGEFALL-macos.zip
.\build_macos.ps1
```
Automated test suites live in `tests/` (18 suites: all 7 fighters, match flow, controller, split screen, 1v1 LAN multiplayer, audio, and a balance sim). Run one headless with:
```powershell
& "<path to>\Godot_v4.7.2-stable_win64_console.exe" --headless --path . -s tests/lan_test.gd
```
