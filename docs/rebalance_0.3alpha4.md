# Orebound 0.3alpha4 — pirate spawn rebalance

## Problem

Starter and core systems were tuned for constant combat:

- Sol opened with two or three hostiles already in the system.
- Core systems added a raider every 25–55 seconds.
- Core active cap was eight.
- Core had a 40% chance to spawn two raiders at once.

For a new player trying to mine 25 ore, refine iron, smelt steel and follow the
First Light chapters, the spawns interrupted every activity. Frontier systems
were tuned slower than the starter system, which inverted the intended risk
curve.

## New values

All values live in `data/balance.json` under `spawns` and are read by
`scripts/world/main.gd`.

| Area | Initial cap | Ambient interval | Active cap | Double chance |
| --- | ---: | ---: | ---: | ---: |
| Starter (Sol) | 1 | 90–150s | 3 | 0% |
| Other core systems | 3 | 60–100s | 5 | 20% |
| Frontier systems | 4 | 90–180s | 6 | 0% |
| War fronts | — | 35–60s | +3 over cap | 45% extra roll |

Sol is marked `"starter": true` in `data/systems.json`.

The initial hostile count also uses the new caps instead of the old
`1 + tier + risk + core_bonus` formula capped at 11.

## Why these numbers

- **Starter:** one initial raider and a 90–150s cadence gives roughly three
  minutes of quiet after the first fight. The cap of three keeps the starter
  belt from accumulating a fleet while the player is docked or mining.
- **Core:** 60–100s and cap five still makes core space live, but it is roughly
  half the old pressure and removes the burst-double-spawn pattern 80% of the
  time.
- **Frontier:** unchanged cadence and cap. Frontier remains the dangerous space.
- **War:** 35–60s instead of 18–34s. War fronts still escalate, but they no
  longer refill faster than the player can disengage and repair.

## Self-critique

The starter cadence is deliberately conservative. A player who ignores the
mining/refining steps and rushes the “destroy two raiders” objective may wait a
couple of minutes or should take a bounty/clearance contract for a dedicated
pack. Keeping the old fast cadence and merely lowering the cap still produced
constant interruptions, because the next spawn arrived before the player could
finish a refine job. The chosen trade-off favours progression and readable story
pacing.

No economy, progression or combat-stat multipliers changed. Bounty rewards,
salvage and enemy hull/damage remain at their prior values.
