# Mining overhaul — balance critique

This pass moves asteroid mining from a hold-to-drain world action into a scan-first,
multi-patch Mining View. Below is a critique of the design choices and the tuning
currently in the build.

## What was implemented

- Asteroids spawn 1–3 distinct ore patches.
- Size scales with patch count and total richness:
  - 1 patch = small rock
  - 2 patches = medium rock
  - 3 patches = large rock with separated deposits
- Composition is hidden until scanned with `R`; scan snapshots persist in the save.
- `E` opens the Mining View near a rock.
- The Mining View renders a rotating asteroid, mouse/touch-aimed laser, live patch
  depletion, cargo and a composition list.
- Extracting every patch implodes the rock and clears it from the world.
- Volatile patches build pressure while fired; releasing the beam vents safely.
- Mining View entry is blocked in combat and when hostiles are within 1200 m.
- Ship mining stat, mining multiplier and asteroid hardness all scale extraction.

## Balance risks and critique

### 1. Scanning is free and instant

Scanning currently costs only the time to press `R`. That makes information almost
free. The intended loop is still readable because scanning is range-limited and
because unscanned rocks can be mined blind. **Risk:** players will always scan, so
the choice is not meaningful. **Mitigation for a later pass:** a 1–2 second scan
hold, or a scanner cooldown, would make information an actual decision. For alpha,
instant scanning keeps the new mechanic learnable.

### 2. Mining View pauses the world

Pausing makes the view readable and is necessary for precise aiming, but it also
removes danger. **Risk:** players can escape a nearby spawn by entering the view.
**Mitigation applied:** entry is blocked while in combat and when a hostile is within
1200 m. **Remaining risk:** a hostile can spawn immediately after entry because the
world is paused; the player still has to leave eventually, but the pause is a safe
window. If mining becomes too safe, use a non-pausing view or a visible “mining
lock” timer in a later pass.

### 3. Multi-patch richness inflation

A three-patch rock contains more total ore than a one-patch rock (`1.56x` total
before patch variance). This is intentional: larger rocks should feel worth the
extra aiming. **Risk:** if total ore scales faster than extraction time, large rocks
become strictly better. **Current counterweight:** each patch must be targeted
separately, the view adds target-switching time, and volatile patches force pauses.
Ore per minute is therefore lower than the raw total suggests. Keep an eye on
three-patch rocks in the first hour; if they dominate, reduce the count bonus from
`+28%` per extra patch to `+18%`.

### 4. Mining rate and ship progression

The view starts at `11 units/sec`, with the ship’s `mining_rate`, mining skill/module
multipliers and asteroid hardness applied. The old world hold-to-mine rate was `9`.
The new base is slightly higher, but scanning and target switching consume the
difference. **Risk:** a high-mining ship with officers could strip a three-patch rock
very quickly. **Mitigation:** hardness from the highest-value patch keeps rare rocks
slower; the rate is per patch and cargo-limited.

### 5. Volatile pressure is avoidable

The heat gauge fills in roughly two seconds of continuous fire and vents when the
beam is released. This gives the player the requested chance to be careful.
**Risk:** optimal play is simply pulse-fire, making volatility a minor nuisance.
**Current cost:** an ignored pocket deals about 10 hull damage and can repeat.
**Later option:** increase burst damage but add a small yield bonus for deliberately
venting a pocket, turning the hazard into a risk/reward decision.

### 6. Blind mining still reveals patch positions

Unscanned rocks show dark patch silhouettes in the Mining View, so players know
where to aim but not what they will get. **Risk:** this leaks some information and
lets players farm volatile pockets blind. **Why it is acceptable:** the physical
deposit is visible on the rock; the scan sells the identity, rarity and volatile
warning, not the geometry. If the leak proves too strong, hide patch positions
entirely until scanned.

### 7. Cargo pressure

A three-ore rock can fill an early 60-unit hold with several item types. That is
good for trade variety but can feel punishing on the first run. **Current safety:**
the Mining View shows cargo and blocks further extraction when full. **Later
option:** raise the starting hold slightly, or let the view jettison low-value ore.

### 8. Partial depletion is not saved

Scanned composition persists, but a partially mined asteroid resets to full when the
system is rebuilt. This is pre-existing behaviour, now more visible. **Risk:** it
rewards leaving and re-entering a system to refresh a rock. **Mitigation:** full
depletion and respawn timers are still saved, so the main economy loop is stable.
Saving per-patch remaining amounts is the next persistence step if partial mining
becomes common.

### 9. UI clarity

The composition panel, patch bars and heat gauge make the loop readable. The main
risk is that the Mining View is a modal overlay, so new players may not realize
`E` opens it. The HUD prompt and First Light dialogue now say “mining view” instead
of “mine”, and the station HUD help line was updated. The Mining View has explicit
LEAVE and SCAN buttons for touch players.

## Tuning knobs

| Knob | Current | Use |
| --- | --- | --- |
| `EXTRACT_RATE` | 11/s | global extraction speed |
| Patch count | 58% / 28% / 14% | small / medium / large frequency |
| Count richness bonus | +28% per extra patch | large-rock reward |
| Volatile heat rate | ~0.48/s | time before outgassing |
| Volatile vent rate | 0.62/s | how forgiving release is |
| Burst damage scale | 0.58 | hull cost of ignoring pressure |
| Hostile entry radius | 1200 m | mining safety |
