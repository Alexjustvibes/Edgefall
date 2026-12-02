# The Bender

*EDGEFALL's third fighter (added 2026-12-01). Design source: `design/bender-source-doc.md` (Alex's elemental arena-brawler concept), adapted to EDGEFALL's drag compass, 3 stocks and ring-outs.*

One fighter, four elements: **STONE**, **RIME** (water/ice), **CINDER** (fire) and **GUST** (wind). The left hand throws the normals; the right "focus" hand, ringed by four element orbs, casts the specials. The orb of the element in use lights up.

**The drag picks the curve:** tap = straight shot · ↑ = upcurve · ↓ = downcurve · ← → = sidecurve (or a sideways move).

## Controls (same as every fighter)
| | Keyboard + mouse | Controller |
|---|---|---|
| Normal | hold **left click**, drag (or not), release | hold **RT**, flick the right stick (or not), release |
| Special | hold **right click**, drag, release | hold **LT**, flick, release |
| Air versions | the same, while airborne | the same, while airborne |
| Jump / double jump | Space | A |

In the table below, **Input** gives the drag direction: "tap" = no drag, then ↑ ↓ ← →. "Knockback" is `base + growth × damage%` in m/s.

## Moveset
| Move | Input | Element | What it does | Dmg | Knockback (base / growth) |
|---|---|---|---|---|---|
| **RIME DART** | Normal, tap (ground) | Rime | Fast light ice shot along your aim (32 m/s, ~12 m). **Ramp:** each dart chained within 0.9 s comes out 10% faster and flies 10% faster, up to 3 stacks (cycle 0.31 → 0.23 s). | 3% | 4.0 / 0.05, along its flight |
| **CINDER ARC** | Normal ↑ (ground **and** air) | Cinder | **Upcurve:** fired along your aim, bends sharply upward. Anti-air; sends them **straight up**. Scorches. | 6% | 6.5 / 0.11, straight up |
| **RIME ROOT** | Normal ↓ (ground) | Rime | **Downcurve:** a lobbed ice shot (aim higher to throw farther). Grounded foe: **rooted 0.6 s** (no knockback). Airborne foe: **spiked**. Leaves a 3 s **ice patch** where it lands. | 5% | 5.0 / 0.10 (spike) |
| **GUST PALM ← →** | Normal ← / → (ground) | Gust | Fast, wide swat (2.7 m, 70° cone) that bats them toward the drag side. Slings your own QUARRY SHOT. | 4% | 6.0 / 0.10, sideways |
| **GUST RING** | Normal, tap (air) | Gust | A ring of wind all around you (hits behind too). | 5% | 5.0 / 0.09, out and up |
| **QUARRY DROP** | Normal ↓ (air) | Stone | **Stone downcurve:** a stone dropped down and ahead. Spikes an airborne foe; **roots** a grounded one for 0.5 s. | 9% | 5.0 / 0.13 (spike) |
| **SLEET FAN ← →** | Normal ← / → (air) | Rime | Three ice shards fanned 9° apart (~7 m), knocking toward the drag side. Up to 3 hits. | 3% each (9%) | 5.0 / 0.09, sideways |
| **QUARRY SHOT** | Special, tap (ground **and** air) | Stone | A heavy, slow stone (13 m/s, slight drop, ~17 m). **STONESKIN** while you wind up. | 12% | 8.0 / 0.17, along its flight |
| **GALE HOP** | Special ↑ (ground **and** air) | Gust | **Recovery.** A high jump on a column of wind (20 m/s up ≈ 6.6 m, plus 5 m/s forward drift). Once per trip into the air (a ground hop counts). From the ground, a 2.2 m ring of wind pushes close foes away. | 4% (ring) | 7.0 / 0.06, away |
| **QUARRY PILLAR** | Special ↓ (ground) | Stone | A stone pillar erupts **where your crosshair meets your floor** (2–9 m out; level aim = 9 m) after a visible 0.3 s warning ring. Launches straight up. Fizzles past the edge. **STONESKIN** while you wind up. | 11% | 9.0 / 0.15, straight up |
| **CINDER CURVE ← →** | Special ← / → (ground) | Cinder | **Sidecurve:** leaves 24° to the far side and bends back across your crosshair ~7 m out (goes around things, fools straight-line dodges). Scorches. | 9% | 6.5 / 0.13, along its flight |
| **QUARRY SLAM** | Special ↓ (air) | Stone | **Downdash.** Dive at 26 m/s. Land on someone: **spike** them, and you hang at the impact for 0.3 s before falling. Hit the floor: a 2.6 m **shockwave** throws nearby foes up and away (6%). Like any dive, suicidal off the stage. | 9% (spike) / 6% (shockwave) | 6.0 / 0.14 · 7.0 / 0.10 |
| **EMBER DASH ← →** | Special ← / → (air) | Cinder | A fiery dash to the drag side, **slanted 35° forward** (17 m/s for 0.22 s, no gravity), so it carries you home while you face the stage. Hits anyone you pass through. Once per trip into the air. | 6% | 6.5 / 0.11, sideways |

