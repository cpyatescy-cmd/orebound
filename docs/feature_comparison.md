# Orebound feature comparison and gap list

This pass compares Orebound against online science-fiction mining/economy games and their
established feature sets, then records what was added to the build.

Reference games:

- **EVE Online** - regional markets, limit orders, industry jobs, corporations, insurance,
  contracts, exploration, territory and a fully persistent shared universe.
- **Elite Dangerous** - galaxy-wide market data, trade routes, mission boards, ship loss and
  rebuy, squadrons, exploration and multiplayer.
- **No Man's Sky** - seamless multiplayer sessions, base building, crafting, trading,
  discoveries and fleet expeditions.
- **Star Citizen** - mining modes, refinery yield, cargo, player contracts, organisations and
  ship insurance/claim timers.
- **X4: Foundations** - living NPC economy, station construction, logistics fleets, trading
  orders and faction warfare.
- **Astrox Imperium / Starsector** - single-player benchmarks for mining, fitting, colonies,
  fleet command, bounties and exploration.
- **Vendetta Online / Dual Universe / Starbase** - smaller online sandboxes with mining,
  manufacturing, player organisations and territory.

## Feature matrix

| Feature | Reference standard | Before this pass | This build |
| --- | --- | --- | --- |
| Asteroid mining and depletion | EVE, Elite, Star Citizen | Yes, with finite rocks and belts | Yes |
| Ore/refining chains | EVE, X4, Star Citizen | Yes, real industrial chemistry | Yes |
| Local reactive markets | EVE, Elite, X4 | Yes, NPC stock and price pressure | Yes |
| Regional price comparison | Elite, EVE | Trade planner and price history | **Expanded** with a remote market board |
| Limit order book | EVE, Elite | No, instant buy/sell only | **Added** - bids/asks, escrow, partial fills, cancellation |
| Broker fees / market sinks | EVE, Elite | No | **Added** - 2% fee, minimum 2 cr, order slots |
| Player factories and production grids | X4, Factorio | Yes | Yes |
| Ship loss and risk | EVE, Elite | Hull breach kept the ship | **Added** - non-starter hulls are destroyed and replaced |
| Ship insurance / rebuy | EVE, Elite, Star Citizen | No | **Added** - premium, one-shot payout, starter hull exempt |
| Multiplayer host/join | EVE, Elite, NMS | Eight-player host/client scaffold | Yes |
| Text chat and direct messages | EVE, Elite, NMS | No | **Added** - sector chat, `/w`, `/who`, `/leaderboard`, `/me` |
| Leaderboards | EVE, Elite, NMS | Score state only | **Added** - sorted session leaderboard in Fleet and chat |
| Player-to-player secure trade | EVE, Elite, NMS | No | **Added** - host-brokered credit/cargo trades with escrowed assets |
| Corporations / guilds / shared bank | EVE, Elite, NMS | No | **Added** - tags, invites, roles, shared credit bank and corporation chat |
| Player-posted contracts with escrow | EVE, Elite, Star Citizen | NPC contracts only | **Added** - supply contracts with host escrow, accept/deliver/cancel |
| Shared player order book | EVE, Elite | Local NPC limit orders only | **Added** - host-owned escrowed buy/sell book with crossing-order matching |
| Manufacturing job queue | EVE, X4, Star Citizen | One timed job at a time | **Added** - active job plus five queued jobs, saved and resumed |
| Planetary / colony industry | EVE, NMS, X4 | Planets are visual only | **Added** - one colony per planet, three tiers, deterministic ore shipped to storage |
| Fleet formations and commands | EVE, X4, Starsector | Officers, escorts and haulers | **Added** - wedge/line/echelon/box formations with screen/attack/hold orders |
| Autopilot multi-jump routes | Elite, EVE | Single jump from the star map | **Added** - saved waypoint routes; autopilot flies to the portal and folds through each system |
| Territory / sovereignty | EVE, Dual Universe | Asteroid claims and outposts | **Added** - corporation influence, system control and a controlled-system jump discount |
| Server-authoritative shared economy | EVE, Dual Universe | Host relays movement only | Deferred - infrastructure work |
| Persistent cloud saves / matchmaking | EVE, NMS | Local saves and LAN invites | Out of scope by design |

## Missing-feature list

### Implemented in this pass

1. **Persistent limit-order exchange**
   - Buy and sell limit orders with price and amount.
   - Credits or cargo held in escrow until fill or cancellation.
   - Partial fills against the NPC exchange when the order is marketable.
   - Order slots scale with Contract Broker / Trade Mastery.
   - Orders and sequence numbers survive save/load.
