# CUBE GUY

*EDGEFALL's sixth fighter (added 2026-12-03). Internal id `cube`, HUD name `CUBE`.*

A blocky builder-brawler. His left fist punches; his right hand works the **CHIPPER**, a stubby one-sided stone
wedge on a short handle, and does the building. He places solid cubes for cover and footing, burrows under the
floor line, leaps high, and finishes with the **CUBE DROP**: he curls into one big block and slams down.
Middleweight, good damage per hit, a little less reach than the hammer. No stuns anywhere.

**Looks (original, flat-shaded boxes only):** mustard-yellow torso and arms (`#e2a93b`), a square stone-grey
head (`#aab3bd`) with a dark pixel-grid face (two square eyes, a short mouth, `#1d1d2b`), moss-green legs (`#3e6e45`).
(The first draft was teal / tan / indigo; changed because that read too close to a well-known blocky game hero.)
His blocks are clay orange (`#c98a52`). First person: square mustard sleeves, stone-grey block fists, a glowing knuckle
face, and the CHIPPER (right). Third person: the box body with the CHIPPER in hand; during CUBE DROP he becomes
one big block, and while burrowing he dips under the floor line. Shockwaves and dig bursts are cube-shaped.

## Controls (same as every fighter)
| | Keyboard + mouse | Controller |
|---|---|---|
| Normal | hold **left click**, drag (or not), release | hold **RT**, flick the right stick (or not), release |
| Special | hold **right click**, drag, release | hold **LT**, flick, release |
| Air versions | the same, while airborne | the same, while airborne |
| Jump / double jump | Space | A |

**Movement stats:** walk 7.8 m/s, sprint 11.8 (hammer 8 / 12), air acceleration 21 (hammer 22). Knockback taken ×1.0.

**Input** = drag direction: "tap" = no drag, then ↑ ↓ ← →. Knockback = `base + growth × damage%` (m/s).
Timings are windup / active / recover in seconds.

### Ground normals
| Move | Input | What it does | Dmg | KB base / growth | Timings |
|---|---|---|---|---|---|
| BLOCK PUNCH | tap | quick straight punch, reach 2.3 m | 4% | 4.5 / 0.07 | 0.06 / 0.08 / 0.14 |
| BRICK UPPERCUT | ↑ | rising square fist, hits right above/next to you (anti-air) | 8% | 6.5 / 0.13 | 0.09 / 0.08 / 0.20 |
| DIG STRIKE | ↓ | overhead CHIPPER blow into the floor ahead, pops them up and away, reach 2.4 m | 11% | 6.5 / 0.16 | 0.12 / 0.06 / 0.24 |
| CHIP SWING ← / → | ← / → | sideways CHIPPER swing toward the drag side, reach 2.5 m, 70° cone; breaks a block in one hit; cracks a BARRIER (below) | 12% | 7.5 / 0.24 | 0.08 / 0.08 / 0.22 |

### Air normals
| Move | Input | What it does | Dmg | KB | Timings |
|---|---|---|---|---|---|
| BLOCK PUNCH | tap | air punch, 2.3 m cone | 5% | 5.0 / 0.09 | 0.06 / 0.08 / 0.14 |
| CUBE HEADER | ↑ | head-first bump, pops them up | 7% | 6.0 / 0.12 | 0.08 / 0.08 / 0.18 |
| BRICK STOMP | ↓ | both block feet down, spikes an airborne foe | 9% | 5.0 / 0.13 | 0.10 / 0.08 / 0.20 |
| CHIP SWING ← / → | ← / → | air CHIPPER swing, 2.4 m; breaks blocks, cracks a BARRIER | 8% | 6.5 / 0.13 | 0.10 / 0.08 / 0.20 |

### Specials
| Move | Input | What it does | Timings |
|---|---|---|---|
| SLAB DOWN | tap (ground) | one solid 1.5 m cube, centre 1.8 m in front, standing on the floor (past the edge: level with your feet, a ledge/bridge) | 0.10 / 0.05 / 0.22 |
| SLAB DOWN | tap (air) | a stepping stone right under your feet; once until you stand on real ground again | same |
| STAIR RAISE ← / → | ← / → (ground) | three cubes slanted 45° toward the drag side, first one 2 m out, each next 1.5 m further and 1.5 m higher (top step 4.5 m) | 0.16 / 0.05 / 0.30 |
| BOUNCE LEAP | ↑ (ground or air) | a big jump: 21 m/s up, 4 m/s forward, rises ~7.3 m (hammer UPDRAFT 6.0 m); once per trip into the air (a ground leap counts) | 0.10 / 0.06 / 0.24 |
| BURROW DASH | ↓ (ground) | dips under the floor line and shoots forward 16 m/s for 0.30 s (~5 m); attacks pass over him while under (0.30 s); stops at the stage edge instead of going off; pops out (6 m/s up) with a dig burst: **13%**, 8.0 / 0.24, radius 2.2 m, up and away | 0.10 / 0.30 / 0.18 |
| BURROW DASH ← / → | ← / → (air) | short air dash to the drag side, slanted 35° forward and 3 m/s down, 17 m/s for 0.24 s; once per trip; ends with a small burst: **7%**, 6.5 / 0.12, radius 1.6 m | 0.08 / 0.24 / 0.24 |
| **CUBE DROP** | ↓ (air) | signature heavy: slow start, he curls into a cube and slams straight down at 30 m/s. Landing on someone = spike **14%**, 7.0 / 0.17. Hitting the floor = a cube-shaped shockwave **12%**, 8.0 / 0.18, radius 3.2 m, up and away | 0.26 / 0.10 / 0.42 |

