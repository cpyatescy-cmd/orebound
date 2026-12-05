# Orebound 0.1alpha — balance pass

This pass moves the core tuning into `data/balance.json` and applies a broad
economy, progression, combat and mining adjustment. It is meant to be the first
pass of the alpha, not a final economy.

## Design targets

- The first 30 minutes should fund the first refit without requiring a lucky
  high-value rock.
- The first hour should reach the Prospector or an outpost, but not both.
- Mid-game costs should rise faster than raw ore income, so contracts, refining
  and factory output matter more than mining volume alone.
- Combat should be slightly more threatening and slightly more rewarding.
- Mining View should remain the best active-income loop, but not so far ahead of
  hauling/contracts that those systems become irrelevant.

## Changes

| Area | Before | After | Why |
| --- | --- | --- | --- |
| Starting credits | 250 | 300 | Cover the first fuel/refit without a forced sale |
| Contract reward | 1.0x | 1.12x | Offset longer contract windows and higher costs |
| Contract time limit | 1.0x | 1.12x | Less punishing while learning the new mining loop |
| Ship cost | 1.0x | 1.15x | Keep hull upgrades meaningful across the first hours |
| Module cost | 1.0x | 1.12x | Slow trivial module stacking |
| Hull upgrade cost | 1.0x | 1.18x | Upgrades remain a real credit sink |
| Factory module cost | 1.0x | 1.10x | Outposts should not pay back instantly |
| Upkeep | 1.0x | 1.10x | Officers/haulers/factories have a real operating cost |
| Bounty reward | 1.0x | 1.12x | Combat remains a viable alternative to mining |
| Salvage amount | 1.0x | 1.06x | Slight compensation for tougher enemies |
| Enemy HP | 1.0x | 1.06x | Mid/late fights last a little longer |
| Enemy damage | 1.0x | 1.06x | Shields and armour matter more |
| Asteroid patch richness | 1.0x | 0.92x | Offset the multi-patch total-ore increase |
| Mining extraction rate | 1.0x | 1.0x | Preserve the tuned Mining View feel |
| Volatile heat rate | 1.0x | 0.95x | Slightly more forgiving venting window |

All multipliers are data-driven in `data/balance.json`, so a future pass can tune
without touching code.

## Self-critique

1. **Starting credits are not the real problem.** The new Mining View already
   slows the first loop through scanning and aiming, so +50 credits mainly
   removes the “stranded with no fuel” failure. If playtests show the first hour
   is still tight, the next lever should be contract availability, not more
   starting cash.
2. **Contract rewards and time both went up.** This is deliberate: a longer
   window makes learning the new mechanic less punishing, while +12% reward
   keeps the credit-per-minute roughly flat. The risk is that contracts become
   overpaid relative to mining; contract slots and faction requirements still
   cap the channel.
3. **Cost increases may only bite the mid-game.** +15% ship cost is noticeable
   at the Prospector/Hauler step, but the Wraith/Sovereign costs are already high
   enough that the multiplier is mostly cosmetic there. This pass does not claim
   to fix long-run progression.
4. **Combat +6% is intentionally small.** It is enough to make a second shield
   module attractive, but not enough to turn the early game into a wall. The
   risk is that it is too small to matter; if so, the next pass should increase
   enemy *tier scaling* or add AI pressure, not just multiply base HP.
5. **Mining richness −8% does not fully offset multi-patch totals.** A
   three-patch rock still carries about +44% total ore over a one-patch rock
   before patch variance. That is intentional; target switching and volatile
   pauses are the cost. If three-patch rocks dominate the first hour, lower the
   per-extra-patch bonus instead of reducing all rocks.
6. **Upkeep +10% can feel punitive for idle fleets.** It is meant to make
   haulers/officers an active decision, but players who park at a station may
   see credits drain. A later pass could add a “mothball” or reduced idling
   upkeep state.
7. **No skill or research cost changes.** The progression gates are still mostly
   skill/research-shaped, not cost-shaped. That keeps the alpha learnable but
   leaves a known pacing risk: a player with a good mining route can still
   outrun the intended research cadence.
8. **Mobile scaling and rebalancing interact.** The 1280×720 mobile surface and
   larger touch targets make the game readable, but the Mining View’s pause
   removes travel risk. Combat/hostile entry checks and the small HP bump are
   the current counterweights, not a full answer.
