# EDGEFALL

**First-Person Sky-Citadel Platform Fighter** built in Godot 4.7.

Knock your rival off the floating sky-citadel 3 times to claim victory — using a directional drag-compass moveset (left-click normals, right-click specials, distinct aerials) in **VS Bot** or local **2-Player Split-Screen** (Keyboard + Mouse vs. Controller).

## Fighters
- **HAMMER** — Battle-forged Rune Warhammer all-rounder with sweeping heavy arcs, upward recovery, and devastating knockback.
- **WIZARD-RANGER** — Curved Rune Dagger & Spell Tome in the left hand, crystal-tipped Wand in the right: Fireball, Icicles, Arcane Pop, Mana Burst, Mana Shot (with recoil hover), Rippling Fire, Water Stream, Thunder Ball, Homing Magic Missile, Blast-Off recovery, Grasping Hand grab/throw, and mid-air Float.
- **THE BENDER** — Stone, rime, cinder and gust: four elements, one pair of hands. Curve your shots with the drag.
- **SPIDER-GUY** — A light, quick acrobat with silk lines: snare, reel them in, zip to the ledge. A hunch warns him of hits.
- **MASTER CAPTAIN GUY** — An armored super-soldier: burst carbine, charged arc pistol, grenades, an arc blade. A barrier soaks hits.
- **CUBE GUY** — A blocky builder-brawler: places solid cubes for cover and footing, burrows, and drops like a ton of bricks.
- **RESTLESS GAMBLER** — Three playing cards tucked between the fingers of his left fist, a lucky die pinched in his right: Poker Chips, Card Uppercut, Kickslam, Left/Right Hooks, Slot Machine random buffs (Speed / Strength / Extra Jump / 777 Jackpot), Card Splash recovery, Card Explosion, overhead Roulette Table drop, and escalating 6-chamber Russian Roulette.

Pick your fighter on the title screen (`← / →` or `A / D`), pick the rival bot fighter (`Q / E` or `LB / RB`, including `RANDOM`), and cycle live arena sky themes (`T` or `Y`: **Golden Citadel**, **Astral Night**, **Ember Dusk**).

## Controls
- **Move / Sprint / Jump**: `WASD` · `Shift` · `Space` (double-jump; hold as Wizard to Float)
- **Attack**: Hold **LMB** (normal) or **RMB** (special), drag `↑ ↓ ← →` or release neutral to swing
- **Controller**: Left stick move · Right stick look · `A` jump · `LB` sprint · `RT`/`LT` + right-stick flick to attack
- **Pause / Mute Audio**: `Esc` · `M`

## Building & Testing (Godot 4.7+)
```powershell
# Export Windows build into .\build\EDGEFALL.exe + EDGEFALL.pck
.\build_windows.ps1
```
Automated test suites live in `tests/` (17 suites, one per fighter plus match flow, controller, split screen, audio and a balance sim). Run one headless with:
```powershell
& "<path to>\Godot_v4.7.2-stable_win64_console.exe" --headless --path . -s tests/match_test.gd
```
