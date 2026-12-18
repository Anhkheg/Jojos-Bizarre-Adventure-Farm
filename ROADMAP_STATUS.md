# JJBA Farm roadmap | 18 December 2026

Every item in the playtest-notes roadmap (`Jujutsu_Farm_Playtest_Notes.md`, section 32) is now built and verified locally in `JJBAF.rbxl` (Rojo on port 34994). This pass added the two pieces that were still missing:

- **Weather Report's rain** (roadmap item 7).
- **Arrow Fragment mutation rerolls** (roadmap item 5's third roll layer).

It also exported the purchase grant for testing. What is left needs a published place: live DataStores, real product and game pass IDs, and the global ranking.

Paths below are relative to `src`. "Done" means verified in Studio playtests. Rows marked "Done locally" work in Studio; their last check needs a published place (see the end of this file).

| Item | State | Files | Evidence and next check |
|---|---|---|---|
| 1. Saving | Done locally | server/PlayerData.luau | One DataStore key per player, guarded by a session lock (`UpdateAsync`, 180 s lock expiry, released on leave). Autosave every 60 s, offline earnings capped at 2 h, and `pack`/`unpack` round-trips verified. Cross-server rejoin needs a published place. |
| 2. Studio preview and quest chain | Done | server/QuestService.luau, server/Farm.luau | A playtest started Rule 1 at 0/1 despite the Studio preview of Slot 1. Rules 1–4 paid $150, $250, $500 and $1,000; the finale auto-placed a rolled Tier 2 Arrow on empty Slot 5. `QuestService.pack`/`unpack` kept the out-of-order `[0, 800, 2]` through a JSON round-trip. |
| 3. Upgrades, guides and highlights | Done | client/HUD.luau, client/Guide.luau, server/Farm.luau | All 5 upgrade tracks bought through the UI and shown on HUD `MultiplierDisplay`. `EmptySlotHighlight` turned on and off; `ZiaSellSign` showed the carried crate's value. |
| 4. Endless gifts | Done | server/Farm.luau, client/HUD.luau | Gifts 1–12 claimed. A duplicate claim and an early claim were rejected, and flags and the timer reset after Gift 12. |
| 4. Streak and wheel | Done locally | client/Features.luau, server/ProgressionService.luau, shared/Progression.luau | Day 1 claim, duplicate rejection, Day 7 → 1 rollover and missed-day reset. The Arrow Wheel rejected a 0-token spin and spent 1 token on a real `SpinButton` click. Real multi-day logins need live DataStores. |
| 5. Stand levels | Done locally | client/Features.luau, server/ProgressionService.luau | Real x1/x10/MAX clicks: Lv 1→2→12→50, with cash spent, income rising and buttons disabled at the cap. Also checked: camera movement, a second sign, insufficient funds and serialization. Rejoin persistence needs live DataStores. |
| 5. Lab: Grade and Trait | Done locally | client/Features.luau, server/ProgressionService.luau, shared/Progression.luau | Separate Corpse Part and Rokakaka currencies and pity counters, Auto Roll/Auto Stop, pity guarantees, and exact multiplicative income. Rechecked after the Lab rework: the Trait tab shows 7 rows, Over Heaven pity 0/400 and a $400 price. |
| 5. Lab: Mutation (new) | Done locally | shared/Progression.luau, server/ProgressionService.luau, client/Features.luau, client/Production.client.luau | New **Arrow Fragment** item ($500 base or 90 s of income) and **MUTATION** Lab tab. Rerolls use the same odds as an Arrow, with current luck. Pity: Celestial by roll 500, Void by roll 1,500. Verified with real clicks on Slot 1: Flaming → Electric changed the pad `Form`, the world label, the inventory node `Form`, the Index entry and income ($2.90 → $2.40/s). With pity set to 499, the next roll was Celestial (×11, $22.00/s), with a server banner and a reset counter. Auto Roll refused to roll away a kept Celestial and stopped on a ticked Normal ("AUTO STOP: Normal"). The Stand model rebuilds only when the mutation changes, with the matching aura (Electric `289cff`, Corrupted `cc43ff`). Fragments and pity survive pack/unpack. |
| 5. Rule Book | Done | client/Features.luau, shared/Mutations.luau | All 11 mutations match `Mutations.luau`, plus the grade, trait and `???` pages. Page 1 is now titled "MUTATIONS • Arrow Fragment rerolls" (text fits). |
| 5b. Market | Done locally | client/Features.luau, server/ProgressionService.luau | 3 pre-rolled offers (`roll × mut × 6`), a real buy, then `SOLD` and the duplicate blocked; `[false, false, true]` serialization and the restock rollover. Rejoin needs live DataStores. |
| 6. Tower | Done | client/Features.luau, server/ProgressionService.luau | A 4-Stand team, a Floor 1 payout, the Auto/Hide chip, defeat with best floor, and restart. |
| 7. ZA WARUDO, board and stalls | Done locally | client/Features.luau, client/HUD.luau, shared/Progression.luau, JJBAF.rbxl | Cinematic with a real SKIP, tint, a 2x cash window that expires cleanly, the `UpdateBoard` countdown, E-only stalls, and the welcome popup suppressed after dismissal. A returning-player login needs live DataStores. |
| 7. Weather Report's rain (new) | Done | shared/Progression.luau, server/ProgressionService.luau, client/Features.luau | First rain 10 min after the server starts, then every 30 min, lasting 10 min with **+0.5 luck** (stacks with upgrades, passes and Server Luck, and applies to Arrow rolls and mutation rerolls). Verified: `LuckMult` 1 → 1.5 → 1 at the end, HUD "LUCK 1.50x", and a `WeatherChip` above the multipliers ("Next rain in 9:52", then "RAIN • LUCK +0.5x • 9:52"). Rain particles fall ahead of the camera with a cool `WeatherTint`; both switch off afterwards. Level signs avoid the chip. `ProgressionService.weather()` is exported so tests can start rain. |
| 7b. Limit popups | Done | client/Features.luau, client/HUD.luau | At most one login popup (streak suppressed once Quests is dismissed). Stalls open on ProximityPrompt only; there are no teleports. |
| 8. Purchases and rankings | Done locally | shared/Products.luau, server/ProgressionService.luau, client/Features.luau | Store previews, cancel, the `DoubleOffline` guard, and the `THIS SERVER` ranking fallback. `ProgressionService.grantProduct(player, key)` and `.processReceipt(info)` are exported for tests: `WheelPack` gave 3 wheels, an unknown key gave nothing, and a receipt for product ID 0 returned `NotProcessedYet`. Real purchases and the `ALL SERVERS` ranking need publishing and real IDs. |
| Final save | Done | JJBAF.rbxl | Saved after the weather and mutation-reroll playtests. |

## Still needs you (cannot be done in a local place file)

1. **Publish the place** and turn on *Studio Access to API Services*. Then test saving across rejoin and servers, multi-day streak logins, and the returning-player login.
2. **Create the developer products and game passes** on the Creator Dashboard, and put their IDs in `shared/Products.luau`. Every `id` is `0` now, so no purchase can reach `ProcessReceipt`.
3. **Confirm the update board date**: "Christmas Crusaders Update", 25 December at 17:00 UTC (`P.UPDATE_AT` in `shared/Progression.luau`).
4. Optional, new prices to review: Arrow Fragment ($500 base or 90 s of income) and the rain timing (every 30 min for 10 min, +0.5 luck).

## Constraints and assumptions

- Link Rojo before edits. Keep one Studio and the existing server on 34994. Edit `src` in place. Guide signs use `Card`. Never bypass a blocked click to claim a UI pass.
- Preserve prices and odds. Existing tuning includes level cap 50, +10% per level, first cost 50% of the tier's roll price, growth 1.18, and market factor 6. Mutation rerolls reuse the Arrow's own odds and multipliers.
- No uploads, publishing or real purchases. Do not change production data for testing. Keep local results separate from live dependencies.
- Known layout leftovers, not fixed by request: `WheelPanel.Content.Pointer` crosses the wheel edge, and the TowerPanel Arena labels sit under `Result`.
