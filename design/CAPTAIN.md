# MASTER CAPTAIN GUY

*EDGEFALL's fifth fighter (added 2026-12-02). Internal id `captain`, HUD name `CAPTAIN`.*

An armored super-soldier. His left hand works a compact **carbine**: he fires bursts with it, hits people with its
stock, and lobs frag grenades. His right hand holds the **ARC PISTOL**, which fires all his specials: a charged
bolt, a sticky charge, a boost jump, an air dodge, an energy-blade lunge and a ground pound. He is heavy (a
little less knockback, a bit slower) and hits hard. A recharging **BARRIER** soaks part of every hit while it
has charge. No stuns anywhere.

**Looks (original, simple shapes):** slate grey armor (`#59626d`) with white trim (`#e9edf2`) and a wide
**orange** visor (`#ff7a1f`). First person: armored gauntlets with a white stripe, a boxy dark carbine with an
orange-glowing muzzle (left), and a compact pistol with a pale-blue emitter (right). Third person: a bulky slate
body, chest plate, white-trimmed shoulder pads, a helmet with the orange visor, the carbine in hand. Burst rounds
are pale-yellow streaks, ARC PISTOL bolts are pale blue (bigger when charged), the frag is a dark slate ball
with a glowing orange band, and the cling charge is a glowing pale-blue ball. Explosions are a short orange flash.

## Controls (same as every fighter)
| | Keyboard + mouse | Controller |
|---|---|---|
| Normal | hold **left click**, drag (or not), release | hold **RT**, flick the right stick (or not), release |
| Special | hold **right click**, drag, release | hold **LT**, flick, release |
| Air versions | the same, while airborne | the same, while airborne |
| Jump / double jump | Space | A |
| **ARC PISTOL charge** | hold right click (no drag) **longer**; it's full after **0.9 s** | hold LT longer |

**Movement stats:** walk 7.6 m/s, sprint 11.4 (hammer 8 / 12), air acceleration 20 (hammer 22).
**Armor:** he always takes **×0.95** knockback. With BARRIER charge, see below.

In the table, **Input** is the drag direction: "tap" = no drag, then ↑ ↓ ← →. "Knockback" is `base + growth × damage%`
in m/s. Timings are windup / active / recover in seconds.

