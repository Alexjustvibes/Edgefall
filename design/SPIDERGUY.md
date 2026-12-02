# SPIDER-GUY

*EDGEFALL's fourth fighter (added 2026-12-01). Internal id `spiderguy`.*

A light, quick acrobat with silk lines. His left hand throws silk (SILK SHOT, SNARE NET), his feet do the melee
(kicks), and a compact **silk spinner** on his right wrist fires the specials. He webs and snares you, reels you
in, and kicks you toward the edge; off the stage he zips to the ledge, clings to the wall and swings home.
A passive **HUNCH** warns him a beat before a hit lands, and sidesteps one hit every 4 s.

**Looks (original, simple shapes):** a charcoal suit (`#2a2e35`) with teal accents (`#22c4b0`): teal gloves with
dark knuckle plates, a wrist spinner (small drum + glowing teal nozzle), and in third person a slim charcoal
body, hood, teal belt, teal shoulder stripes and wide teal goggles. Silk is pale off-white; lines are thin
white cylinders. No emblem, no patterned suit.

## Controls (same as every fighter)
| | Keyboard + mouse | Controller |
|---|---|---|
| Normal | hold **left click**, drag (or not), release | hold **RT**, flick the right stick (or not), release |
| Special | hold **right click**, drag, release | hold **LT**, flick, release |
| Air versions | the same, while airborne | the same, while airborne |
| Jump / double jump | Space | A |
| **Wall cling** | in the air, hold **toward** the stage's side wall (W while facing it) | same, with the left stick |
| **Leap off the wall** | Space while clinging | A while clinging |

**Movement stats:** walk 8.6 m/s, sprint 12.6 (everyone else 8 / 12), air acceleration 30 (hammer/wizard 22, Bender 26).
He takes **normal** knockback (×1.00; it was ×1.04 before the balance pass): he is quick, not fragile.

In the table, **Input** is the drag direction: "tap" = no drag, then ↑ ↓ ← →. "Knockback" is `base + growth × damage%` in m/s.
Timings are windup / active / recover in seconds.

