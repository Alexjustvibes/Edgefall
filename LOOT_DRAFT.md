# 🎁 LOOT DRAFT: EDGEFALL (one day of vibe-coded game dev)

*Source: `edgefall/DEVLOG.md` (browser prototype), `quests/01-port-to-godot/DEVLOG.md` (the Godot port), `DEVLOG.md` (the Wizard-Ranger + split screen). Everything below happened on 2026-11-27, 11:36 → 19:15.*

---

## 1. Community Chat Drop (Discord / Substack Chat)

> Spent one day vibe-coding a game I've never seen anyone make: a **first-person platform fighter** where you *drag the mouse* to aim your attacks, Smash-style knockback but Chivalry-style swings. By the end of the day it had been ported from a browser prototype to Godot, had a second fighter I designed (a wizard who fights like a ranger: homing missiles, thunder balls, and a giant hand that erupts out of the stage to grab you), and local split screen that I tested on the TV with a friend. Favorite bug: the bot learned to use its recovery move… then waited too long, sank, and flew **straight into the underside of the stage** and died. Every. Single. Time. 💀 Hardest one: my wizard took **zero** hits in 8 simulated matches, and it turned out not to be his stats at all. The bot couldn't *see* projectiles. **Question for the builders:** when your thing is "too strong," how do you tell whether to nerf it or make the opposition smarter?

---

## 2. Substack Post Draft

# I Vibe-Coded a First-Person Smash Bros in One Day. Then I Made It Real.

*(alt titles: "The Prototype Is the Spec" · "Don't Nerf the Wizard" · "How I Built a Fighting Game Without Writing Code")*

```
╔══════════════════════════════════════════╗
║  TRANSMISSION INCOMING                   ║
║  > build: EDGEFALL                       ║
║  > time:  ~8 hours, one sitting          ║
║  > code written by me: 0 lines           ║
║  > calls made by me: all of them         ║
╚══════════════════════════════════════════╝
```

I've played video games my whole life. I used to be the guy who *only* played them. Big ideas, zero output.

So here's the flip: this time I made one.

Not a tutorial clone, either. A game I've genuinely never seen: **a first-person platform fighter.** Think Smash Bros knockback, where the more damage you take the farther you fly, until you get launched off the stage. Except you're in first person, and your attacks work like Chivalry 2: you **hold a mouse button and drag** up, down, left or right to choose the swing, then let go.

I didn't write the code. Claude Code did. I was the architect: I made every call, killed every bad idea, and playtested every checkpoint. English is a programming language now. Let me show you what that actually looks like, mess included.

---

### The problem I set out to solve

Two problems, really.

**The game problem:** does click-drag-release *feel* good in first person? Everything else in a platform fighter (damage %, knockback, ring-outs) is well-understood math. The drag mechanic is the one thing nobody had already solved for me. If it felt clunky, the whole idea was dead.

**The builder problem:** can a generalist with no CS degree take a weird game idea from "what if" to "my friend and I are playing it on the TV" in a day? Not a mockup. A real build, in a real engine, that you double-click to play.

[INSERT SCREENSHOT: the first browser prototype: floating stage, first-person hammer, red training dummy]

---

### How the build actually went

I ran it as a quest: small checkpoints, each one playable, each one ending with *me* playing it and saying "go" or "this feels wrong."

**Hour one: the browser prototype.** Three.js, a single HTML file. Floating arena, WASD, double jump, fall off and you lose a stock. First real bug: the jump was so weak the side platforms were *unreachable*. A double jump topped out at 3.1 m and the platforms sat at 4.5 m. Easy fix, but it's the kind of thing you only catch if you actually measure.

**Then my first bug report as a "player":** *"it teleports me around sometimes."*

This is where I learned the most valuable trick of the whole day. Claude didn't guess. It **simulated 15 minutes of random play in a few seconds** and flagged every frame where I jumped position. That found a real bug: holding a direction in the air **accelerated you forever**, and one test run had me flying 30 m/s sideways. The second cause was a known Chrome-on-Windows mouse glitch that throws a huge one-frame jump at your camera. Two different bugs wearing the same symptom. I would never have found the physics one by playing.

[INSERT SCREENSHOT: the drag compass mid-aim, hammer leaning into a swing]

**The drag compass.** The first version froze the camera while you aimed, which seemed obvious: the mouse can't steer the camera *and* pick the attack, right?

It felt like picking from a menu. I hated it.

My call: let the camera keep following, just slower. **35% speed.** The same mouse motion turns your body a little *and* picks the swing, like a real swing. That one number is the soul of the game, and it came from a gut feeling in a playtest, not from a spec.

