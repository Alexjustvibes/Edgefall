# ⚔️ Quest: EDGEFALL, The Wizard-Ranger

**Started:** 2026-11-27 14:45 PST
*(Previous quest, the port to Godot, is archived in `quests/01-port-to-godot/`.)*

*EDGEFALL's second fighter: a wizard who fights like a ranger. His left hand does the close-up work (a curved dagger, a spell tome, icicles and fireballs) and the wand in his right hand casts the specials.*

## Main Quest (Definition of Done)
I can pick the Wizard on the title screen and play a full match with his whole moveset (5 ground normals, 4 aerials, 5 specials including the grab-and-throw and the explosion-missile recovery), and he feels different from the hammer fighter but fair against the bot.

## The Wizard's Moveset (the spec)
*Left hand = normals. Wand (right hand) = specials. Same buttons and drag directions as the hammer.*
*Base kit: **float**. Hold jump in the air and he drifts down slowly for up to 1 s per trip into the air.*

| | Ground normal (left click) | Air normal (left click) | Special (right click, ground & air) |
|---|---|---|---|
| **tap** | Dagger stab (short, quick) | **Arcane pop:** a little explosion out at range | **Water stream:** a long-range poke |
| **↑** | **Fireball:** short range, fired up at ~70° | **Mana burst:** short blast that pops them upward | **Blast-off:** an explosion at his feet launches him like a missile wherever the camera points (his recovery) |
| **↓** | **Icicles** burst out of the ground | **Mana shot** straight down (the recoil pushes him forward and floats him briefly) | **Grasping Hand:** targets your opponent; a mark follows them, then a hand erupts out of the stage under them (even mid-air). Hold for ~1 s to combo, or throw with right click + a direction |
| **←** | Tome smack (very fast) | **Rippling fire blast ←** (more range) | **Thunder ball:** floats slowly and lingers a long time |
| **→** | Tome smack (very fast) | **Rippling fire blast →** (more range) | **Magic missile:** homes in, but slow enough to dodge if you pay attention |

**Assumptions (change anytime):** air specials are the same as the grounded ones. The throw direction uses the drag compass. The dagger is an original curved blade (not copied from any existing game). The bot stays the hammer fighter for now, so you fight it *as* the Wizard. Weight and speed start like the hammer's, and balance gets tuned in MQ5.

## Micro-Quests (Checkpoints)
*🤖 = Claude Code does it · 🧑 = needs you*

- [x] 1. **Fighter Select & the Wizard's Hands:** ✅ Built, tested (hammer regression clean), and the feel check passed ("feels good"). 🤖 Turn moves into per-fighter data (the hammer is unchanged, and its parity tests prove it), add a fighter choice on the title screen, and build the Wizard's first-person rig: visible left hand, wand, curved dagger, tome. Plus his melee normals: dagger stab, tome smacks and the dagger air poke. 🧑 Pick him and say how the hands and melee feel.
- [x] 2. **Spellbook I, the Left Hand:** ✅ Built, tested, tuned from playtest notes (ARCANE POP, MANA SHOT recoil, float), and the feel check passed ("feels good"). 🤖 A projectile system, then the fireball (70°), icicles from the ground, the mana burst and mana shot, and the rippling fire blasts. 🧑 Feel check.
- [x] 3. **Spellbook II, the Wand:** ✅ Built, tested, tuned (no cap on thunder balls or missiles, missiles bounce once) and signed off ("go MQ4"). 🤖 Water stream, thunder ball, homing magic missile, and the blast-off recovery toward wherever you're looking. 🧑 Feel check, especially blast-off as recovery.
- [x] 4. **The Grasping Hand:** ✅ Built, tested (16/16), redesigned to target the opponent and erupt from the stage under them, and the feel check passed ("feels good"). 🤖 A delayed summoned grab with hold (~1 s combo window) or throw (right click + direction), with the bot able to be held, thrown, and to break free. 🧑 Feel check.
- [x] 5. **Balance & Ship:** ✅ Balance sim built, bot made projectile-aware (Wizard matches only), TOME SMACK end-lag tuned, .exe rebuilt, and the final playtest verdict is in ("fair"). 🤖 Simulated Wizard-vs-bot matches to tune damage, knockback and timings until it's fair, then rebuild the `.exe`. 🧑 The final playtest verdict.

## Boss Fight (Biggest Risk)
**The Grasping Hand.** Every system so far assumes a fighter is either free or in hitstun. A grab adds a third state (*held*) that touches everything: the bot's AI, knockback, KOs while held, ledges, invulnerability, a throw direction picked mid-grab, and what happens if the hand whiffs. Projectiles are new too, but they're simpler (things that fly and hit). The grab is where the weird bugs will live, so it gets its own checkpoint and its own tests.

## Loot Drop (Deliverable)
- **Working game:** a selectable Wizard-Ranger in EDGEFALL with the full moveset above, playable against the bot, plus a fresh Windows build.
- **Content:** a "designing a wizard for a first-person platform fighter" post. It covers translating a character idea into 14 moves on a drag compass, projectiles in first person, and taming the grab.