## Moveset
| Move | Input | What it does | Dmg | Knockback (base / growth) | Timing |
|---|---|---|---|---|---|
| **SILK SHOT** | Normal, tap (ground) | A quick glob of silk along your aim (30 m/s, ~10 m). **WEBS** them for 1.2 s (see rules). Barely moves them. | 2% | 3.0 / 0.04, along its flight | 0.06 / 0.04 / 0.14 |
| **HANDSPRING KICK** | Normal ↑ (ground) | Flip onto your hands and kick straight up: hits right above / next to you. Anti-air. | 7% | 6.5 / 0.13, up | 0.07 / 0.10 / 0.18 |
| **SNARE NET** | Normal ↓ (ground) | A lobbed net (aim higher to throw farther; 16 m/s, gravity 22). Grounded foe: **ROOTED 0.5 s**, no knockback, webbed 1 s. Airborne foe: knocked down a little, webbed. | 4% | 4.0 / 0.08, down (airborne only) | 0.12 / 0.05 / 0.26 |
| **WHIP KICK ← →** | Normal ← / → (ground) | A wide spinning roundhouse (2.6 m, 70° cone) toward the drag side. His main KO tool. | 7% | 7.5 / 0.16, sideways | 0.06 / 0.08 / 0.20 |
| **CORKSCREW KICK** | Normal, tap (air) | A spinning kick all around you (hits behind too). | 5% | 5.0 / 0.09, out and up | 0.07 / 0.10 / 0.16 |
| **FLIP KICK** | Normal ↑ (air) | A backflip kick that pops them upward. | 6% | 6.0 / 0.12, up | 0.07 / 0.08 / 0.18 |
| **DIVE KICK** | Normal ↓ (air) | Dive down-and-forward (12 m/s ahead, 18 m/s down) kicking whoever you pass. **Spikes** an airborne foe. Risky off the stage. | 8% | 5.0 / 0.13, spike | 0.08 / 0.28 / 0.22 |
| **SCISSOR KICK ← →** | Normal ← / → (air) | A sideways scissor kick (2.6 m, 65° cone) toward the drag side. | 5% | 5.5 / 0.11, sideways | 0.06 / 0.10 / 0.18 |
| **REEL-IN** | Special, tap (ground **and** air) | A fast silk line along your aim (36 m/s, ~12 m). On a hit it **yanks** them toward you in a short hop that lands them ~1.8 m in front of you. The tug's hitstun is only 0.25 s, so they can act before they land: a set-up, not a lock. | 4% | pull: up to 22 m/s, 5 m/s up | 0.14 / 0.06 / 0.22 |
| **TETHER ZIP** | Special ↑ (ground **and** air) | **Recovery / mobility.** A line to a point along your aim, **preferring a ledge or platform top** (rule below); it reels you there at 26 m/s with no gravity. Once per trip into the air (a ground zip counts). | – | – | 0.12 / 0.06 / 0.24 |
| **TRIPLINE** | Special ↓ (ground) | A silk trap strung where your crosshair meets the floor (2–8 m out; level aim = 8 m). Visible ring; arms after 0.35 s; lasts 5 s; one at a time. The first **grounded** foe to step in is **ROOTED 0.6 s** and webbed 1.5 s. Fizzles past the edge; airborne foes pass over it. | 3% | none (root) | 0.16 / 0.06 / 0.30 |
| **LOOP SWING ← →** | Special ← / → (ground **and** air) | **Swing arc.** A pendulum swing to the drag side, slanted ~33° forward, 16 m/s for 0.4 s, no gravity: from the air it **dips** (−35°) then **rises** (+40°); from the ground it only rises. ~5 m sideways + ~3.4 m forward and you leave it rising at ~10 m/s. Kicks whoever you swing through. The swing boost is once per trip into the air. | 9% | 8.0 / 0.175, sideways + up | 0.08 / 0.40 / 0.20 |
| **SILK DROP** | Special ↓ (air) | A net flung down and ahead: **spikes** an airborne foe, **roots** a grounded one (0.5 s). Webs either way. | 6% | 5.0 / 0.12, spike | 0.10 / 0.05 / 0.22 |

Per hit he is lighter than the Hammer everywhere (Hammer: 3–9% normals, 6–10% air normals, 9–16% specials).