**Launch physics, the bot, juice.** Damage % that heats up white → red. Knockback that grows with damage. A sparring bot with a telegraphed swing so you can read it. The first bot was a monster: it KO'd a player standing still at **28%**, and a crude auto-player lost 14 stocks to 7. We added friction, a longer tell and a wider stage. Then hit-stop, screen shake, smoke trails, and **every sound effect synthesized from code**, with zero audio files.

Then aerials, because Smash changes your moves in the air. And my favorite bug of the day:

> The bot learned to use UPDRAFT, its recovery move. But it waited until it was *below* the stage lip, sank during the windup, and launched itself **directly into the underside of the stage**. Every time. It recovered 0 out of 5 launches. Fix: hang in the air while the move charges, and recover earlier. Then it was 5/5.

[INSERT SCREENSHOT: a 116% dummy getting uppercut into the sky]

---

### Making it real: the Godot port

The browser version proved the idea. But a *real* game, the kind you put on Steam someday, needs a real engine. I picked **Godot 4**: free, no royalties, exports everywhere, and everything is text files an AI can work in.

Here's the rule I set: **the prototype is the spec.** Every tuned number carries over exactly. The feel only changes on purpose, never by accident.

How do you *prove* the feel survived? You don't eyeball it. We ran the **same scripted 3 seconds of input** through both versions and compared positions frame by frame. All 12 checkpoints matched **to the millimetre**.

Then we did it for a whole fight: a scripted player vs the bot for 30 seconds, with the bot's dice seeded the same in both. First run: the versions split apart after *half a second*, before anyone got hit. The cause? The browser bot started the match standing, and the Godot bot started "in the air" for exactly **one tick, 1/120th of a second**. Fixed that, and the two fights played out identically: same 31 swings, same 24 hits, same KOs.

A playtest would never catch a 1/120 s difference. A test caught it in one run.

[INSERT SCREENSHOT: Godot version, 134% bot launched with an orange smoke trail]

Other friction from the port, because it's never clean:
- **The colors were washed out.** The sky was getting gamma-corrected twice. The tell: each color channel came out at *exactly* its value to the power 2.2.
- **A hidden hitch in the sound system.** Each synthesized sound took about 40 ms to build, so the *first* time each strength of hit landed, the game would freeze for a couple of frames at the moment of impact. The worst possible moment. Fix: build all 93 sound variants quietly while you're on the title screen.

Then the stuff the browser couldn't do well: **controller support** (hold a trigger, flick the right stick to pick the direction, and the direction locks even when the stick snaps back to center) and a **double-click Windows .exe**. The whole game is a 60 KB file.

I played them side by side. Verdict: *plays the same.*

---

### The Wizard-Ranger (the part I'm proudest of)

A fighting game with one fighter is a mirror match. So I designed a second one myself.

**A wizard who fights like a ranger.** His left hand does the close work: a curved dagger, smacks with a spell tome, icicles out of the ground, a fireball fired up at 70°. The wand in his right hand casts the specials: a water-stream poke, a slow thunder ball that hangs in the air, a homing magic missile you *can* outrun, an explosion at his feet that launches him wherever he's looking (his recovery), and the **Grasping Hand**.

