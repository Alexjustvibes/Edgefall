# 📜 DEVLOG: EDGEFALL, The Wizard-Ranger

## Entry #0: Quest Accepted
**2026-11-27 14:45 PST**

**Main Quest:** I can pick the Wizard on the title screen and play a full match with his whole moveset (5 ground normals, 4 aerials, 5 specials including the grab-and-throw and the explosion-missile recovery), and he feels different from the hammer fighter but fair against the bot.

**Where it came from:** with the Godot port done, the polish pick was "a second fighter". The hammer is the all-rounder. I designed the second one myself: a **wizard who fights like a ranger**. His left hand does close-range work (a curved dagger, smacks with a spell tome, icicles out of the ground, a short fireball fired up at 70°) and the wand in his right hand casts the specials. Those are a water-stream poke, a slow lingering thunder ball, a dodgeable homing missile, a summoned hand that grabs and throws, and an explosion at his feet that launches him like a missile wherever he's looking.

**Starting hypothesis:** the drag compass is flexible enough for a completely different fighter. The same 5 directions × 2 buttons × ground/air can carry projectiles, a grab and a camera-aimed recovery without new controls. The hard part won't be the moves, it'll be the new *state* a grab introduces. The plan is to make moves per-fighter data first (proving the hammer is untouched with the existing parity tests), then build outward from melee to projectiles to the grab.

---

## Entry #1: Fighter Select & the Wizard's Hands ✅🤖
**2026-11-27 14:57 PST**

**Moves became per-fighter data.** The hammer's tables were left exactly as they were, and the Wizard gets his own (`fighters.gd`). Each move can now carry its own timing, reach, hit cone, hit shape, and which prop the hand shows. Moves not built yet are named and animate but are marked "coming in MQ2/MQ3/MQ4" on screen and can't hit.

**What's in:**
- **Fighter select** on the title and results screens: **◀ HAMMER ▶ / ◀ WIZARD-RANGER ▶**, switched with ← →, A/D or the D-pad.
- **The Wizard's first-person rig:**
  - a purple-robed **left hand** gripping an original **curved dagger** (the blade is built from segments that bend upward), which swaps to a red leather **spell tome** with a glowing sigil for the smacks
  - a **wand** in the right hand with a glowing tip
  - wand specials glow blue
- **His melee normals:**
  - **DAGGER STAB:** quick, narrow (40° cone), 2.4 m reach.
  - **TOME SMACK ← →:** very fast and a wide swat (75°).
  - **DAGGER POKE** in the air: forward only, unlike the hammer's spin kick.

**Wizard test (all as designed):**
- The stab hits at 1.8 m but misses at 3 m and misses 50° off to the side.
- The tome smack hits at 50° off and takes 0.27 s, **32% faster** than the hammer's quickest ground swing.
- The air poke hits in front and misses behind.
- FIREBALL and BLAST-OFF animate but can't hit yet.
- He doesn't inherit the hammer's UPDRAFT launch.

**Hammer regression:** movement parity, aim, the seeded browser fight (still identical), match flow, controller (13/13) and boot (0 errors) all pass. The refactor changed nothing about the hammer.

**Looks:** the first screenshot had the hands too low (the tome hogged a corner and the hands were cut off by the screen edge). I raised both hands and shrank the tome. See `screenshot_wizard.png` and `screenshot_wizard_select.png`.

**Build:** `build/EDGEFALL.exe` was rebuilt and includes the Wizard.

**Next:** 🧑 pick the Wizard and judge the hands and melee. Then MQ2, the left-hand spells (fireball, icicles, mana shots, rippling fire).

**Feel check (2026-11-27 15:34 PST):** picked the Wizard; the hands and melee *feel good*. MQ1 cleared.

---

## Entry #2: Spellbook I, the Left Hand ✅🤖
**2026-11-27 15:42 PST**

The Wizard's left hand casts now. That needed a new **projectile system** (`projectiles.gd`): spells that fly, erupt from the ground or burst in place, each hitting once. It runs on the physics clock right after swings, so spells are as predictable as a hammer swing. Spell hits get the same juice as melee (hit-stop, shake, flash, sound) and count toward your match stats.

**The five spells:**
| Move | What it does |
|---|---|
| **FIREBALL** (↑ ground) | Short-range, launched up at 70°: an anti-air. Pops them upward. |
| **ICICLES** (↓ ground) | A ring of ice erupts from the ground 2.2 m ahead after a short delay and launches them up. |
| **MANA SHOT** (↓ air) | A bolt fired straight down that spikes. |
| **MANA BURST** (↑ air) | A short blast just above your head that pops them higher. |
| **RIPPLING FIRE ← →** (air) | A rippling sheet of flame along your aim with real range (5 m+), knocking them in the direction you dragged. |

**Spell test (all as designed):**
- **FIREBALL:** hits a foe 2 m up and 1.2 m ahead. Misses a grounded foe 3 m away (too flat for a 70° shot) and a foe 9 m up (out of range).
- **ICICLES:** hit at 2.2 m. Miss a foe hugging you (0.4 m) and one behind you, so you have to space it.
- **MANA SHOT:** spikes a foe 4 m below. Misses one 3 m off to the side.
- **MANA BURST:** pops a foe right above you. Misses one level with you 3 m ahead.
- **RIPPLING FIRE:** hits at 5 m, knocks right or left to match the drag, and works aimed downward at a foe below. Misses at 9 m.
- **Shared rules:** spells respect respawn invulnerability, and a mana shot fired into the solid stage disappears in 0.05 s instead of passing through the floor.