## Block rules (exact; numbers in `Kit.CUBE_*`)
- Every block is a solid 1.5 m cube (`Phys.Plat` with `cube = true`): fighters stand on it and are pushed out of its sides by the normal physics; spells stop on it (cover).
- At most **3** blocks per CUBE GUY; placing a 4th removes his oldest. Each lasts **6.0 s**.
- **0.8 s** cooldown between placements. A placement that places nothing costs nothing.
- Never placed overlapping a fighter (him or the foe) or anything solid; that block is skipped. Blocks never move, so they can't crush anyone. A fighter found inside a block is pushed out next tick.
- A block soaks **14** damage % of hits (melee in reach, spells it stops); a CHIP SWING breaks it outright.
- A new match clears every block. The bot (any fighter) walking into a block hops onto it instead of pushing at it.

## CHIP SWING vs a BARRIER
When a CHIP SWING (ground or air) hits a MASTER CAPTAIN GUY whose BARRIER has charge, the hit is **not soaked**
and gets **no BARRIER knockback cut**; instead it drains **×2 its damage** from the BARRIER (`Kit.CUBE_CHIP_BARRIER`).
The ×0.95 armor still applies. Every other hit on a CAPTAIN uses the old rules. (Without this he couldn't KO a
CAPTAIN at all in the sim: 0/16, 14-16 timeouts.)

## Recovery
`Kit.cube_recovery` (shared by the bot and the balance sim):
1. Falling more than 2 m below the lip while still clear of the stage's side → **BOUNCE LEAP** first (the air BURROW DASH slants down, so dashing in from deep below ends under the stage).
2. More than 2 m out → air **BURROW DASH** toward home (waits for the top of a BOUNCE LEAP).
3. Falling below lip height → double jump.
4. Then a **SLAB DOWN** stepping stone under his feet (only with room beside the stage); standing on it gives the jump, leap and dash back.
5. Then BOUNCE LEAP if still unused.
Tested from 6 m out / 3 m below, 12 m out / 1 m below, 9 m out / 4.5 m below flying away: all make it back.

## Bot behaviour (bot.gd kit mode)
Favourite range 1.0-2.2 m. Up close: CHIP SWING toward the edge (60%), DIG STRIKE, BLOCK PUNCH; BRICK UPPERCUT
anti-air. Mid range (3.4-6.2 m): BURROW DASH under them when it ends on the stage. 3.5-7 m: BOUNCE LEAP at them,
then a CUBE DROP when above within 2.6 m (onto an airborne foe, or the shockwave beside a grounded one). Vs anyone
with shots: zig-zag sprint approach, and SLAB DOWN cover from 6 m+. Meets recovering foes at the ledge. Recovery as above.

## Balance (8 seeds × both sides = 16 bot-vs-bot matches; auto-player vs the bot: 8)
| Row | Result |
|---|---|
| CUBE auto-player vs the bot | 7/8 (1 timeout), 86 s |
| CUBE vs HAMMER | 16/16 |
| CUBE vs WIZARD | 10/16 (5 losses, 1 timeout) |
| CUBE vs BENDER | 11/16 (3 losses, 2 timeouts) |
| CUBE vs SPIDER-GUY | 7/16 (0 losses, 9 timeouts) |
| CUBE vs CAPTAIN | 6/16 (1 loss, 9 timeouts) |

### Tuning history (CUBE only)
- First version: 0/16 vs WIZARD, BENDER, SPIDER-GUY and CAPTAIN. He survived to 200%+ but landed a third of the hits.
- Bot: favourite range 1.6-3.6 → 1.0-2.2 m (he strafed outside his own reach), zig-zag approach vs anyone with shots, CUBE DROP trigger 1.3 → 2.6 m, BURROW DASH used more (3.4-6.2 m, 75%).
- CHIP SWING 10% 7.0/0.16, windup 0.12 → 12% 7.5/0.24, windup 0.08, cone 60 → 70°. DIG STRIKE 9% 6.0/0.12 → 11% 6.5/0.16.
- BURROW DASH exit burst 10% 7.5/0.15 r1.8 → 13% 8.0/0.24 r2.2; ground BURROW DASH recover 0.26 → 0.18 s. CUBE DROP shockwave growth 0.14 → 0.18.
- CHIP SWING cracks a BARRIER (CAPTAIN row 0 → 6/16).
- Recovery: BOUNCE LEAP first when deep below the lip, and no dash during a leap's climb (the dash-first plan ended under the stage).

## Left out
- No mining of the stage itself, no inventory or crafting; blocks are only his own placed cubes.
- No thrown blocks or ranged attack (his range game is cover + BURROW DASH).
- Nobody has played him yet; balance is bot-vs-bot only. The SPIDER-GUY and CAPTAIN rows still time out often.