## Special rules
| Rule | Effect |
|---|---|
| **WEBBED** | SILK SHOT (1.2 s), SNARE NET / SILK DROP (1.0 s), TRIPLINE (1.5 s). Walk/sprint/air top speed **and** acceleration ×0.6. Not a stun: you can still jump, attack and dodge. A new web refreshes the timer (doesn't stack). HUD: `WEBBED · slowed`. |
| **ROOT** | The Bender's rules exactly: a grounded target can't walk; **roots never block attacks**; jumping, leaving the ground or **any hit** breaks it. 0.5 s (SNARE NET, SILK DROP) or 0.6 s (TRIPLINE). Airborne targets are never rooted. No stuns anywhere, nothing covers the screen. |
| **YANK** (REEL-IN) | Pull speed = `min(22, (horizontal distance − 1.8) / hop time)`, 5 m/s up; hop time is computed down to the caster's height, so it also lands airborne foes ~1.8 m in front. Hitstun `min(hop time, 0.25 s)`. Any root is broken. |
| **TETHER ZIP anchor** | Each platform offers one anchor: the point of its top surface nearest your eye. For the solid main stage that is always on its **rim** (from under or over it: the nearest rim edge). The anchor with the smallest angle to your aim wins if it's within **40°** of your aim and **16 m** of your eye. You're reeled to **0.9 m above it and 0.7 m in from the edge**, then popped onto the top (4 m/s inward, 2 up). No anchor in the cone: a free zip 9 m along your aim (you keep 10 m/s at the end). Max 0.7 s. A hit cancels it. |
| **WALL CLING** | In the air, not launched, moving up at ≤ 1 m/s, touching a **side wall of the solid stage** (beside it: feet between 1.6 m under its bottom and its top) and **holding toward it** (stick/WASD direction · wall inward > 0.5): you stop and cling for up to **0.8 s**. Let go of the direction and you drop. **Jump** while clinging = leap off: 13 m/s up and 2.5 m/s away from the wall; it doesn't use your air jump. **2 clings per trip into the air** (refills on landing). The stage's sides are the only walls in EDGEFALL. HUD: `CLINGING · jump to leap off`. |
| **LIGHT** | ×1.00 knockback taken (was ×1.04 before the balance pass; kept as a tuning lever). |
| **HUNCH** (dodge-sense) | Exact rule, checked every physics tick before anyone's swing resolves: a **threat** is (a) the opponent's **melee** move (not a spell, not a no-hit move) that is within **0.10 s** of going active, or is active and hasn't hit yet, while you're in its reach (`Combat.in_reach`, or within 3.2 m horizontally, 2.5 m vertically and in front of them); for a bot attacker its 0.18 s telegraph counts as windup; or (b) a **spell flying at you** whose closest approach comes within **0.15 s** and passes within (its radius + 0.4 m + 1.4 m) of your chest. On a threat: **the tell** shows (`!   HUNCH   !` in teal just above the crosshair, 0.4 s; small, never covers the view). If the **sidestep** is ready (cooldown **4 s**), you're not launched, not held and not already evading: **0.3 s of evasion** (hits pass through you, the same mechanism as respawn safety) and a **9 m/s sidestep** perpendicular to the threat, **toward the middle of the stage** (never off the edge). On cooldown you still get the tell. HUD: `HUNCH 6s` while it recharges. No randomness. |

## Recovery
Tools: double jump, **TETHER ZIP** (to the ledge from up to 16 m), **LOOP SWING** (~6 m of travel, ends rising),
**wall cling ×2** + leap-off (13 m/s up each, doesn't use the air jump).
`tests/spiderguy_test.gd` gets him back with **TETHER ZIP alone** (jumps already spent) from 6 m out / 3 m under
the lip, 12 m out / 1 m under, and 9 m out / 4.5 m under while flying away.

The auto-players use one shared plan (`Kit.spider_recovery`): cling → wait 0.1 s → leap off; zip once the ledge is
within the line's reach and he's below lip height (or more than 7 m out); double jump below lip height; LOOP SWING
to close distance if the ledge is out of reach (yawed so its forward slant points home); and, with nothing else
left, a zip toward the ledge anyway.

## Bot behaviour (`scripts/bot.gd`, kit mode)
`bot.set_fighter("spiderguy")` (or `-- --bot-fighter spiderguy`). Same telegraph (`TELL`), turn rate, speeds and
spell-reading as the other kit bots. The hammer bot is unchanged.
- **Spacing:** presses in to 1.0–2.4 m (kick range), steering away from the edge.
- **Up close:** WHIP KICK toward the foe's nearest edge, HANDSPRING KICK (anti-air / 25%), LOOP SWING through them above 80%.
- **Mid range:** steps in (50%, or always if the foe is reeled/snared), otherwise REEL-IN a webbed/rooted foe (then kicks),
  SILK SHOT pairs, SNARE NET (lob solved with `Kit.lob_pitch`), TRIPLINE at their feet, REEL-IN.
- **Air:** CORKSCREW / SCISSOR KICK up close, FLIP KICK above, DIVE KICK below (only over the stage), SILK DROP, REEL-IN.
  Hops up after an airborne foe.
- **Recovery:** `Kit.spider_recovery` (above). **HUNCH** runs for the bot too (it reads its rival's swing).

## Balance (`tests/balance_sim.gd`, seeds 101–808; final, after the balance pass)
**Auto-player vs the same bot (8 matches each):**
| | Wins | Avg match | Stocks left | Hits landed | Hits taken |
|---|---|---|---|---|---|
| Hammer | 8/8 | 61 s | 2.8 | 38 | 3 |
| Wizard | 8/8 | 68 s | 3.0 | 35 | 0 |
| Bender | 8/8 | 103 s | 3.0 | 57 | 3 |
| **SPIDER-GUY** | **8/8** | **93 s** | **3.0** | **88** | **6** |

**Head-to-head, bot.gd on both sides (16 matches, from the first fighter's view):**
| | Wins | Losses | Timeouts | Avg match | Stocks left |
|---|---|---|---|---|---|
| Bender vs Hammer | 16 | 0 | 0 | 128 s | 2.0 vs 0.0 |
| Bender vs Wizard | 6 | 10 | 0 | 159 s | 0.5 vs 0.7 |
| Wizard vs Hammer *(control)* | 16 | 0 | 0 | 94 s | 2.4 vs 0.0 |
| **SPIDER-GUY vs Hammer** | **16** | **0** | **0** | **99 s** | **2.7 vs 0.0** |
| **SPIDER-GUY vs Wizard** | **9** | **7** | **0** | **177 s** | **0.8 vs 0.6** |
| **SPIDER-GUY vs Bender** | **5** | **9** | **2** | **218 s** | **0.5 vs 0.7** |

**Reading it:** he now trades evenly with the Wizard (9/16) and sits at the low edge against the Bender (5/16, 2 timeouts), while still beating the hammer bot every time. The Hammer rows mostly measure that bot's brain. Bender vs Wizard (6/16) is the existing reference. The human playtest is still the real verdict.

**Balance pass (all SPIDER-GUY only; Hammer, Wizard and Bender output is byte-identical):**
- WHIP KICK 6% → 7%, knockback 6.5 / 0.145 → 7.5 / 0.16.
- LOOP SWING knockback growth 0.16 → 0.175.
- HUNCH sidestep cooldown 8 s → 4 s.
- Knockback taken ×1.04 → ×1.00.
- Bot (kit mode, SPIDER-GUY only): faster feet matched to his stats; sprints in and zig-zags toward casters instead of walking up; keeps 4.5 m from the edge above 70% against a caster; WHIP KICK is timed to meet a foe he has just reeled in; never uses REEL-IN on a foe who is recovering (it would pull them home) and webs or nets them instead.
- Result of the pass: vs Wizard 0/16 → 9/16, vs Bender 0/16 → 5/16.

**Tuning history before the pass (all SPIDER-GUY only):**
1. First run: 0 hits taken vs the zoner bots, 16/16 timeouts. Cause: a **bot bug**: bots never counted `invuln` down, so the bot's first HUNCH sidestep made it permanently untouchable. Fixed in the spider-only branch of the kit bot.
2. REEL-IN was a stun-lock: hitstun capped at 0.25 s; pull distance 2.6 → 1.8 m; recovery tuned so the follow-up connects.
3. The bot recovered badly: shared recovery plan added.
4. Damage up where it was chip-only: REEL-IN 3 → 4%, LOOP SWING 8 → 9%, HANDSPRING 6 → 7%, SNARE NET 3 → 4%, DIVE KICK 7 → 8%, TRIPLINE 2 → 3%, WHIP KICK growth 0.12 → 0.145; knockback taken ×1.08 → ×1.04. Bot: closer spacing, fewer SILK SHOT bursts.

## What I left out, and why
- **Free-standing walls:** EDGEFALL's only walls are the main stage's sides, so the cling only works there.
- **Swinging from arbitrary anchors / ceilings:** LOOP SWING is a fixed pendulum arc (no anchor point), so it's
  deterministic and works anywhere, including off the stage.
- **Web projectiles blocking other projectiles, sticky floor patches:** extra stage obstruction / visual clutter.
- **A zip tether you can steer, multiple zips:** one zip per trip into the air keeps recovery readable.
- **Screenshots:** this environment is headless, so the rig, avatar, silk, tripline and HUNCH tell are untested
  visually. 🧑 Please check them in-game (`--fighter spiderguy`, and split screen for the third-person body).