**Looks, fixed from screenshots:**
- **RIPPLING FIRE blinded you.** It spawned at full size half a metre from your eye and filled the screen with an opaque blob. **Fix:** spells now *grow* as they leave your hand, and the fire is a flattened sheet.
- **The fire looked pink**, because semi-transparent orange over a blue sky blends to pink. **Fix:** fire and mana use additive blending, so they add light and glow the way fire should.
- **The palm-slam swung the sleeve across a third of the screen.** **Fix:** a smaller slam and a shorter sleeve.
- See `screenshot_rippling_fire.png` and `screenshot_icicles.png`.

**Regression:** Wizard melee (5/5), the hammer (movement parity and the seeded browser fight are still identical), aim, match flow, controller (13/13) and boot (0 errors) all pass.

**Build:** `build/EDGEFALL.exe` was rebuilt with the spells.

**Next:** 🧑 a feel check on the spells, then MQ3, the wand (water stream, thunder ball, magic missile, and the blast-off recovery).

**Playtest notes (my design calls), 2026-11-27 15:55 PST:**
1. **Air neutral should be a ranged poke, not a dagger poke.** It's now **ARCANE POP**, a little explosion 3.2 m out along your aim. It misses up close and behind you, so it's for spacing.
2. **MANA SHOT should move him.** The recoil now pushes the Wizard forward (5 m/s) and gives a short free float (0.4 s of slow sink) that doesn't use the float meter.
3. **Float is part of his base kit.** Hold jump in the air and, once you start falling, he drifts down at 0.6 m/s for up to 1 s per trip into the air. It refills on landing. A float meter (**FLOAT ▮▮▮▮▮▮▮▯▯▯**) shows under the crosshair. The hammer doesn't float.

