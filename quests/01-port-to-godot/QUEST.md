# ⚔️ Quest: EDGEFALL, Port to Godot

**Started:** 2026-11-27 12:57 PST

*Move EDGEFALL from a one-file browser prototype into Godot 4, the engine it can ship on Steam with, without losing an ounce of the feel.*

## Main Quest (Definition of Done)
EDGEFALL runs in Godot 4 with the same tuned movement, drag-compass attacks (ground and air), % knockback, recovery moves, bot and match flow as the browser version, and I can't tell them apart in a side-by-side playtest.

## Ground Rules
- **The prototype is the spec.** Every tuned number (gravity −30, jump 13, air jump 12.5, the 35% aim camera, knockback curves, UPDRAFT 19, …) carries over exactly. Change the feel *after* the port, on purpose, never by accident.
- **Same physics, not Godot's built-in physics.** The custom platformer physics gets ported line by line, so it feels identical and runs the same on every machine. That's also the foundation for rollback netcode later.
- **Godot 4.7.2** (on the Desktop). The project lives in `Claudeco/edgefall-godot/`. The browser prototype stays untouched in `Claudeco/edgefall/`.

## Micro-Quests (Checkpoints)
*🤖 = Claude Code does it · 🧑 = needs you*

- [x] 1. **Arena & Feet:** ✅ Built, the parity test matches the browser to the millimetre, and the feel check passed ("feels same"). 🤖 Godot project, the floating stage with the same platform layout, first-person movement with the exact tuned numbers (walk/sprint, jump plus a double jump, air-speed cap, step-up, mouse-spike filter), ring-out and respawn. Plus a parity test proving Godot moves exactly like the browser version. 🧑 Open it in Godot, press F5, and say whether movement feels the same.
- [x] 2. **The Drag Compass, Reborn:** ✅ Built, the aim parity test matches on all 13 checks, and the feel check passed ("feels same"). 🤖 Hold/drag/release attacks with the 35% camera follow, the first-person hammer, and ground *and* air move tables with names on screen. 🧑 Check that aiming feels the same.
- [x] 3. **Launch Physics & the Bot:** ✅ Built; a seeded 30 s fight plays out identically to the browser (same hits, damage, stocks and KOs at all 60 checkpoints). ⏳ 🧑 Optional: fight it yourself. 🤖 Damage %, knockback, spikes, UPDRAFT / WIND DASH / COMET DIVE, the bot's AI (chasing, attacks, recovery) and the HUD. Sim-tested against the prototype's numbers.
- [x] 4. **Juice & Match:** ✅ Built, tested, and the side-by-side playtest passed ("plays the same"). 🤖 Hit-stop, screen shake, launch trails, sounds, and countdown → fight → results → rematch. 🧑 A side-by-side playtest: browser vs. Godot.
- [x] 5. **Past the Prototype:** ✅ Controller support (13/13 checks), a double-click Windows build (`build/EDGEFALL.exe` + `.pck`, rebuilt with `build_windows.ps1`), and the polish pick: **a second fighter**. 🤖 The first things the browser couldn't do well: controller support and a real Windows `.exe` build. 🧑 Decide what to polish first after that (art direction, a second fighter, or online play).

## Boss Fight (Biggest Risk)
**Feel drift.** The browser version ran its physics once per screen refresh, and Godot runs it on a fixed clock (120 times a second here), with different mouse handling underneath. Tiny differences in jump arcs, air control or mouse feel add up to "something's off" even when every number matches. Plan: a parity test that runs the same scripted inputs through both versions and compares positions frame by frame, so drift gets caught by numbers, not vibes.

## Loot Drop (Deliverable)
- **Working game:** an `edgefall-godot` project that plays like the prototype, plus a Windows build you can double-click.
- **Content:** a "porting my vibe-coded game to a real engine" post. It covers why Godot, how a prototype becomes a spec, and the parity test that proves the feel survived.