## Moveset
| Move | Input | What it does | Dmg | Knockback (base / growth) | Timing |
|---|---|---|---|---|---|
| **BURST CARBINE** | Normal, tap (ground **and** air) | **Three** small fast rounds along your aim, **0.08 s apart** (34 m/s, ~12 m each). Each round is a real projectile (no hitscan) and a separate hit. If you're hit before a round leaves the gun, the rest of the burst is cancelled. | 3% per round (9% for all 3) | 3.5 / 0.05, along its flight | 0.08 / 0.05 / 0.26 |
| **STOCK LIFT** | Normal ↑ (ground) | A rising rifle-butt jab: hits right above / next to you. Anti-air. | 8% | 6.5 / 0.12, up | 0.10 / 0.08 / 0.22 |
| **STOCK LIFT** (air) | Normal ↑ (air) | The same, in the air. | 7% | 6.0 / 0.12, up | 0.08 / 0.08 / 0.18 |
| **TUMBLE FRAG** | Normal ↓ (ground **and** air) | A grenade lobbed along your aim (15 m/s, gravity 22). It **bounces** on the stage (vertical speed ×0.4, horizontal ×0.6 per bounce, then rolls to a stop), never goes off on contact, and **goes off 1.2 s after the throw** wherever it is: everyone within **2.6 m** is blown up and away from it. 2 at a time. | 11% | 7.5 / 0.16, away from the blast + up | 0.14 / 0.05 / 0.30 |
| **STOCK SMASH ← →** | Normal ← / → (ground) | The heavy rifle-butt swing: **slow, strong, close** (2.5 m, 60° cone). Sends them toward the drag side. His main KO melee. | 10% | 7.5 / 0.17, sideways | **0.16** / 0.08 / 0.26 |
| **STOCK SMASH ← →** (air) | Normal ← / → (air) | A lighter swing in the air. | 8% | 6.5 / 0.13, sideways | 0.10 / 0.08 / 0.20 |
| **ARC PISTOL** | Special, tap (ground **and** air) | A **slow** bolt (16 m/s, ~14 m) whose power **grows with how long you held the aim**: charge `c = min(1, held / 0.9 s)`; damage, knockback and bolt size go linearly from the uncharged to the full numbers (damage rounds to a whole %). Capped at 0.9 s. | 4% → **12%** | 4.5 / 0.06 → **8.5 / 0.19**, along its flight | 0.16 / 0.05 / 0.28 |
| **THRUST HOP** | Special ↑ (ground **and** air) | **Recovery.** A boost jump: 18.5 m/s up and 6 m/s forward (~5.7 m high). You hang while it winds up. Once per trip into the air (a ground hop counts). | – | – | 0.10 / 0.06 / 0.24 |
| **CLING CHARGE** | Special ↓ (ground) | A sticky charge thrown along your aim (17 m/s, gravity 18). **Touches the foe** → it **sticks to them** and goes off **0.9 s later** (it always hits them then, unless they're evading at that moment). **Touches the floor or the stage's side** → it sticks there and goes off 0.9 s later (**2 m** blast). Touches nothing → goes off when its 1.2 s of flight ends. 1 at a time. | 12% | 8.0 / 0.17 (stuck: along the throw; floor: away from it) + up | 0.16 / 0.05 / 0.32 |
| **ARC BLADE ← →** | Special ← / → (ground) | An energy-blade **lunge**: you drive **forward** at 15 m/s for 0.22 s (~4 m with the slide) and slash whoever you pass (1.9 m around you), knocking them toward the drag side. No ledge stop: lunge off the edge and you go with it. | 12% | 8.5 / 0.17, sideways (+ a little forward and up) | 0.12 / 0.22 / 0.26 |
| **ORBITAL DROP** | Special ↓ (air) | Dive straight down at 28 m/s (the Bender's slam rules, its own numbers). Land on someone = **spike** (you hang a beat, then fall). Hit the floor = a **shockwave**, 3 m around you. | 12% spike / 8% wave | 6.5 / 0.15 spike · 7.5 / 0.11 wave (up and away) | 0.12 / 0.10 / 0.30 |
| **THRUST DODGE ← →** | Special ← / → (air) | **Air dodge / recovery.** A thruster dash to the drag side, slanted **40° forward**, at 18 m/s with 3 m/s lift for 0.28 s (no gravity), with **0.15 s of evasion** (hits pass through you). You keep the speed afterwards (it bleeds off slowly). Once per trip into the air. | – | – | 0.06 / 0.28 / 0.22 |

Per hit he is around the hammer's weight class: Hammer normals 3–9%, specials 9–16%; CAPTAIN normals 7–11%
(9% for a full burst), specials up to 12%.

## BARRIER (exact rules)
| Rule | Value |
|---|---|
| Size | **30** points. Full at the start of every stock (respawn, new match). |
| While it has charge (> 0 when a hit lands) | The hit lands with everyone's normal rules. Then the BARRIER **soaks 50%** of the damage % the hit added (never more than it has left); that part is taken off your % again and out of the BARRIER. The hit's **knockback and hitstun are ×0.80** on top of the armor's ×0.95 (so ×0.76 in total). Knockback is worked out from the hit's full damage, before the soak. |
| Empty | Simply empty: full damage, armor ×0.95 only. **No stun, no break penalty.** |
| Recharge | Every hit you take (shield up or not) resets a **3 s** delay. After 3 s without being hit it refills at **16 points/s** (empty → full in ~1.9 s). |
| What it doesn't touch | REEL-IN's pull (SPIDER-GUY's yank sets your velocity after the hit), roots, webs, scorch, grabs: all work on him as usual. |
| A hit cuts off | any THRUST DODGE / ARC BLADE thrust in progress. |
| HUD | Your view: `BARRIER ▮▮▮▮▮▮▯▯▯▯ 18` just above your %, with `recharging` / `BROKEN`. The opponent's line shows `◈ 18` for a CAPTAIN opponent (bot or P2). Split screen: each CAPTAIN sees his own bar, and his body's floating label shows `◈ n` to the other player. |
| Bot | The bot as CAPTAIN has exactly the same BARRIER (same code, `Kit.armored_hit` / `Kit.barrier_tick`). |

Implementation: `Combat.apply_hit` checks `target.armored` (only a CAPTAIN's Body has it) and hands the hit to
`Kit.armored_hit`, which calls the unchanged hit code (`Combat.hit_core`) and then applies the rules above. For
everyone else `apply_hit` is exactly the old function.

Other HUD lines: `CHARGE ▮▮▮▯▯▯` while you hold the ARC PISTOL, `HOP ● DODGE ●` in the air.

## Recovery
Tools: double jump, **THRUST DODGE** (once per trip, slanted forward; it gets the distance) and **THRUST HOP**
(once per trip; it gets the height). `tests/captain_test.gd` brings him back with jumps already spent from
**6 m out / 3 m under** the lip, **12 m out / 1 m under**, and **9 m out / 4.5 m under while flying away**.

The auto-players share one plan (`Kit.captain_recovery`):
1. more than 2 m out with the dodge unused → **THRUST DODGE**, yawed so its 40° forward slant points straight home;
2. falling below lip height with the air jump left → **double jump**;
3. falling below lip height with the jump spent → **THRUST HOP**.

## Bot behaviour (`scripts/bot.gd`, kit mode)
`bot.set_fighter("captain")` (or `-- --bot-fighter captain`). Same telegraph (`TELL`), turn rate, speeds (scaled
to his 7.6 / 11.4 feet) and spell-reading as the other kit bots. The hammer bot is unchanged.
- **Spacing:** 2–4.5 m, steering away from the edge. Against the Wizard or the Bender it sprints in and zig-zags.
- **Up close:** STOCK SMASH toward the foe's nearest edge; STOCK LIFT if they're above; ARC BLADE through them above 90%.
- **Mid range:** ARC BLADE lunge-in (never one that would end past the edge), step in, BURST CARBINE, TUMBLE FRAG
  (lobbed 1 m short so it rolls to them, `Kit.lob_pitch`), CLING CHARGE at the chest, ARC PISTOL with a random
  0.2–0.8 s charge.
- **Finishing (foe above 100%):** a **full-charge ARC PISTOL** or a CLING CHARGE.
- **Edge-guard (foe recovering):** half-charged ARC PISTOL, BURST CARBINE, or a frag where they'll come back.
- **Air:** STOCK SMASH / STOCK LIFT up close, ORBITAL DROP onto a foe below (only over the stage), BURST otherwise.
- **Platforms:** jumps (and double jumps) up after a foe standing on a floating platform.
- **Recovery:** `Kit.captain_recovery` (above). Its THRUST DODGE evasion counts down like the player's.

## Balance (`tests/balance_sim.gd`, seeds 101–808)
**Auto-player vs the same bot (8 matches each):**
| | Wins | Avg match | Stocks left | Hits landed | Hits taken |
|---|---|---|---|---|---|
| Hammer | 8/8 | 61 s | 2.8 | 38 | 3 |
| Wizard | 8/8 | 68 s | 3.0 | 35 | 0 |
| Bender | 8/8 | 103 s | 3.0 | 57 | 3 |
| SPIDER-GUY | 8/8 | 93 s | 3.0 | 88 | 6 |
| **MASTER CAPTAIN GUY** | **8/8** | **54 s** | **2.9** | **37** | **9** |

**Head-to-head, bot.gd on both sides (16 matches, from CAPTAIN's view):**
| | Wins | Losses | Timeouts | Avg match | Stocks left |
|---|---|---|---|---|---|
| CAPTAIN vs Hammer | 16 | 0 | 0 | 64 s | 2.9 vs 0.0 |
| CAPTAIN vs Wizard | **10** | 4 | 2 | 211 s | 1.0 vs 0.4 |
| CAPTAIN vs Bender | **9** | 4 | 3 | 218 s | 1.1 vs 0.5 |
| CAPTAIN vs SPIDER-GUY | **9** | 1 | 6 | 224 s | 1.2 vs 0.4 |

**Reading it:** inside the 5–11 / 16 target against all three kit fighters, on the upper side of even. He beats the
hammer bot every time (as every kit bot does: that row measures the hammer bot's brain). Against SPIDER-GUY he
rarely loses but often times out: SPIDER-GUY's light kicks struggle to finish an armored target, and his HUNCH
sidesteps CAPTAIN's grenades. The human playtest is the real verdict. Every other fighter's line and the six
existing head-to-head rows are byte-identical to the pre-change run.

**Tuning history (all CAPTAIN-only numbers / CAPTAIN bot logic):**
1. First run (BARRIER 40, ×0.70 knockback, armor ×0.92): vs Wizard 4/16 (10 timeouts), vs Bender 2/16 (12 timeouts),
   vs SPIDER-GUY 14/16. Far too tanky, and no way to finish at range.
2. BARRIER 40 → 30, ×0.70 → ×0.75; STOCK SMASH 7.0/0.15 → 7.5/0.17: 5 / 3 / 5 (still mostly timeouts).
3. A trace showed both sides living past 200% because the Bender kites him (one STOCK SMASH all match). Ranged
   finishers: ARC PISTOL full charge 8.0/0.15 → 8.5/0.19, TUMBLE FRAG 7.0/0.13 → 7.5/0.16, CLING CHARGE growth
   0.15 → 0.17; bot goes for a full-charge bolt or a cling charge above 100%: 12 / 5 / 13 (overshot).
4. Armor ×0.92 → ×0.95, BARRIER knockback ×0.75 → ×0.80: 7 / 3 / 9.
5. Bot: sprints in and zig-zags against the two casters (as the SPIDER-GUY bot does): 10 / 10 / 9.
6. Tried BARRIER 25: 11 / 13 / 6 (noisy, worse spread). Reverted to 30.
7. A trace of the auto-player's 2 timeouts vs the hammer bot: a stalemate under a floating platform (the bot
   stood on it, CAPTAIN swung STOCK LIFT from 4.5 m below forever). The auto-player and the CAPTAIN bot now jump up
   after a foe on a platform: auto-player 6/8 → 8/8; final 10 / 9 / 9.

**A bug the tests caught:** cycling a player *through* CAPTAIN on the menu (versus_test laps the whole roster) left
the armor flag on, so a hammer P2 still had a BARRIER. `set_fighter` (player and bot) now clears it; captain_test checks it.

## What I left out, and why
- **Self-damage from his own grenades:** nobody in EDGEFALL hurts themselves; kept consistent.
- **A ledge stop on ARC BLADE:** lunging off the edge is the risk of the move (the bot checks the landing spot).
- **Grenades hitting each other / chain explosions, grenade bounce off fighters:** more rules, little gain.
- **ARC PISTOL charging while moving faster / overcharge penalty:** the aim-hold already slows your camera to 35%,
  which is the cost; the charge is a plain linear ramp, capped.
- **A BARRIER "pop" effect on break:** when it's empty it's simply empty (as specified); the HUD says `BROKEN`.
- **Screenshots:** this environment is headless, so the rig, the body, grenades and the HUD bar are untested
  visually. 🧑 Please check them in-game (`--fighter captain`, `--bot-fighter captain`, and split screen).