## Element rules
| Rule | Element | Effect |
|---|---|---|
| **SCORCH / SEAR** | Cinder | Every cinder hit scorches the target for 5 s. A cinder hit on a scorched target deals **+3%**. |
| **RAMP** | Rime | RIME DART stacks (see above). The HUD shows `RIME ▮▮▯`. |
| **ICE PATCH** | Rime | A target standing on it **slides** (friction ×0.2, ground accel ×0.4) and takes **+20% knockback** from *any* hit. |
| **ROOT** | Rime / Stone downcurves | Grounded targets can't walk for 0.5–0.6 s. **Roots never block attacks.** Broken by jumping, by any hit, or by leaving the ground. The HUD shows `ROOTED · jump to break`. |
| **STONESKIN** | Stone | While winding up (and during) QUARRY SHOT and QUARRY PILLAR: **half knockback** taken. Damage is unchanged. |
| **GUST vs AIR** | Gust | Gust moves deal **+30% knockback** to airborne targets. |
| **SLINGSTONE** | Gust + Stone | A gust melee (GUST PALM / GUST RING) catches your own in-flight QUARRY SHOTs up to 8 m ahead (30° cone) and flings them along your aim at 28 m/s for **+3%**. |
| **Air control** | Gust | Air acceleration 26 (everyone else 22). |

What I left out of the source doc, and why: elemental walls (EDGEFALL has no wall/terrain system yet and they'd add obstruction), elimination specials (3-stock 1v1 snowballing), and team interactions (1v1 game). There are no hitscan moves and nothing obstructs the screen; the short roots are the only "stun".

## Recovery
In order: **double jump → GALE HOP**, with **EMBER DASH** for horizontal distance (save it for the last stretch). `tests/bender_test.gd` gets him back from 6 m out / 3 m under the lip, 12 m out / 1 m under, and 9 m out / 4.5 m under while flying away (jumps already spent in all three).

## Bot behaviour (`scripts/bot.gd`, kit mode)
`bot.set_fighter("bender")` (or launch with `-- --bot-fighter bender`) makes the bot play the Bender. The hammer bot is unchanged. The kit-mode bot uses the same telegraph (`TELL`), turn rate, speeds and spell-reading as the aware hammer bot:
- **Spacing:** keeps 3.5–7.5 m. Closes in when far (sprints when very far), backs off when crowded (never off the edge), strafes in between, and steers away from the edge.
- **At range:** RIME DART bursts of 3 (so the ramp kicks in), CINDER CURVE at 5–8.5 m, RIME ROOT lobbed onto grounded foes (it solves the lob angle), QUARRY SHOT (lob-corrected; preferred above 100%).
- **Combos:** a rooted foe within 2–9 m gets a QUARRY PILLAR under its feet.
- **Up close:** GUST PALM toward the foe's nearest edge, or GALE HOP's push-ring when crowded. **Anti-air:** CINDER ARC. **In the air:** GUST RING up close, QUARRY DROP onto foes below, CINDER ARC above, SLEET FAN otherwise.
- **Recovery:** double jump, GALE HOP below lip height, EMBER DASH for the last stretch (or first, if it's more than 7 m out).
- **Rooted:** waits 0.25 s, then jumps out. The hammer bot does this too (only ever triggered by a Bender).

Kit mode also plays the **Wizard** (missiles, water, thunder, tome, fireball, grab and throw, float and BLAST-OFF recovery), so the sim can run fighter-vs-fighter matches.

## Balance (`tests/balance_sim.gd`, seeds 101–808)
**Auto-player vs the same bot (8 matches each):**
| | Wins | Avg match | Stocks left | Hits landed | Hits taken |
|---|---|---|---|---|---|
| Hammer | 8/8 | 61 s | 2.8 | 38 | 3 |
| Wizard | 8/8 | 68 s | 3.0 | 35 | 0 |
| **Bender** | **8/8** | **103 s** | **3.0** | **57** | **3** |

**Head-to-head, bot.gd on both sides (8 seeds × both starting sides = 16 matches, from the first fighter's view):**
| | Wins | Losses | Timeouts | Avg match | Stocks left |
|---|---|---|---|---|---|
| Bender vs Hammer | 16 | 0 | 0 | 128 s | 2.0 vs 0.0 |
| Bender vs Wizard | 6 | 10 | 0 | 159 s | 0.5 vs 0.7 |
| Wizard vs Hammer *(control)* | 16 | 0 | 0 | 94 s | 2.4 vs 0.0 |

**Reading it:** the prototype hammer bot is a melee bot and loses to *any* zoner bot (see the control row), so the Hammer rows measure that bot's brain, not the Hammer. Bender vs Wizard is the meaningful comparison: close matches, with the Wizard slightly ahead. Against the shared bot, the Bender wins as reliably as the others but takes longer, since his damage comes in small pieces and his KO moves are slow and dodgeable. **Tuning history:** one step. In bot-vs-bot he survived to ~165% while the Wizard died at ~130%, so he was losing on finishing power, not durability. QUARRY SHOT growth went 0.15 → 0.17 and CINDER CURVE 8 → 9% (growth 0.12 → 0.13), which moved Bender vs Wizard from 4/16 to 6/16. Nothing else about any fighter changed. The human playtest is the real verdict.