[INSERT SCREENSHOT: the Wizard's first-person view: curved dagger left, wand right]

The big question: could the same drag compass carry a completely different fighter, with projectiles, a grab and a camera-aimed recovery, and *no new controls*?

Yes. And my playtests shaped him as much as the code did:
- "Air neutral should be a ranged poke, not a dagger poke." → **Arcane Pop**, a little explosion out at range.
- "Mana shot should push me forward and float me." → recoil.
- "He should be able to float if he holds jump." → part of his base kit now.
- "Uncap the thunder balls and missiles." → done. "And make the missiles bounce off the ground once." → done.

Every one of those was a sentence from me and a build from Claude, tested and back in my hands in minutes.

[INSERT SCREENSHOT: Rippling Fire flying at the bot / Thunder Ball crackling toward the bot]

**The Grasping Hand** was the boss fight of the quest. You cast it, a glowing mark follows your opponent across the stage, and then a ghostly hand **erupts out of the stage underneath them** (even if they're in the air) and holds them. Combo them, or throw them toward the edge.

The first version got it wrong, and *I* had to catch it: it locked the mark where they stood when you cast, so they could just walk off it. I explained how the move is supposed to work. The test then proved why the first version was wrong: the bot walks at 7.2 m/s, so it was 3 m away from the mark **every single time**. The grab whiffed against anyone moving.

[INSERT SCREENSHOT: the Grasping Hand holding the bot mid-air, "HOLDING!" on screen]

---

### Don't nerf the wizard

This is the part I'd tell every builder.

We built a **balance sim**: auto-players fight full matches against the bot, 8 seeded matches as each fighter. The hammer won 8/8 and took about 3 hits a match. The Wizard won 8/8 and took **zero**.

The obvious move is to nerf the wizard. So we tried it: slowed him down, added missile end-lag, cut missile damage and knockback.

He still took zero hits. The matches just got longer: 61 seconds became **143**.

So we stopped guessing and **instrumented an actual match**. The truth: the bot didn't know projectiles existed. It walked straight into every missile, got knocked back, and walked in again. Nerfing the wizard until a dumb bot could touch him would have gutted the character I designed, for nothing. **All three nerfs got reverted.**

So we made the bot smarter instead. It reads incoming spells, sidesteps them most of the time, zig-zags on the approach, and walks around thunder balls. And he *still* took zero hits.

Instrument again. This time: **35 of 37 bot swings whiffed.** They weren't blocked. The wizard backed off during the bot's telegraph, every time. That's legitimate spacing, so the bot needed an answer: a lunge, a dash attack when you retreat. The digging also turned up one real wizard problem: the tome smack was a spammable "get off me" button, so it got more recovery time (but kept its instant startup, because I wanted it *fast*).

Final numbers: both fighters win 8/8 with similar match lengths. The wizard still takes fewer hits, because he's a zoner, and that's his identity.

Then the only test that matters: I played him against the smarter bot. **Fair.**

---

### The bonus round: split screen on the TV

One more ask: *"Let's make it split screen so I can test it on one TV with my friend. They play on their controller, I play on the computer."*

Top half is me on keyboard and mouse, bottom half is my friend on the controller. Separate inputs, separate HUDs, and full bodies so you can actually *see* each other swing.

The screenshot caught one last bug: **neither of us could see our own hands.** A half-height screen keeps its width, so it loses vertical view (about 40° instead of 80°), and the hands sat below the bottom edge. We lifted them into view.

We played it on the TV. Verdict: *works great.*

[INSERT SCREENSHOT: split screen, Wizard on top seeing the Hammer fighter, Hammer on the bottom seeing the Wizard]

---

### Lessons for other builders

**1. You're the architect. Act like it.** I didn't write a line of code, but every important decision was mine: "the camera should follow slower," "uncap the missiles," "no, the hand comes up *under them*." The AI builds. Your taste decides what's good. That's the job now.

**2. Simulate what you can't play.** Fifteen minutes of random input in a few seconds found a bug I'd never have hit by hand. A seeded 30-second fight found a difference of 1/120 of a second. Your hands are for feel; tests are for truth.

**3. The prototype is the spec.** When you move to a "real" tool, don't re-tune from scratch. Port the numbers and *prove* they survived. Feel is fragile. Protect it with numbers.

**4. Measure before you nerf.** "Too strong" is a symptom, not a diagnosis. Twice the real cause was something else entirely: a bot that couldn't see spells, then a bot whose swings whiffed against someone backing away. The cheap fix would have wrecked the thing I cared about most.

**5. The playtest verdict is the only one that counts.** Every checkpoint ended with me playing it and saying "feels good" or "this is wrong." Simulations got the game to *fair on paper*. Me and a friend on a couch decided it was *fun*.

---

### What's next

EDGEFALL now has two fighters that play nothing alike, a bot that fights back, controller support, split screen, and a Windows build you double-click. Next up: art direction, more fighters, maybe online play.

The bigger point isn't the game, though. A year ago I was the guy with big ideas who played video games instead of making anything. Today I made one, and I had more fun building it than I've had playing most games.

Jack of all trades, master of none, oftentimes better than a master of one.

**If you're building something weird with AI, come show it off in the Second Renaissance Community.** I want to see it, bugs and all.

[INSERT LINK: Second Renaissance Community]
[INSERT CLIP: 20–30 s gameplay: drag-swing → launch → Grasping Hand → split-screen KO]

---

### 📸 Screenshot checklist (files already in the project)
| Placeholder | File |
|---|---|
| Godot launch shot (134% bot, orange trail) | `edgefall-godot/screenshot_launch.png` |
| Results screen | `edgefall-godot/screenshot_results.png` |
| Wizard first-person view | `edgefall-godot/screenshot_wizard.png` |
| Fighter select | `edgefall-godot/screenshot_wizard_select.png` |
| Rippling Fire | `edgefall-godot/screenshot_rippling_fire.png` |
| Icicles | `edgefall-godot/screenshot_icicles.png` |
| Thunder Ball | `edgefall-godot/screenshot_thunder_ball.png` |
| Magic Missile | `edgefall-godot/screenshot_magic_missile.png` |
| Grasping Hand mark / hold | `edgefall-godot/screenshot_grab_mark.png`, `screenshot_grab_hold.png` |
| Split screen | `edgefall-godot/screenshot_split_screen.png` |
| Browser prototype, drag compass, uppercut | *not saved: capture from `edgefall/index.html` in Chrome* |
| Gameplay clip | *record one: none exists yet* |