2. **Broker fees and exchange slots**
   - 2% notional fee with a 2 cr minimum.
   - Fees are a credit sink and are not refunded on cancellation.
3. **Remote market board**
   - Every discovered system shows buy, sell, stock and trend for the selected commodity.
   - Margin versus the current system is highlighted.
4. **Real ship loss and hull insurance**
   - Non-starter ships are destroyed on hull breach; a Kestrel is issued.
   - Cargo is still lost.
   - Insurance costs 8% of hull value and pays 55% once.
   - The starter Kestrel is self-insured, so insurance cannot be farmed.
5. **Online social layer**
   - Sector chat with `T`, Enter to send and Esc to cancel.
   - `/help`, `/who`, `/leaderboard`, `/w <pilot> <text>` and `/me <action>`.
   - Host relays chat; clients receive sanitised messages.
   - Fleet tab lists online pilots and the session leaderboard.
   - `/api/orders` and `/api/chat` expose exchange and social snapshots.

### Next priorities

1. Server-owned economy ticks and persistent player factories.
2. Faction-level territory conflict and sovereignty beyond corporation influence.

### Implemented in this pass (server ledger, colonies, fleets, routes and queues)

- A host-authoritative social ledger that runs on player hosts and dedicated servers,
  with a local fallback for single-player.
- Corporations with tags, invites, roles, a shared credit bank and corporation chat.
- Player-posted supply contracts with escrowed rewards and host-side delivery clearing.
- Secure pilot trade: the host escrows the buyer's credits and the seller's cargo,
  then clears the swap atomically.
- A host-owned shared order book with escrowed buy/sell orders and crossing-order matching.
- Corporation territory influence: fortify systems, control the highest-influence system,
  and gain a 10% jump discount there.
- A persistent manufacturing queue: the active job and up to five queued jobs survive
  save/load.
- Planetary colonies: one colony per planet, three upgrade tiers, deterministic ore
  selection and passive delivery into station storage or the factory delivery point.
- Fleet formations and standing orders: wedge, line, echelon and box slots with screen,
  attack and hold behaviour.
- Multi-jump route plotting: queue discovered systems, save the route, and let the
  autopilot fly to the portal and fold through each waypoint.

### Deliberately out of scope

- Cloud saves.
- Central matchmaking, NAT traversal and a public server browser.
- A fully authoritative central economy with anti-cheat.
- Voice chat and recorded music.

## Balance review after the new features

- **Order fees:** 2% with a 2 cr floor. Small orders pay a larger proportional fee, which
  discourages order spam. Cancelling does not refund the fee, so place-and-cancel loops lose
  credits.
- **Order fills:** orders fill in 12% chunks every 8 seconds, only while the player is in the
  order's system. Marketable orders fill quickly; orders more than 2% away from the NPC
  quote remain resting until prices move.
- **Escrow:** buy orders reserve credits at the limit price. If the NPC ask is better, the
  difference is refunded at fill time. Sell orders reserve cargo and pay the better of the
  limit price and the NPC bid.
- **Order slots:** 6 base, +2 for Contract Broker, +2 for Trade Mastery. This keeps the
  exchange useful without allowing unlimited passive orders.
- **Insurance:** 8% premium, 55% payout, one claim, ship destroyed. The payout is below the
  replacement cost, so insurance reduces the pain of a loss without becoming a credit
  source. The starter Kestrel cannot be insured. A regression check asserts the payout stays
  below the hull's purchase price.
- **Remote market board:** information only. It does not add free price data beyond systems
  the player has already discovered, and it does not bypass jump costs.
- **Chat:** text-only, 160-character limit, control characters stripped. No economy effect.

## Verification

- Headless suite covers order escrow, cancellation, partial fills, stock limits, broker fees,
  insurance premium/payout/consumption, save/load round-trips, chat sanitisation and leaderboard
  order.
- The suite also covers manufacturing-queue persistence, planetary colony build/upgrade and
  production delivery, escort formation slots and orders, and multi-jump route advancement.
- Ledger checks cover local fallback, corporation creation and bank deposits/withdrawals,
  contract escrow/refund, order escrow/cancel, territory fortification/control and
  serialization, plus the single-player trade guard.
- The suite also instantiates the station UI and confirms the market page builds its
  limit-order controls.
- Local API smoke checks cover `/api/orders` and `/api/chat`.