**Tested:**
- **Float:** holding jump stretches a 6 m fall from 1.17 s to 2.12 s (exactly 1 s floating at 0.6 m/s). The hammer holding jump is unchanged, and the meter refills on landing.
- **MANA SHOT:** still spikes, now pushes 5 m/s forward, and sinks slowly with the meter untouched.
- **ARCANE POP:** hits 3 m ahead and when aimed down below you, and misses at 1 m and behind.
- **Test bugs caught:** the first float test run compared the hammer without its double jump (the test didn't reset air jumps) and reported the speed *after* floating, not during it. Fixed in the test; the game was fine.
- **Regression:** Wizard melee, spells (8/8), the hammer (still identical to the browser), match flow, controller (13/13) and boot (0 errors) all pass. The `.exe` was rebuilt.

**Feel check (2026-11-27 16:00 PST):** the spells, ARCANE POP, MANA SHOT recoil and float *feel good*. MQ2 cleared.

---

## Entry #3: Spellbook II, the Wand ✅🤖
**2026-11-27 16:13 PST**

The wand works. Four of the five specials are in, the same on the ground and in the air. All of them are cast from the wand tip in the right hand. The projectile system gained three new shapes: a fast **stream**, a slow lingering **orb**, and a **homing** missile with a limited turn rate. Spells can also be limited to one on the field at a time.

| Special | What it does |
|---|---|
| **WATER STREAM** (tap) | A fast jet along your aim with ~10 m range that pushes them back. |
| **THUNDER BALL** (←) | Drifts slowly (3 m/s) along your aim and hangs in the air for ~4 s as a hazard. One at a time; casting another fizzles the old one. |
| **MAGIC MISSILE** (→) | Homes in, but at 7 m/s it's slower than walking (8) and sprinting (12), so paying attention beats it. One at a time. |
| **BLAST-OFF** (↑) | Hang briefly while it charges, then an explosion at your feet hits anyone close and launches you like a missile *wherever the camera points* for 0.35 s with no gravity. Once per trip into the air. It's his recovery. |

**GRASPING HAND** (↓) is still marked "coming in MQ4". It's the quest's boss fight and gets its own checkpoint.

**Wand test (13/13):**
- **WATER STREAM:** hits at 8 m and pushes the foe away. Out of range at 12 m.
- **THUNDER BALL:** drifted 7.4 m in 2 s, still floating at 3.5 s and gone by 4.5 s. Casting twice leaves one on the field. A foe walking across its path gets zapped for 10%.
- **MAGIC MISSILE:** curved onto a foe 5 m off to the side of where you aimed. Dodged by a foe sprinting sideways *and* by one just walking away. One on the field at a time.
- **BLAST-OFF:** its explosion hits a foe at your feet. It flew 6.0 m forward and 4.2 m up in 0.35 s with the camera tilted up. A second one in the same jump doesn't launch. **As a recovery** it got the Wizard back to the stage from 6 m out and 3 m below the lip, and from 12 m out.

**Bugs and fixes:**
- **Two parse errors after the interrupted patch.** An ARCANE POP variable clashed with a new shared one, and a statement-form ternary isn't valid GDScript. The game wouldn't load until both were fixed.
- **THUNDER BALL filled the whole screen** when cast: it formed at full size at your hand and, drifting slowly, stayed in your face. **Fix:** it appears 1.5 m out and grows in. The magic missile also starts a little way out.
- **The right sleeve was oversized** on wand thrusts. It's now shortened to match the left.
- **Test bug:** moving THUNDER BALL's spawn point made one check miss, because the test's foe crossed its old path. I moved the foe's path in the test; the spell was fine.
- See `screenshot_thunder_ball.png` and `screenshot_magic_missile.png`.

**Regression:** Wizard melee, left-hand spells (8/8), float (6/6), the hammer (still identical to the browser), match flow, controller (13/13) and boot (0 errors) all pass. The `.exe` was rebuilt.

**Next:** 🧑 a feel check on the wand, especially BLAST-OFF as a recovery. Then **MQ4: the Grasping Hand.**

**Playtest note (my design call), 2026-11-27 16:23 PST:** the wand feels good, but THUNDER BALL and MAGIC MISSILE should have **no cap**: cast as many as you want. The one-at-a-time limit is gone. Each still fades on its own (balls after ~4 s, missiles after 3 s) and each cast has its own windup, so the field naturally tops out around 6–7 of each.

**Bug the new test exposed:** after 8 casts in a row with the target *behind* the Wizard, only 1 missile was still alive. When a missile had to turn ~180° to chase someone behind you, the steering math picked an arbitrary turning axis, and sometimes that meant straight down into the stage. **Fix:** a missile that needs to turn around now turns sideways, about the vertical axis. The same test now shows 3 thunder balls and 3 missiles on the field together (the oldest of each had already faded), and homing and dodging work as before.

**Regression:** wand (13/13), spells (8/8), float (6/6), the hammer (still identical to the browser), match flow, controller (13/13) and boot (0 errors) all pass. The `.exe` was rebuilt.

**Playtest note (my design call), 2026-11-27 16:26 PST:** MAGIC MISSILES should **bounce off the ground once**. Now when a missile hits the floor (the solid stage or the top of a floating platform), it rebounds upward and flies straight for a quarter second so the bounce reads, then goes back to homing. A second touch of the ground ends it.
- **Test:** a missile dived steeply at the floor bounced at 0.29 s, rose back up, never dipped below the floor, and flew on for the rest of its life.
- **Test bug:** the first version of that test never bounced, because it aimed a shallow dive at a target 30 m *up*, and the missile pulled up before reaching the floor. The test now dives steeply at a target on the ground.
- MANA SHOT still stops dead in the floor; only the missile bounces.
- **Regression:** wand (14/14), spells, float, the hammer (still identical to the browser) and boot (0 errors) all pass. The `.exe` was rebuilt.

**Sign-off (2026-11-27 16:29 PST):** the wand feels good. MQ3 cleared, on to the boss fight.

---

## Entry #4: The Grasping Hand, Boss Fight Cleared ✅🤖
**2026-11-27 16:44 PST**

The Wizard's down special, built the way it's meant to play:

1. **You pick the target, not a spot.** Casting GRASPING HAND targets your opponent (the bot, for now; with more fighters it'll pick whoever is nearest your crosshair).
2. **A glowing mark follows them across the stage** during a short delay.
3. **The hand erupts up out of the stage under them**: a ghostly arm rises and a giant hand clutches them, *even if they're in the air*.
4. **Held for up to 1 s, frozen.** Then you choose:
   - **Combo:** hit them with anything (dagger, tome, a spell). The hit breaks the hold with full knockback.
   - **Throw:** right click + drag (LT + flick on a controller) throws them that way. Tap = forward, ↑ up, ↓ spike, ← → sideways.
   - **Do nothing:** they drop free after 1 s.
5. **Counterplay:** be off the stage when it erupts (no ground under them = it fizzles), hit the Wizard during the startup (cancels it), or hit him while he's holding (the grip breaks). Respawn invulnerability can't be grabbed.

**Correction from my design note:** my first version locked the mark where the target stood when you cast, so they could dodge by moving off it. You clarified that the hand is supposed to come up under *them*, and the test proved why locking was wrong: the real bot walks at 7.2 m/s, so it was 3 m away from the mark every single time and **the grab whiffed against anyone moving**. Now the mark follows them, and the counterplay is getting off the stage or hitting the Wizard first.

**Grab test (16/16):**
- **Targeting:** it grabs a bot behind you 7 m away (caught 0.62 s after casting and frozen in place), a bot falling from 9 m (held 3.2 m up in mid-air), and one walking sideways the whole time.
- **Hold:** it lets go after 1 s with no follow-up, and a held bot standing in reach with its attack ready never swings.
- **Throws:** right, left, up and forward all fly the right way for 7%. Down-throw in the air spikes for 8%.
- **Combo:** grab + DAGGER STAB hits for 4% and launches them out of the hold.
- **Counterplay:** running off the edge before it erupts fizzles it, getting hit during the startup cancels it, getting hit while holding breaks the grip, it fizzles with no ground under the target, and respawn invulnerability blocks it.

**Test-setup bugs caught along the way (the game was right):**
- the real bot AI fought the test's "run off the edge" push
- a "held bot swung" case where the bot had actually hit the Wizard *before* the grab, which correctly freed it
- a combo check that measured speed after friction had already slowed the bot

**Looks:** the first hold screenshot hid the hand inside the bot's body, so the hand is now 1.7× bigger and wraps around their middle. See `screenshot_grab_mark.png` (the mark following the bot) and `screenshot_grab_hold.png` (the arm out of the stage, the bot held mid-air, and "HOLDING! right click + drag to throw" on screen).

**Regression:** wand (14/14), left-hand spells (8/8), float (6/6), Wizard melee, the hammer (still identical to the browser), match flow, controller (13/13) and boot (0 errors) all pass. The `.exe` was rebuilt.

**The Wizard's full moveset is now in:** 5 ground normals, 5 aerials, 5 specials and 5 throws.

**Feel check (2026-11-27 17:18 PST):** the Grasping Hand *feels good*. MQ4 cleared. The boss fight is down.

---

## Entry #5 (in progress): Balance, and What the Numbers Actually Said
**2026-11-27 17:25 PST**

**The balance sim** (`tests/balance_sim.gd`) runs auto-players through full matches vs the bot with the same 8 seeds, once as each fighter. The Wizard auto-player uses his whole kit: missiles and water at range, thunder balls, fireball as anti-air, tome smacks up close, grab-and-throw toward the nearest edge at KO %, and float plus BLAST-OFF to recover.

**Baseline:** both fighters won 8/8. The hammer averaged 61 s and took 3 hits a match. The Wizard averaged 79 s and took **0**.

**What I tried, and why I reverted it:** I slowed his walk to 7 and added missile end-lag, then cut missile damage and knockback. He *still* took 0 hits, and matches just got longer (61 → 143 s). The instrumented match showed the real cause: **the bot doesn't know projectiles exist.** It walks straight at you and every missile, thunder ball or water stream knocks it back again, so it never gets close. That's a bot limitation, and nerfing the Wizard's numbers until a dumb bot can touch him would gut the moveset. All three nerfs are reverted.

**Real bugs the sim found:**
- **GRASPING HAND tracking:** the mark stopped following the target the moment the hand started rising, so anyone moving (or knocked back by a missile already in flight) slid out during those 0.12 s. **Fix:** the hand keeps tracking them as it rises, then closes. The grab test is still 16/16.
- **Sim bugs (the game was fine):** the Wizard auto-player backed into the stage edge and froze. A grab counter never counted, because a GDScript lambda captured a copy of it. While holding, the auto-player restarted its throw aim every tick so it never released, and every grab timed out instead.

**Current numbers:**
| | Wins | Avg match | Hits taken / match | KO tools |
|---|---|---|---|---|
| Hammer | 8/8 | 61 s | 3 | sweeps toward the edge |
| Wizard | 8/8 | 48 s | 0 | missiles to build %, then grab + throw toward the edge (23 throws) |

**Open decision:** the Wizard out-classes a bot that can't deal with projectiles. Do I make the bot projectile-aware (dodging, approaching at angles) and balance against that, or something else?

**Decision (2026-11-27 17:42 PST): make the bot smarter.** It gets a **projectile-aware mode** that switches on only in Wizard matches, so hammer matches stay byte-for-byte the prototype's bot (the browser parity fight still matches exactly). In that mode the bot:
- **Reads spells:** for each one flying at it, it predicts the closest approach. If it's on target, it gets one reaction roll (80% success) to sidestep across its path, hopping over low shots.
- **Approaches like a player:** it sprints when far, zig-zags on the way in, and steers around thunder balls hanging in its path.
- **Has a gap-closer:** it keeps pressing in while winding up, starts swings from a bit further out, and *lunges* into the swing when its target backs off (a dash attack). The telegraph is unchanged, so it's still readable.

**What the measurements showed, step by step:**
1. **Smarter dodging and approach alone:** the Wizard *still* took 0 hits. Instrumenting the bot's swings showed **35 of 37 whiffed**. They weren't interrupted. The Wizard auto-player backed off during the bot's 0.28 s telegraph and was out of reach by the time it swung. That's legitimate spacing, so the bot needed an answer (the lunge), not a Wizard nerf.
2. **TOME SMACK:** in the same digging, its 0.05 s startup *plus* 0.12 s recovery made it a spammable "get off me" button. **Tune:** startup unchanged (it still comes out really fast, as designed), recovery 0.12 → 0.24 s. It's still faster overall than the hammer's quickest swing, but spamming it now leaves openings.
3. **With the lunge, then dodge 65 → 80% and lunge 8 → 9.5 m/s:** the bot lands hits.

**Final balance (8 seeded matches each):**
| | Wins | Avg match | Hits taken / match |
|---|---|---|---|
| Hammer | 8/8 | 61 s | 3 |
| Wizard (vs the aware bot) | 8/8 | 68 s | 1 |

Win rate and match length are now comparable. The Wizard still takes fewer hits, which is his identity: a zoner trades for space. The auto-player also plays that perfectly in a way no human would. I stopped tuning there rather than eat into moves that already passed playtest. **The real verdict is the human playtest.**

**Regression:** grab (16/16), wand (14/14), spells (8/8), float (6/6), Wizard melee, movement parity, the hammer fight (still identical to the browser), match flow, controller (13/13) and boot (0 errors) all pass. The `.exe` was rebuilt.

**Final playtest (2026-11-27 17:43 PST):** played the Wizard against the smarter bot. Verdict: **fair**.

---

## 🏆 QUEST COMPLETE: The Wizard-Ranger
**2026-11-27 17:43 PST**

All 5 micro-quests are cleared. EDGEFALL has a second fighter, the one I designed: a **wizard who fights like a ranger**. He's selectable on the title screen and plays a full match with his whole moveset:
- **5 ground normals:** DAGGER STAB, TOME SMACK ← →, FIREBALL, ICICLES.
- **5 aerials:** ARCANE POP, MANA BURST, MANA SHOT (with recoil float), RIPPLING FIRE ← →.
- **5 specials:** WATER STREAM, THUNDER BALL, MAGIC MISSILE (homing, uncapped, bounces once), BLAST-OFF (his recovery) and the GRASPING HAND.
- **5 throws** from the Grasping Hand.
- **Float** in his base kit.

He feels nothing like the hammer and, per the playtest, he's fair.

**What the quest proved:** the drag compass carries a completely different fighter (projectiles, a grab and a camera-aimed recovery) with no new controls. Data-driven moves kept the hammer byte-for-byte unchanged the whole way; the browser parity fight never broke. And the most useful balance tool wasn't a damage number, it was **instrumenting what actually happened**. "0 hits taken" turned out to mean "the bot can't see spells", then "its swings whiff against a retreating target". Both were bot problems, and nerfing the Wizard would have gutted him for nothing.

**Built along the way:** a projectile system (7 shapes), a held state for grabs, per-fighter rigs and stats, a projectile-aware bot mode, and 7 new test suites (Wizard melee, spells, float, wand, grab, balance sim, plus the existing ones still passing).

---

## Bonus: Local Split-Screen 2 Players 🎮🖥️
**2026-11-27 17:58 PST**

To test the Wizard with a friend on one TV: **2 PLAYERS · split screen**. P1 plays on keyboard + mouse in the **top half**, P2 on a controller in the **bottom half**. VS BOT is unchanged.

**How it works:**
- **Mode select on the title screen:** ◀ VS BOT ▶ / ◀ 2 PLAYERS ▶ with ↑ ↓, W / S or the D-pad. 2 PLAYERS needs a controller connected and says so if there isn't one.
- **Each player picks their own fighter:** P1 with ← → or A / D, P2 with the D-pad. Either player can start (click / Enter / A), pause (Esc / Start) and resume.
- **Inputs are separated.** In 2P, P1 *ignores* the controller and P2 reads *only its own controller*, so nobody steers the other.
- **Two views of one world:** each half has its own camera and its own HUD (P1/P2 tag, compass, move names, float meter, hurt flash, your stocks and the opponent's).
- **Seeing each other:** a new **third-person avatar** is what the other player sees: the hammer fighter in red, or the Wizard in purple robes with a pointed hat and wand. Their weapon swings through the same poses as their attacks, glows on wind-ups, and has a floating damage % over their head. **Render layers** make sure each half draws only *its own* first-person hands and only the *other* player's body.
- **Versus rules:** hits, spells, grabs and throws all work player-vs-player. The victim's half flashes red and shakes hard, and the attacker's shakes a little. First to lose 3 stocks loses, and the results screen shows both players' stocks, hits and damage.
- **The refactor:** the HUD moved into its own `hud.gd` (one per player).

**Bug caught from the screenshot:** neither player could see their own hands. A half-height view keeps its width, so it loses vertical field of view (~40° instead of 80°), and the hands sat below the bottom edge. **Fix:** in split screen, the hands are lifted into the shorter view.

**2P test (`tests/versus_test.gd`, real keyboard and controller events):**
- 2 PLAYERS is refused without a controller.
- With one, P1 is on keys and P2 on pad, and the split screen is built.
- Fighter picks go to the right player.
- P2's A starts the match.
- P2's stick moves P2 3.6 m and P1 0.00 m. P1's W moves P1 3.6 m and P2 0.02 m.
- P2's RT + flick lands a RIGHT SWEEP on P1 (7%), and P1 hits back (5%).
- P2 losing 3 stocks gives "PLAYER 1 WINS" with results.
- Switching back to VS BOT restores everything.
- **Test bug caught:** P2 "moving" 0.73 m while P1 walked was just P2 still coasting to a stop from its own run.

**VS BOT regression:** match flow, controller (13/13), movement parity, the hammer fight (still identical to the browser), spells, float, grab, wand, the same balance numbers, menus and boot (0 errors) all pass. The `.exe` was rebuilt. See `screenshot_split_screen.png`.

**Real-hardware playtest (2026-11-27 19:15 PST):** played split screen on the TV with a friend (keyboard + mouse vs controller). Verdict: *works great*.

---

## Bonus: The Bender, a Third Fighter 🪨❄️🔥🌬️🤖
**2026-12-01**

A third fighter from my own elemental arena-brawler design doc: **The Bender**. One fighter, four elements (**stone, rime, cinder, gust**), and the drag picks the curve: tap = straight shot, ↑ = upcurve, ↓ = downcurve, ← → = sidecurve. Same controls as everyone else, no new buttons. The full moveset is in `design/BENDER.md`.

**What makes him different:**
- **Element rules instead of raw stats.** Cinder hits **scorch** you, and the next cinder hit **sears** for +3%. Rime chains **ramp** (each RIME DART comes out 10% faster, up to 3 stacks). Gust hits airborne foes 30% harder. Bracing for a stone special is **STONESKIN** (half knockback taken).
- **Roots, the only "stun", and a soft one.** The stone and rime downcurves root a grounded foe for 0.5–0.6 s. You can still attack, and jumping or getting hit breaks it. RIME ROOT also leaves a 3 s **ice patch**: you slide on it and take +20% knockback. QUARRY PILLAR erupts where his crosshair meets the floor after a visible warning, so a rooted foe is the setup.
- **Combo with yourself:** a GUST PALM right after a QUARRY SHOT *slings* the stone along your aim (13 → 28 m/s, +3%).
- **Recovery:** EMBER DASH (slanted 35° forward so it works while you face the stage) + double jump + GALE HOP (a 6.6 m high jump; from the ground it also blasts close foes away).
- **Looks:** a slate-teal robe, wrapped forearms, and four element orbs over the right hand. The orb for the move you're making lights up. Simple shapes only.

**Built along the way:** `kit.gd` (element rules and movement specials), three new projectile shapes (curving **shot**, **pillar**, ice **patch**), and **kit mode for the bot**. The bot can now play the Bender *or the Wizard* (`--bot-fighter bender` to try it), so the balance sim can run real bot-vs-bot matches. The hammer bot is untouched.

**A design fix the test caught:** EMBER DASH first went straight sideways. It passed my "dash home" test only because the test turned sideways first. A human recovering *faces the stage*, so a pure side dash takes them along the edge, not home. Now it slants forward.

**A sim finding (bot, not fighter):** the Bender-bot kept dying out the bottom. The trace showed it spent its dash early, hopped, and clipped the stage wall 0.4 m under the lip. It now saves the dash for the last stretch. The same trace showed he survived to ~165% while the Wizard died at ~130%: he wasn't fragile, he just couldn't finish. **Tune:** QUARRY SHOT knockback growth 0.15 → 0.17, CINDER CURVE 8 → 9% (growth 0.12 → 0.13).

**Balance (same 8 seeds):**
| | vs the bot | avg match | hits taken / match |
|---|---|---|---|
| Hammer | 8/8 | 61 s | 3 |
| Wizard | 8/8 | 68 s | 0 |
| Bender | 8/8 | 103 s | 3 |

| Head-to-head (bot.gd on both sides, 16 matches) | Wins | Avg match | Stocks left |
|---|---|---|---|
| Bender vs Hammer | 16/16 | 128 s | 2.0 vs 0.0 |
| Bender vs Wizard | 6/16 | 159 s | 0.5 vs 0.7 |
| Wizard vs Hammer *(control)* | 16/16 | 94 s | 2.4 vs 0.0 |

The control row matters: the prototype hammer-bot loses to *any* zoner-bot, so "Bender beats Hammer 16/16" is the hammer bot's brain, not the hammer. Bender vs Wizard is the real comparison: close matches, the Wizard slightly ahead. He's competitive, not dominant. **The real verdict is the human playtest.**

**Tests:** new `tests/bender_test.gd` (**46/46**): every move's hit, damage and direction, roots and what breaks them, every element interaction, and recovery from 6, 9 and 12 m out. **Hammer and Wizard are byte-identical:** the HAMMER and WIZARD balance lines, movement parity, the seeded browser fight, aim, spells, float, wand, grab, Wizard melee, match flow and boot (0 errors) all match the pre-change run. `versus_test` now presses the D-pad a full lap of the 3-fighter roster (it used to press twice to wrap back to the hammer). A few real-input lines in `pad_test`/`versus_test` (a stick flick read against frame timing, all on the hammer) give different results on repeated runs of the same code headless. The baseline run itself showed "JAB 3%" where this log's split-screen entry recorded "RIGHT SWEEP 7%".

**Next:** 🧑 pick The Bender and judge the curves, the root and the recovery.

---

## Bonus: SPIDER-GUY, a Fourth Fighter 🕸️🤸🤖
**2026-12-01**

A fourth fighter: **SPIDER-GUY**, a light, quick acrobat with silk lines. His left hand throws silk, his feet do the melee, and a silk spinner on his right wrist fires the specials. Same controls as everyone else; the only new input is holding toward the stage wall in the air to cling. The full moveset and every exact rule are in `design/SPIDERGUY.md`.

**What makes him different:**
- **Silk instead of stuns.** SILK SHOT **webs** you (1.2 s at ×0.6 speed and acceleration, never stopped). SNARE NET, SILK DROP and the floor trap TRIPLINE **root** grounded foes for 0.5–0.6 s, using the Bender's root rules (roots never block attacks; jump or any hit breaks them).
- **REEL-IN** pulls you toward him in a short hop that lands you ~1.8 m in front of him, a set-up for a kick (WHIP KICK toward the edge is his KO tool). The tug's hitstun is only 0.25 s, so it's not a lock.
- **Movement:** TETHER ZIP reels him to the ledge or a platform top within 40° of his aim and 16 m (once per trip into the air). LOOP SWING is a pendulum arc that dips, then rises, kicking anyone on the way. He **clings to the stage's walls** (2 per trip, 0.8 s each) and leaps off without using his air jump. Fast feet (8.6 / 12.6 m/s), air control 30, and he's light (×1.04 knockback).
- **HUNCH**, a deterministic sense: when an opponent's melee is 0.1 s from going active within reach, or a spell is 0.15 s from reaching him, a small teal `!   HUNCH   !` tell appears over the crosshair. Once every 4 s he also auto-sidesteps (0.3 s of evasion, 9 m/s toward the middle of the stage).
- **Looks:** charcoal suit, teal gloves/spinner/goggles, simple shapes. Original move names: SILK SHOT, HANDSPRING KICK, SNARE NET, WHIP KICK, CORKSCREW / FLIP / DIVE / SCISSOR KICK, REEL-IN, TETHER ZIP, TRIPLINE, LOOP SWING, SILK DROP.

**Built along the way:** SPIDER-GUY's rules in `kit.gd` (`silk_hit`, `yank`, `zip_anchor`, `silk_move`, `wall_normal`, `hunch_step`, and `spider_recovery`, a recovery plan shared by the bot and the sim), a `trap` projectile shape plus silk/net/line visuals, a first-person rig and a split-screen body, HUD lines (`WEBBED`, `CLINGING`, `ZIP ● SWING ● CLING ●●`, `HUNCH 6s`), the menu and split-screen pick, and kit mode for the bot. Every shared-code hook is gated on SPIDER-GUY's own move keys or Body fields, so nothing changes for anyone he hasn't touched.

**Bugs the sim found:**
- **A bot bug:** bots never counted `invuln` down (they never had any), so the bot SPIDER-GUY's first HUNCH sidestep made him permanently untouchable. That showed up as 0 hits taken and 16/16 timeouts. It's fixed in the spider-only branch.
- **REEL-IN was a stun-lock** (hitstun for the whole hop). Capped at 0.25 s.
- **The bot's recovery** zipped while the ledge was out of reach and never swung. Replaced with the shared plan.

**Balance (same 8 seeds), after the balance pass:**
| | vs the bot | avg match | hits taken / match |
|---|---|---|---|
| Hammer | 8/8 | 61 s | 3 |
| Wizard | 8/8 | 68 s | 0 |
| Bender | 8/8 | 103 s | 3 |
| SPIDER-GUY | 8/8 | 93 s | 6 |

| Head-to-head (bot.gd on both sides, 16 matches) | Wins | Avg match | Stocks left |
|---|---|---|---|
| SPIDER-GUY vs Hammer | 16/16 | 99 s | 2.7 vs 0.0 |
| SPIDER-GUY vs Wizard | 9/16 | 177 s | 0.8 vs 0.6 |
| SPIDER-GUY vs Bender | 5/16 | 218 s (2 timeouts) | 0.5 vs 0.7 |

**Balance pass (SPIDER-GUY only; other fighters byte-identical):** WHIP KICK 6 → 7% with knockback 6.5/0.145 → 7.5/0.16, LOOP SWING growth 0.16 → 0.175, HUNCH cooldown 8 s → 4 s, knockback taken ×1.04 → ×1.00, and a smarter bot (sprints in and zig-zags toward casters, keeps off the edge at high %, times WHIP KICK to a reeled-in foe, never reels in a recovering foe). The first version lost 0/16 to both the Wizard and the Bender; now 9/16 and 5/16.

**Tests:** new `tests/spiderguy_test.gd` (**47/47**): every move's hit, damage and direction; webbed slow; net, trap and drop roots and what breaks them; REEL-IN pulls grounded and airborne foes to ~2 m; the zip's ledge preference, free zip and once-per-air; LOOP SWING's arc; the wall cling, leap-off and 2-cling limit; TETHER ZIP recovery from 6, 9 and 12 m out; the HUNCH timing, tell, cooldown, spell dodge and edge-safe direction; and the roster. **Hammer, Wizard and Bender are byte-identical:** the HAMMER, WIZARD and BENDER balance lines and the three existing head-to-head rows match the pre-change run exactly, as do bender (46/46), movement parity, the seeded browser fight, aim, spells, float, wand, grab, Wizard melee and match flow. Boot shows 0 errors. `versus_test` now laps a 4-fighter roster (P2 still lands on the hammer). `pad_test`'s stick-look and flick lines vary between repeated runs of the same code (0.84–0.94 rad; JAB / RIGHT SWEEP), as noted before.

**Not done here:** nobody has played it yet; screenshots only show the select and fight screens.

**Next:** 🧑 pick SPIDER-GUY (and split screen) and judge the looks, the zip/cling recovery and the HUNCH tell; then judge whether the zoner match-ups feel fair.

---

## Bonus: MASTER CAPTAIN GUY, a Fifth Fighter 🪖💥🤖
**2026-12-02**

A fifth fighter: **MASTER CAPTAIN GUY** (`CAPTAIN` on the HUD), an armored super-soldier. His left hand works a compact carbine (bursts, rifle-butt hits, frag grenades); his right hand holds the ARC PISTOL, which fires every special. Same controls as everyone else; the only new input idea is that holding the ARC PISTOL aim longer charges the shot. The full moveset and every exact rule are in `design/CAPTAIN.md`.

**What makes him different:**
- **Heavy:** ×0.95 knockback taken, walk 7.6 / sprint 11.4, air control 20. Good damage per hit (STOCK SMASH 10%, ARC BLADE / CLING CHARGE / ORBITAL DROP 12%).
- **BARRIER:** a 30-point recharging shield. While it has charge it soaks 50% of each hit's damage and cuts knockback ×0.80. Every hit resets a 3 s delay, then it refills at 16 points/s. When it's empty it's just empty: no stun. The HUD shows a `BARRIER ▮▮▮▯▯` bar for a CAPTAIN player (each half in split screen) and `◈ n` next to a CAPTAIN opponent. The bot has it too.
- **Guns and grenades, no hitscan:** BURST CARBINE fires 3 real rounds 0.08 s apart. The ARC PISTOL bolt goes from 4% to 12% as you hold the aim (capped at 0.9 s). The TUMBLE FRAG bounces and goes off 1.2 s after the throw (2.6 m blast). The CLING CHARGE sticks to the foe, or to the floor, and goes off 0.9 s later.
- **Close and air:** STOCK SMASH (a slow, strong rifle-butt swing), STOCK LIFT (anti-air), ARC BLADE (a ~4 m forward lunge-slash), ORBITAL DROP (dive: spike on contact, 3 m shockwave on landing).
- **Recovery:** THRUST DODGE (an air dash slanted 40° forward, 0.15 s evasion) + double jump + THRUST HOP (boost jump).
- **Looks:** slate grey armor, white trim, a wide orange visor; simple shapes. Original move names only.

**Built along the way:** CAPTAIN's rules in `kit.gd` (`armored_hit`, `barrier_tick`, `charged_hit`, `cap_active_fx`, `cap_move`, and `captain_recovery`, a recovery plan shared by the bot and the sim), two projectile shapes (**frag**, **cling**) plus burst rounds and a charged bolt, a first-person rig and a split-screen body, HUD lines, the menu and split-screen pick, and kit mode for the bot. Every shared-code hook is gated on CAPTAIN's own move keys, projectile shapes or Body fields (`armored` exists only on a CAPTAIN's body). Hits on anyone else go through exactly the old code.

**Bugs found on the way:**
- **Menu leak (caught by versus_test):** cycling a player *through* CAPTAIN left the armor flag on, so a hammer P2 had a BARRIER. `set_fighter` now clears it; captain_test checks it.
- **A platform stalemate (sim):** the hammer bot stood on a floating platform while CAPTAIN swung STOCK LIFT from 4.5 m below for 240 s. The CAPTAIN auto-player and bot now jump up after a foe on a platform.

**Balance (same 8 seeds):** auto-player vs the bot **8/8**, 54 s, 9 hits taken per match.

| Head-to-head (bot.gd on both sides, 16 matches) | Wins | Avg match | Stocks left |
|---|---|---|---|
| CAPTAIN vs Hammer | 16/16 | 64 s | 2.9 vs 0.0 |
| CAPTAIN vs Wizard | 10/16 (4 losses, 2 timeouts) | 211 s | 1.0 vs 0.4 |
| CAPTAIN vs Bender | 9/16 (4 losses, 3 timeouts) | 218 s | 1.1 vs 0.5 |
| CAPTAIN vs SPIDER-GUY | 9/16 (1 loss, 6 timeouts) | 224 s | 1.2 vs 0.4 |

**Tuning (CAPTAIN only):** the first version was a wall: BARRIER 40 at ×0.70 with ×0.92 armor gave 4 / 2 / 14 wins and mostly timeouts. Changes: BARRIER 40 → 30 at ×0.80, armor ×0.95, stronger ranged finishers (full ARC PISTOL growth 0.19, FRAG 7.5/0.16, CLING growth 0.17, STOCK SMASH 7.5/0.17), and a smarter bot (full-charge bolts at KO %, zig-zag approach vs casters, platform jumps). Full history in `design/CAPTAIN.md`.

**Tests:** new `tests/captain_test.gd` (**47/47**) covers:
- every move's hit, damage and direction;
- the 3-round burst, including its spacing and cancellation;
- the ARC PISTOL charge at 0 / 0.45 / 0.9 / 2 s;
- the frag's bounce, fuse, blast and no contact detonation;
- the cling charge stuck to a moving foe, on the floor, out of range, and against an evading foe;
- every BARRIER rule;
- the ARC BLADE's travel and hit, ORBITAL DROP's spike and shockwave, the HOP/DODGE once-per-air rule and the evasion;
- recovery from 6 / 12 / 9 m out;
- the roster entry.

`balance_sim.gd` gets a CAPTAIN line and four CAPTAIN head-to-head rows, appended. **Hammer, Wizard, Bender and SPIDER-GUY are byte-identical:** all four balance lines and the six existing head-to-head rows match the pre-change log exactly. So do aim, bender (46/46), fight, float, grab, match, parity, spells, wand and wizard.

Two existing test lines change only because the roster grew: `spiderguy_test`'s roster check now asks for "at least 4" (it prints `#4 of 5`), and `versus_test` laps 5 fighters (P2 still lands on the hammer). The known noise is still there: `sfx_test` timing, `pad_test`'s stick/flick lines, and `versus_test`'s P2 flick line all vary between repeated runs of the same code.

**Not done here:** nobody has played it yet, and there are no screenshots (headless).

**Next:** 🧑 pick MASTER CAPTAIN GUY (and split screen) and judge the looks, the grenades' timing, the charge feel and whether the BARRIER reads clearly; then judge the SPIDER-GUY match-up (many timeouts).

---

## Bonus: CUBE GUY, a Sixth Fighter 🧱⛏️🤖
**2026-12-03**

A sixth fighter: **CUBE GUY** (`CUBE` on the HUD), a blocky builder-brawler made of plain boxes: mustard-yellow torso, a stone-grey square head with a pixel-grid face, moss-green legs. His left fist punches; his right hand works the CHIPPER, a stubby stone wedge, and does the building. Same controls as everyone else. The full moveset and every exact rule are in `design/CUBEGUY.md`.

**What makes him different:**
- **Blocks:** SLAB DOWN places a solid 1.5 m cube (cover that stops spells, and footing); in the air it's a stepping stone under your feet. STAIR RAISE builds a 3-step stair. Max 3 alive, 6 s each, 0.8 s cooldown, 14 hp, never placed inside anyone, a CHIP SWING breaks one in a hit.
- **Moves:** BLOCK PUNCH, BRICK UPPERCUT, DIG STRIKE, CHIP SWING (ground); BLOCK PUNCH, CUBE HEADER, BRICK STOMP, CHIP SWING (air); BOUNCE LEAP (a ~7.3 m jump), BURROW DASH (under the floor line, hits pass over him, pops out with a 13% burst; in the air a short down-forward dash), and the signature **CUBE DROP** (curl into a cube, slam down: 14% spike, 12% cube-shaped shockwave, 3.2 m).
- **CHIP SWING vs a BARRIER:** it isn't soaked and drains ×2 its damage from a CAPTAIN's BARRIER.
- **Recovery:** BOUNCE LEAP, air BURROW DASH, double jump, and a stepping stone that gives everything back.

**Built along the way:** blocks as `Phys.Plat`s flagged `cube` (projectiles.gd `place_blocks`, block hp/lifetime, melee and spells hitting blocks), `Kit.cube_active_fx` / `cube_move` / `cube_tick` / `cube_recovery`, a first-person rig and a box body with a curl-up block, HUD lines (`BLOCKS ■■□`, `BURROWING`, air tools), the menu and split-screen pick, and kit mode for the bot. Shared-code hooks act only when CUBE blocks exist or a CUBE move key is involved.

**Bugs found on the way:**
- **Recovery under the stage:** dashing in from 3+ m below the lip ended under the 3 m-thick stage (the dash slants down). Now he BOUNCE LEAPs first when deep, and waits for the top of the leap before dashing.
- **Test harness:** the menu-cycling check built a real player inside `SceneTree._init`, where `_ready` never runs (no camera), so it threw script errors. The test now gives the player its camera; the game itself always adds players to the tree first.

**Balance (same seeds):** auto-player vs the bot 7/8. Head-to-head (16 each): vs HAMMER 16/16, WIZARD 10/16, BENDER 11/16, SPIDER-GUY 7/16 (9 timeouts), CAPTAIN 6/16 (9 timeouts). He started at 0/16 vs all four; see the tuning history in `design/CUBEGUY.md`.

**Tests:** new `tests/cubeguy_test.gd` (**47/47**): every move, every block rule, stairs (climbed with ordinary jumps), BOUNCE LEAP, BURROW DASH (travel, evasion, exit hit, edge stop, air version), CUBE DROP (spike, shockwave, radius), CHIP SWING vs a BARRIER, recovery from 6 / 12 / 9 m out, roster, menu cycling, the hammer bot hopping onto a block. `balance_sim.gd` gets a CUBE line and five CUBE head-to-head rows, appended; every existing line is byte-identical. The other test outputs are unchanged except the roster counts (`#4 of 6`, `#5 of 6`, a 6-fighter lap in versus_test, P2 still lands on the hammer) and the known noise (sfx timing, pad_test, versus_test's P2 flick line).

**Next:** 🧑 pick CUBE GUY and judge the looks, block placement feel, BURROW DASH and CUBE DROP.

