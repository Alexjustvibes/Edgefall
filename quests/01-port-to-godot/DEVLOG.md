# 📜 DEVLOG: EDGEFALL, Port to Godot

## Entry #0: Quest Accepted
**2026-11-27 12:57 PST**

**Main Quest:** EDGEFALL runs in Godot 4 with the same tuned movement, drag-compass attacks (ground and air), % knockback, recovery moves, bot and match flow as the browser version, and I can't tell them apart in a side-by-side playtest.

**Why:** the browser prototype proved the idea (a first-person platform fighter with drag-to-aim directional attacks) and I haven't seen this mix anywhere. To make it a *real*, polished game headed for Steam, it needs a real engine. I picked Godot 4: free, no royalties, exports to Windows, Mac, Linux and Steam Deck, and everything in it is text files Claude Code can work in.

**Starting hypothesis:** the prototype is the spec. Three.js and Godot share the same 3D conventions (Y up, −Z forward, the same rotation order), so the physics and combat math can be ported line by line instead of re-tuned from scratch. If a scripted parity test shows both versions moving identically, the feel survives the move. Then we build past it.

---

## Entry #1: Arena & Feet, the Feel Survives the Move ✅🤖
**2026-11-27 13:02 PST**

Claude Code built the Godot project from scratch, all as text files: `project.godot`, a main scene, and scripts for tuning, physics, the stage, the player and controls.

