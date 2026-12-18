# JJBA Farm roadmap | 18 December 2026

Resume from the interrupted JC Dash run in JJBAF.rbxl. Claude's source changes landed in 687bde9. Its last task list still showed playtesting active and save/report pending. Its last audit reported zero warnings **before** the screen-space change. The last two Claude commits contain no place file update. Preserve unsaved Studio edits.

Paths below are relative to src. Each builder should update this table after each milestone. Include the build, actual inputs, observed results, and next check. If file writes are unavailable, include the updated rows in the team handoff. Treat earlier notes as leads and verify against the active build.

| Item | State | Files | Evidence and next check |
|---|---|---|---|
| Studio preview and quest chain | Done | server/QuestService.luau, server/Farm.luau | Prior playtest started at 0/1, paid 150, 250, 500 and 1000, then auto-placed a roll on slot 5. Repeat on current build. |
| Upgrades, guides and highlights | Partly done | client/HUD.luau, client/Guide.luau, server/Farm.luau | Prior run exercised upgrades and both signs. Verify multiplier change, seller glow and empty-slot highlight on/off. |
| Endless gifts | Partly done | server/Farm.luau, client/HUD.luau | Reset code present. Confirm gift 12 resets all flags and timer, one toast, no immediate duplicate claim. |
| Stand levels | Partly done | client/Features.luau, server/ProgressionService.luau, server/PlayerData.luau, shared/Progression.luau | Prior x10 remote bought three affordable levels. Real click failed. 376472b projects the nearest card into screen space. Rojo build passed. Test real x1, x10 and MAX, cash, income, cap, rejoin and moving camera. Audit with crate and Zia visible. |
| Rule Book | Partly done | client/Features.luau, client/HUD.luau, shared/Mutations.luau | Prior run saw 11 entries. Compare displayed odds and multipliers against config, check Shadow contrast and final ??? page. |
| 4. Streak and wheel | Partly done | client/Features.luau, server/ProgressionService.luau, shared/Progression.luau | Check duplicate claim, missed day, day 7 rollover, token use, next-tier odds and top tier. |
| 5. Lab | Partly done | client/Features.luau, server/ProgressionService.luau, shared/Progression.luau | One grade roll spent one Corpse Part and advanced pity. Verify both currencies, pity guarantees, auto stop, depleted inventory and income math. |
| 5b. Market | Partly done | client/Features.luau, server/ProgressionService.luau, JJBAF.rbxl | Check three fixed mutations, duplicate rejection, 20-minute refresh, banner and rejoin. |
| 6. Tower | Partly done | client/Features.luau, server/ProgressionService.luau, JJBAF.rbxl | Prior climb reached floor 31 with Auto and Hide. Recheck four unique slots, payout, loss, best floor and restart. |
| 7. Events and hub | Partly done | client/Features.luau, client/HUD.luau, shared/Progression.luau, JJBAF.rbxl | Prior run saw cinematic and Skip. Verify tint, 2x start/end, board and E-only stalls. 3ac5b34 guards early welcome dismissal. Test immediate close and returning login. |
| 8. Purchases and rankings | Partly done | shared/Products.luau, server/ProgressionService.luau, server/PlayerData.luau, client/Features.luau | Product IDs are zero. Check previews, cancellation, double offline eligibility and local ranking. Live purchases, persistence and ordered ranking require published configuration. |
| Final save | Not started | JJBAF.rbxl | Confirm stalls, signs and board exist in edit mode. Save after testing, verify place diff and resulting game commit. |

## Constraints and assumptions

- Link Rojo before edits. Keep one Studio and the existing server on 34994. Edit src in place. Guide signs use Card. Never bypass a blocked click to claim a UI pass.
- Preserve prices and odds. Existing tuning includes level cap 50, +10% per level, first cost 50% of tier roll, growth 1.18, and market factor 6. Confirm the proposed December 25 at 17:00 UTC board date with the owner before release.
- No uploads, publication or real purchases. Do not change production data for testing. Separate local results from live dependencies.
