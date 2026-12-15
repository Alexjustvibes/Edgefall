# EDGEFALL

**First-Person Sky-Citadel Platform Fighter** built in Godot 4.7.

Knock your rival off the floating sky-citadel 3 times to claim victory — using a directional drag-compass moveset (left-click normals, right-click specials, distinct aerials) in **VS Bot** or local **2-Player Split-Screen** (Keyboard + Mouse vs. Controller).

## Fighters
- **HAMMER** — Battle-forged Rune Warhammer all-rounder with sweeping heavy arcs, upward recovery, and devastating knockback.
- **WIZARD-RANGER** — Curved Rune Dagger & Spell Tome in the left hand, crystal-tipped Wand in the right: Fireball, Icicles, Arcane Pop, Mana Burst, Mana Shot (with recoil hover), Rippling Fire, Water Stream, Thunder Ball, Homing Magic Missile, Blast-Off recovery, Grasping Hand grab/throw, and mid-air Float.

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
Automated test suites live in `tests/` (`aim_test.gd`, `fight_test.gd`, `float_test.gd`, `grab_test.gd`, `match_test.gd`, `pad_test.gd`, `parity_test.gd`, `sfx_test.gd`, `spells_test.gd`, `versus_test.gd`, `wand_test.gd`, `wizard_test.gd`).