**What's in:**
- **The floating arena** with the same platform layout. Collision and visuals are built from *one* list of platforms, so they can never disagree. It keeps the sky, fog, sun shadows, the floating rock underneath and the distant islands.
- **Movement, ported line by line:** walk and sprint, jump plus a double jump, the air-speed cap (the fix for the old "it teleports me" bug), step-up, the mouse-spike filter, and ring-out → respawn.
- **Godot-only upgrades:** physics now runs on a fixed 120-ticks-a-second clock (the browser's speed depended on your monitor), with the camera smoothed between ticks. Controls are named input actions, ready for rebinding and a controller later.
- **Not Godot's built-in physics, on purpose:** the custom platformer physics was ported exactly. It's predictable and deterministic, which matters later for online play with rollback netcode.

**The parity test (the boss fight, beaten early):** I ran the *same* scripted 3 seconds of input through both versions, frame for frame: sprinting, a jump, a double jump, a turn, strafing, landing, then running off the edge. I compared positions every quarter second:

| | Browser | Godot |
|---|---|---|
| 0.5 s | -3.762, **10.738**, 4.537 | -3.762, **10.737**, 4.537 |
| 1.5 s | -7.913, 0.000, -6.041 | -7.913, 0.000, -6.041 |
| 3.0 s | -7.929, -9.500, -17.640 | -7.929, -9.500, -17.640 |

All 12 checkpoints match to the millimetre. The only difference anywhere is 1 mm, from Godot storing positions at slightly lower precision. **The movement is the same game.** The project also boots headless with zero errors.

**Next:** I open it in Godot, press F5 and feel it.

**Feel check (2026-11-27 13:07 PST):** played it in Godot. It *feels the same*. MQ1 cleared.

---

## Entry #2: The Drag Compass, Reborn ✅🤖
**2026-11-27 13:13 PST**

The signature mechanic made the jump. Hold left click (normal) or right click (special), drag ↑ ↓ ← → (or don't, for neutral), then release to swing.

**What's in:**
- **The first-person hammer**, with the same model and all 10 swing poses (windup → strike) for every direction. It telegraphs toward your direction while you aim, and the head glows ember for specials.
- **The 35% aim camera:** while you hold a button, the same mouse motion picks the attack *and* still turns your view, just slower. This came from the playtest note in the prototype, where freezing the camera felt like a menu.
- **All 20 moves:** ground and air, normal and special. Air vs. ground is decided the moment you let go, and the on-screen name turns sky-blue and changes live if you jump or land mid-aim.
- **The faint compass:** just a soft arrow toward your direction, orange for specials, with the move name under the crosshair.
- **Swing timeline:** windup → active → recover, with the prototype's exact timings for every move set. The active window is where hits will land in MQ3.

**Aim parity test:** the same script of mouse drags, presses, releases and swing timing went through both versions. That included a jump mid-aim and a 500 px glitch spike, which both versions correctly ignored. All 13 checkpoints match: same direction picks, same move names (RIGHT SWEEP, COMET DIVE, JAB, GALE SWEEP ←), the same windup/active/recover phase on every tick, and the same camera angles to 4 decimal places (one differs by 0.0001 rad, from rounding).

**Bug caught:** the headless test has no hammer model, so the code that makes the hammer glow crashed it and froze every swing in windup. It's guarded now. It would never have shown up in the real game, but the tests have to run cleanly too.

**Next:** I check that aiming feels the same, then MQ3 makes the hits land.

**Feel check (2026-11-27 13:21 PST):** aiming *feels the same*. MQ2 cleared.

---

## Entry #3: Launch Physics & the Bot, a Fight That Plays Out Identically ✅🤖
**2026-11-27 13:34 PST**

Hits land now. This is the biggest checkpoint of the port: all the combat math plus the bot's whole brain.

**What's in:**
- **Damage % and knockback** for all 20 moves: launch speed = base + growth × damage, so high % sends you flying. Spikes (straight down off the edge), aerial knockback angles, and hitstun. Getting hit gives your recovery moves back.
- **Reach rules:** ground swings hit in a 70° cone in front of you, METEOR STOMP and COMET DIVE hit what's under you, SKY FLIP and UPDRAFT hit what's above you, and SPIN KICK hits all the way around.
- **Air specials move you:** UPDRAFT (recovery launch), WIND DASH, COMET DIVE and AIR BURST, including hanging in the air during the windup.
- **The bot, ported line by line:** it chases you but stops at the edge, follows you up onto platforms, picks the sweep that pushes you toward the nearest edge, spikes you when you're off-stage, telegraphs its swings, and recovers with a double jump plus UPDRAFT. It has the same body, visor and hammer, a floating damage % that heats up white → red, and a wobble while stunned.
- **Stocks, KOs and respawns** (with 1.5 s of safety after a ring-out), the HUD (your % and stocks bottom-left, the bot's top-right) and a red flash when you're hit.
- **Physics order:** the same as the prototype every tick: you move, the bot moves, then your swing resolves.

**The fight parity test:** a scripted auto-player fought the bot for 30 s in *both* versions. The bot's dice (which attack to pick, how long to wait) came from the same seeded random-number generator in each, so they should make identical choices.
- **First run:** the versions split after half a second, before anyone was hit. **Cause:** the prototype's bot starts the match standing (`grounded: true`), but mine started "in the air" for exactly one tick, so it accelerated slower for 1/120 s. That's the kind of drift a playtest would never pinpoint. Fixed in the game, not just the test.
- **Second run:** **identical fights.** 31 swings, 24 hits by the player and 2 by the bot in both versions. Damage %, stocks and KOs match at all 60 checkpoints. Positions stay within 1 cm for the first 27 seconds, then slowly drift to 30 cm as tiny rounding differences compound through dozens of launches (chaotic physics does that), without changing a single outcome.

**Looks:** the first real-window screenshot showed washed-out colours. **Fix:** plain tone mapping like the browser, no fog on the sky, and a fix for the sky colour going through gamma correction twice (each channel came out as exactly its value to the power 2.2, which gave it away). It now matches the prototype's sky. Saved as `screenshot_mq3.png`.

All three parity tests (movement, aim, fight) still pass, and the game boots clean.

**Next:** MQ4, juice and match flow: hit-stop, screen shake, trails, sound, and countdown → fight → results.

---

## Entry #4: Juice & Match, a Complete Game Loop in Godot ✅🤖
**2026-11-27 13:52 PST**

EDGEFALL in Godot is now a full game, not a tech demo: title screen → **3, 2, 1, FIGHT!** → 3 stocks each → **VICTORY / DEFEATED** with stats → click to play again. Esc pauses.

**Juice, ported:**
- **Hit-stop:** the world freezes for a beat on every hit, longer for harder ones (up to 0.14 s).
- **Screen shake:** stronger when *you* get hit, and on every KO. It shakes your view, never your aim.
- **Launch trails:** smoke puffs behind a launched bot, turning orange on really hard launches.
- **Sound, still with zero audio files:** every effect is synthesized in code from the prototype's exact recipes. Swing whooshes, hit thuds with a ringing crack on big launches, jump blips, the KO boom, countdown beeps, and a win or loss jingle.
- **Banner and results screen** in the prototype's style: gold VICTORY or red DEFEATED, with match time, hits, damage dealt, KOs, hardest launch and stocks left.

**Bugs and fixes:**
- **A hitch hiding in the sound system.** A sound test showed each effect took about 40 ms to synthesize. Hit sounds change with how hard the hit is, so the *first* time each strength of hit landed, the game would freeze for a couple of frames right at the moment of impact (the worst possible moment). **Fix:** a faster synthesis loop (one multiply per sample instead of a `pow()`), hit sounds grouped into steps of 3 m/s, and all 93 variants pre-rendered quietly one per frame while you're on the title screen (under 1 s total). After that, every hit plays straight from memory.
- **The "YOU WIN!" banner overlapped the VICTORY title** on the results screen. The banner now hides behind any overlay screen.
- **The bot showed up as a title screen in the hit screenshot**, because my screenshot mode treated every scene that wasn't "fight" as a menu.

**Tests (all passing):**
- **Match flow:** the countdown shows 3, 2, 1, FIGHT!. Attacks are locked during the countdown and after the match. Three bot KOs give VICTORY with all 6 stat rows. A rematch resets everything, and three ring-outs give DEFEATED.
- **Sound:** all 93 variants render with sensible lengths and levels.
- **Parity:** movement, aim and the 30 s seeded fight all still match the browser exactly.
- **Boot:** zero errors or warnings.
- **Screenshots:** `screenshot_launch.png` (a 134% bot flying off a GALE SWEEP with an orange trail and screen shake) and `screenshot_results.png`.

**Next:** the 🧑 side-by-side playtest, browser vs. Godot.

**Side-by-side playtest (2026-11-27 13:58 PST):** played the browser and Godot versions back to back, and it *plays the same*. **The port is verified: the feel survived the move.** MQ4 cleared.

---

## Entry #5: Past the Prototype, Controllers & a Real .exe ✅🤖
**2026-11-27 14:16 PST**

The first two things the browser version couldn't do well.

**🎮 Controller support** (Xbox layout; PlayStation and Switch pads map automatically):
- Left stick moves in **full 360°**, not just the 8 directions keys give you. Right stick looks, with a curve so small tilts give fine aim. A jumps, LB or L3 sprints, Start pauses.
- **The drag compass, translated:** hold **RT** (normal) or **LT** (special), **flick the right stick** to pick a direction, and release the trigger to swing. The direction locks on the flick, so the stick springing back to centre doesn't undo your choice. While aiming, the camera turns at 35%, exactly like the mouse version. A trigger tap with no flick is the neutral move.
- **A real pause system** for both input styles: A or a click starts and resumes, Start or Esc pauses, and alt-tabbing out now pauses instead of leaving you fighting blind.
- The keyboard path is untouched, so every parity test still holds.

**Controller test:** real joypad events fed into the running game. All 13 checks pass:
- A starts the match, and the countdown runs into the fight.
- The stick moves you 3.6 m in half a second, and an off-angle tilt moves you sideways, which proves it's analog.
- RT + flick right gives RIGHT SWEEP *even after the stick snapped back to centre*. LT + flick up gives SKYBREAKER. An RT tap gives JAB.
- A jumps. Start pauses and freezes the match clock, and A resumes.

**Bug caught:** the first test run showed every input landing a few steps late. That came from the headless test, not the game: injected events wait in a buffer until Godot's next main-loop pass, while the test counted physics ticks (several of which can run in one pass). Flushing the buffer after each event fixed the test.

**💾 A double-clickable Windows build** without downloading Godot's ~1 GB export templates:
- **`build/EDGEFALL.pck`** is the *entire game* (every script, the scene and settings) in **60 KB**.
- **`build/EDGEFALL.exe`** is a copy of the Godot runner. When a Godot executable finds a `.pck` with its own name beside it, it runs that game.
- **Proof:** I copied the two files into an empty folder far from the project and launched them. It booted straight into EDGEFALL and played the 134% launch shot (`screenshot_build.png`).
- **Trade-off:** the .exe is 181 MB because it's the full editor binary. Official export templates would cut it to roughly half and drop the editor. That's a later step (it needs a 🧑 OK to download).
- **`build_windows.ps1`** rebuilds it with one command.

**Full regression run:** movement parity, aim parity, the seeded fight (still identical to the browser), match flow, controller and sound all pass. The game boots with zero errors or warnings.

**Main Quest status:** EDGEFALL runs in Godot with the same movement, drag-compass attacks (ground and air), % knockback, recovery moves, bot and match flow as the browser version, and the side-by-side playtest says it *plays the same*. ✅ **The port is done.** Only MQ5's 🧑 call remains: what to polish first.

---

## 🏆 QUEST COMPLETE: EDGEFALL Lives in Godot
**2026-11-27 14:30 PST**

All 5 micro-quests are cleared. The browser prototype is now a Godot project that plays the same (proven by parity tests and a side-by-side playtest), with controller support and a double-click Windows build on top.

**Polish pick:** a second fighter, so matches stop being a mirror match. That becomes the next quest.
