# Jujutsu Farm playtest notes → ideas for JJBA Farm

Started 2026-12-17, ~2:37 PM. Account already had progress ($576.75M cash, 8/1260 Index).
Notes are added as I play. Each section ends with "For JJBA Farm" ideas.

---

## 0. Your project today (from reading `src/`)

What exists:
- 6 plots, 10 Stand pads each, conveyor "arrow station" rolls a Stand of the chosen tier + a random mutation.
- 7 tiers (Common → top), 60 Stands, 11 forms (Normal + 10 mutations) = 660 Index entries.
- Income per second → banked in 10s batches → pick up a crate → optional Hamon Polish (+30%) → sell to Zia.
- Index UI, Mutation Lab (odds/stats), Equip Best, Skip timers ($199), plaza leaderboard (top 5 cash).

Gaps found in the code:
1. **No saving.** No DataStore anywhere. Cash, Stands, slots and tier unlocks all reset on leave (`Farm.detach` wipes everything). This is the #1 thing to fix before anything else.
2. **No monetization hooks.** No MarketplaceService, no game passes or dev products.
3. **Docs drift.** `StandDesign.md` says 56 Stands / 6 tiers / 40 mutations + fusions. The code has 60 / 7 / 10 and no fusion. The Mutation Lab only shows stats now.
4. Leaderboard is server-only (current players' cash), not global.
5. Slot labels always say "Lv. 1". There is no Stand leveling yet.
6. Starter is $500 with a "keep money for first slot" rule. That's good protection for new players.

---

## 1. Index (Jujutsu Farm)

- Title shows "8/1260 Sorcerers Collected".
- Left column: **20 "Cubes"** (sets) such as Cursed Child, Jujutsu First Years, Cursed Womb, Mahito's Experiments, Kyoto Goodwill, Death Paintings, Hidden Inventory… Each shows progress (e.g. 2/60).
- Middle: the units in that cube. Locked units are a black silhouette with a padlock and **their drop chance (3%, 12%, 23%…)**.
- Header per cube: "1/5 collected" + a progress bar.
- Right column: **12 variant filters**: Normal, Cursed, Black Flash, Special Grade, Electric, Jackpot, Heavenly Restricted, Star, Pure Love, Ten Shadows, Malevolent, Honored One. Each is themed to the anime.
- Bottom: "Finish a set for +2% Cash! Current bonus x1.00" and a **Claim All** button.

For JJBA Farm:
- Show the **drop % on locked silhouettes**. It makes players want to chase a specific one.
- Rename mutations to JoJo themes instead of generic ones: e.g. Requiem, Over Heaven, Golden Wind, Hamon, Vampire, Stone Ocean, Steel Ball (Spin), Bites the Dust, Za Warudo (time-stop grey), Menacing ゴゴゴ.
- **Set completion bonus** (+2% cash per finished set) and a Claim All button give a permanent reason to fill the Index.
- Group sets by Part (Part 3 Stardust, Part 4 Diamond, Part 5 Golden Wind…) the way they group by arc.

## 2. Upgrades

Five upgrade tracks. Each can be paid with **cash or Robux**:
| Upgrade | Max Lv | First cost | Effect |
|---|---|---|---|
| Base Expansion | 19 | $1M → $5M → $20M | +1 slot per level |
| Luck Boost | 22 | $50K → … → $1M by Lv2 | +0.1 luck per level (HUD shows Luck 1.20x live) |
| Cursed Energy Cash Boost | 30 | $10K | +% crate sell cash |
| Open Time Boost | 13 | $30K | −% cube opening time |
| Walk Speed | 16 | $40K | +speed |

- Toasts pop at the top ("UPGRADED Base Expansion Lv. 1").
- Costs climb steeply (Base Expansion ~4–5x per level).
- The HUD always shows the "Luck: 1.20x" and "Cash: 1.00x" multipliers.

For JJBA Farm:
- Add an **Upgrades panel**: Pad slots (you have 10 fixed slot prices → turn into an upgrade), Luck, Crate value (rename "Hamon Efficiency"), Roll speed, Walk speed.
- Always show the **Luck / Cash multipliers on the HUD**.
- Every upgrade gets a cash price and an optional Robux price (dev product).

## 3. Shop

- **Limited banner "Santa's Sorcerers"** with a countdown (13h left). 7 Christmas versions of units with their own rates and odds (39%, 24%, 18%, 11%, 6.5%, 1%, 0.5%).
- **Pity bars** on the two rarest (0/100, 0/200 opens).
- Robux cube packs: 1 / 3 / 10 / 50 cubes (69 / 175 / 549 / 2399 R$), with gift buttons.
- "BOOST Server Luck! x1 → x2". One player pays and the whole server gets luck.
- Bundles: **Starter Pack** (one-time, 26 R$: Hidden Inventory cube, 20 Ranking Fingers, 2 Luck potions, Cash potion, $150K), **Restless Fortune Pack** (Lucky Token, 100 Ranking Fingers, 100 Trait Fingers, Variant Token).
  → So they have **Traits** (rerolled with "Trait Fingers") and **Ranks** (with "Ranking Fingers", a Sukuna's-finger joke).
- The right side of the screen cycles through single-item offers: 2x Luck, 2x Cash, Faster Rolls, Auto Conveyor (499), Skateboard, Dash, Unlimited Void, Idle Death Gamble, Cash Potion, Offline Cash, 2 Hours of Cash, 2x Roll Speed.

For JJBA Farm:
- **Limited-time event banners** (e.g. "Christmas Crusaders" with Santa Jotaro), each with a timer and pity.
- **Pity counters** for top rarities.
- **Server-wide luck boost** product. It's social and pays well.
- **Starter Pack** (cheap, one-time).
- Theme the consumables after JoJo: "Stand Arrow fragments", "Requiem Arrow", "Saint's Corpse Part" (rank-up), "Rokakaka fruit" (trait reroll), "Steel Ball" (variant reroll), "Hamon potion" (cash boost).

## 4. World / plot

- Plot has a conveyor and an **Upgrade Conveyor ($100M, + Luck)** pad.
- Floor pads: 2x Luck, 4x Luck (Robux), Recover Cube (24 R$), Equip Best, Skip Timers (499), Gift Bag "27/100" (event collectible).
- **Best Unit display** podium at the front of the base, with the best units shown on pedestals and their names and income.
- HUD right side: "2x Offline Cash", "2 Hours of Cash".
- Left HUD: Calendar (daily login), Shop, Inventory, Index, Rewards, Upgrades, a gift-box counter (10), cash.

For JJBA Farm:
- A **Best Stands showcase** at the base entrance, so other players can see what you have.
- **Offline earnings** (needs saving first).
- **Event collectible** counters ("Gift Bag 27/100") that pay out at 100.
- **Daily login calendar**.

## 5. Rewards (playtime gifts)

- A 3x4 grid of 12 rewards with countdowns: 4 ready at once, then 2m, 8m, 15m, 22m, 29m, 50m, 1h15m, 1h35m.
- Rewards: Ranking Fingers, Cash/Luck/Token-Speed potions, 30-min Time Skip, Variant Tokens, Spin Tokens, Weapon Rolls, Trait Fingers.
- **"5+ min away resets progress!"** in red. This keeps people from going AFK on another tab.
- "Claim All" for 299 R$ skips all the timers.
- Claiming is a little laggy (needed ~2s between clicks or the click was ignored).

For JJBA Farm: a **session playtime ladder** is cheap to build and keeps players around 90+ minutes. Put the best item (a "Requiem Arrow") at the end.

## 6. Inventory

Tabs: **Items / Auras / Plots / Titles**.
- Items: Cash Potion x6, Luck Potion x4, Ranking Finger x101, Trait Finger x26, 2h Time Skip, Weapon Roll ("Roll it at the weapon podium for a random cursed tool").
- **Plot skins with stats**: Base, Courtroom (+30% roll speed, +10% fight speed), Malevolent, Gingerbread (event). Skins are cosmetic and give a buff.
- A global ticker shows "kdog has picked up Ten Shadows Variant Token!"

For JJBA Farm:
- **Plot themes**: "Kame Yu" / "Morioh town", "Passione HQ", "Green Dolphin Prison", "DIO's Mansion" (event), each with a small buff.
- **Titles** from achievements ("Stand User", "Joestar Heir", "Requiem Bearer").

## 7. Plaza (hub)

Stalls in a ring around the plaza with big floating labels: **Traits, Rankings, Curse Market, Upgrades, Weapons, Companions, Cursed Jackpot (spin for rewards), Obby Portal**. In the distance are the **Infinity Tower ("Climb")** and a **Boss Fight arena "COMING SOON"**, plus a countdown for the next update ("Admin Abuse + Christmas Update 2d 0h 18m").
- Other players' plots show **"Production 55K/s"** and "kdog's Plot" floating overhead.
- Walking into a stall opens its UI. There's no prompt, it just pops up. It's easy to trigger by accident while walking past (happened to me twice).

### Traits (reroll stat modifier per unit)
- Pick a unit → spend a **Trait Finger** per roll. **Auto Roll** with **Auto Stop** toggles for each top trait.
- Odds list: Limitless 0.01% (3x cash/dmg/hp), Fallen Angel 0.05% (2x), Awakened 0.1% (1.75x), Demon King 0.5%, Gambler 0.5% (2x cash), Possessed 0.76%, Sorcerer Killer…
- **Pity: "Fallen Angel 0/1500, Limitless 0/4000"** counts up per roll.
- Trait icon shows on the unit card and income updates right away ($20.68K → $22.74K/orb).
- Robux finger packs on the left (30/150/650/1500/5000) with a "BEST!" tag on the biggest one.

### Rankings (grade per unit)
- Grades F → E → D → C → B → A → S → SS → SG- → SG → CAL. Cash x1 up to **x14 (0.01%)**.
- Roll with **cash ($39.5K)** or tick **"Use Fingers" for better odds & speed**.
- Pity for SG (1500) and CAL (4000).
- My roll: F → C (x1.35). $20.68K → $27.91K/orb.
- ⚠️ The cash cost is flat ($39.5K) even at $570M. It's not a real sink late game.

### Curse Market (rotating)
- 20-min timer, 3 offers (arrows page through more). Each is a sealed cube with a **guaranteed variant** (e.g. "Hidden Inventory Sealed Cube — Cursed, $750M", "Tokyo Colony — Star, $360Qi"). Cash or Robux. **Once per rotation.**
- Prices go up to Sp/Qi, so they use huge number suffixes.

For JJBA Farm, a stack of reroll systems makes each Stand a long-term project:
1. **Stand (unit)**: the base roll from the conveyor (you have this).
2. **Mutation**: the random variant (you have this).
3. **Trait** (new): reroll with "Rokakaka Fruit". Traits like "Requiem" (3x), "Over Heaven", "Golden Spirit", "Vampire", "Pillar Man", "Hamon Master".
4. **Rank / Potential** (new): F → S → "Act 4"/"Requiem" grades, rerolled with cash or "Corpse Parts".
- Add **pity counters** with visible progress bars.
- Add **Auto Roll + Auto Stop** toggles.
- Add a **rotating market** (timer, 3 offers, once per rotation) selling arrows with a guaranteed mutation.
- **Scale reroll costs with the player's income** so they stay a sink.
- Use **parody names** like they do ("Nobaba", "Junpai", "Maku" instead of the real names). Your remastered pack already does this ("Star Palladium", "Killer Empress"). Keep that, so the game stays clear of IP trouble.

## 8. Units on screen
- Each unit card: portrait, **$X/Orb** income, the variant name in its color (Black Flash = red, Heavenly Restricted = green), and the name.
- They earn "per Orb" (like your crates) rather than per second.

## 9. Base details

- **Exclusive pedestals** at the front of the base: limited-stock units with a timer and a global stock count ("6:00:16:54", "235/250 Left", "SOLD OUT"). Prices like $320T/Orb units for a huge cash price. Strong FOMO.
- Units have **levels** (e.g. "Yoji — Special Grade — Jujutsu First Years — Level 21 — $8.54K/Orb").
- A **"BEST UNIT" sign** at the base entrance updates live (it changed to my Nobaba right after the rank-up).
- **Equip Best** is a floor pad with an E prompt, and a toast confirms "Equipped your best characters!".
- **Gift Bag 27/100 → 33/100** fills over time on its own (event currency).
- A **"ROLL!" sign** by the conveyor, a 2x Cash pad, a "Sorcerer Starter" display pad.

For JJBA Farm:
- Level up Stands by feeding duplicates or cash. Your labels already say "Lv. 1", so the hook exists.
- Sell **"Limited Stands"** on pedestals with a server-wide stock count and timer.

## 10. Sell area / NPC

- The Sell stall is an **anime NPC with a dialog**: "Would you like to sell anything?" → Sell Inventory / Sell Held Item / Sell Sealed Cubes / Sell Characters / Sell Cursed Tools.
- Your Zia Mori seller is a ProximityPrompt only. Giving Zia a face and a dialog box adds a lot of personality.

## 11. Domain Machine (server events)

- "FORCE DOMAINS TO SPAWN" is a Robux product that starts a server-wide buff for everyone:
  - Unlimited Void (299): x3 Luck, x2 Cash, x2 Speed
  - Idle Death Gamble (58): x2 Cash, x2 Finger spawns
  - Love Hour (138): x2 Luck, x2 Cash, x2 Token spawns
  - Chimera Shadow Garden (38): conveyors roll 50% faster
  - Sukono's Fuga (99): x2 Luck, x2 Cash, x1.25 Rolls
  - Deadly Sentencing (499): x5 Cash, 10 Best Units
- Domains also happen naturally (a weather-style countdown "☁ in 14m 58s" sits at the bottom right).

For JJBA Farm, this is probably the best fit of anything I've seen. **"Stand Ability Events"**, natural or bought:
- **ZA WARUDO**: time stops. All production for the next 9 seconds is ×5 (grey screen, "ZA WARUDO!" banner).
- **Made in Heaven**: conveyor and roll speed ×2 for 5 minutes.
- **King Crimson**: skips time. Instantly pays out 10 minutes of production.
- **Gold Experience Requiem**: ×2 mutation luck.
- **Killer Queen: Bites the Dust**: rolls loop. Each roll gets a free re-roll if it's worse than your last.
- **D4C Love Train**: ×2 cash and a lucky-token rain.
- **Heaven's Door**: reveals the next roll's mutation before you pay.

## 12. Other world events I saw
- **"Black Market has restocked!"**: big center-screen banner.
- **Santa Gojo NPC** with a speech bubble: "Hop on, reindeer: it's sleigh time!" A sleigh ride event, plus a "Christmas Shop — Santa takes off in 0:31" timer.
- **Limited Time Quests** board (timer 2:00:15:48): "Earn 2 auras and 2 exclusive characters!"
- The **moving walkway roads** (black chevron belts) carry you around the map. Cute, but I kept getting dragged off without noticing.
- A "+10%" smiley bonus showed up on the left HUD and Cash went from 1.00x to 1.10x (looks like a friends/group bonus).

## 13. Advent Calendar (daily login)
- 25 days. Claimed days get a check mark. **Missed days stay locked and can be bought back for 29 R$ each.**
- **Grand Prize: "Goju Santa — 75% of your best unit"**, so the prize scales with your progress and is never useless.
- Today (Day 17) gave 3 Lucky Tokens.
- Some windows open **2–5 s after the click** (the calendar opened a whole screen later), and the Home teleport sometimes didn't fire.

For JJBA Farm: a daily calendar whose final prize **scales to the player's best Stand** (e.g. "Christmas Jotaro — 75% of your best Stand's income").

## 14. How production actually looks
- Each base has rows of **lanes with chevron belts**. **Colored orbs roll down the lanes** past the units, and each unit earns **"$X per Orb"**. You can *see* your income moving, which is much better than a number ticking up.
- Each slot has a small label plate in front and an **"E Remove"** prompt.
- Cash rises slowly against a big total ($570.42M didn't visibly move for minutes). With huge balances, a "+$27.9K" popup per orb would make income feel alive.

For JJBA Farm: you already have conveyor chevrons. Add **visible "gem" orbs** that roll from each Stand pad into your collection crate, so the crate fills in front of the player. That's the same idea as their orbs, and it ties into your crate → Hamon polish → Zia sell loop.

## 15. Group rewards (the "FREE!" button)
- "1) Like the game, 2) Join the group" → reward **+2 Walk Speed, 1.25x Cash**. (I didn't join, since that changes the account.)
- A **timed gift** icon appeared on the left HUD with a countdown (4:32 → …).

For JJBA Farm: a group/like reward panel is cheap and boosts your group count and favorites.

## 16. Cursed Jackpot (slot machine)
- Uses **Spin Tokens** (from rewards or Robux: 1/5/15/30/50).
- Prize odds: Admin Variant Token 0.05%, Hakuri's Domain 0.5%, Megumo's Domain 1%, Honored One Variant Token 1%, Malevolent Variant Token 1.5%, 6h Time Skip 2%, …
- "Featured Domains": Sukono's Fuga 0.3%, Goju's Domain 0.1%, Higuromi's Domain 0.05%, Yuto's Domain 0.2%.
- **Pity: Goju's Domain 0/350, Admin 0/1000.** Spin x1 / Spin x10.

For JJBA Farm: a **"Lucky Arrow Slot Machine"** (or "D'Arby's Gamble", since D'Arby is the gambler) that pays out Stand Ability events, mutation tokens, and time skips.

## 17. Companions
- 5 slots: 1 free, 4 bought with Robux (59/99/149/199) or "Unlock All 449 (save 57)". "Equip Best" button.
- An equipped unit gives an **aura on your character** ("Aura: Nobaba", red particles around the avatar).

For JJBA Farm, this fits better than it does in their game: **your equipped Stand floats behind you** (the classic Stand pose) and gives a buff. Extra Stand slots could be a game pass.

## 18. ⚠️ UX problems I ran into (avoid these)
1. **An accidental Robux prompt.** A misclick near the HUD opened "Buy item: 2x Cash 129 R$". The right-side rotating offer cards are big, they move, and they sit near where you click. I closed it without buying. Keep paid buttons away from common click paths, and don't let rotating cards shift under the cursor.
2. **Moving walkway roads** grab your character and carry you away while you're in menus.
3. **Walk-in stalls** open their UI automatically, so walking past opens windows. A ProximityPrompt (like yours) is better.
4. **Laggy UI**: clicks sometimes take 2–5 s or are ignored. Tabs (Titles) needed several clicks.
5. Lots of camera-relative walking between far-apart stalls. Teleport buttons only go to Sell/Home/Plaza.

For JJBA Farm: keep your 3 teleport buttons, and maybe add a 4th ("Shops"). Keep prompts instead of touch-to-open.

## 19. Index progression (cube list)
20 cubes in story order, with **later cubes padlocked until you progress**:
Cursed Child → Jujutsu First Years → Cursed Womb → Mahito's Experiments → Kyoto Goodwill → Death Paintings → Hidden Inventory → Curse Users → Disaster Curses → Shibuya Incident I → 🔒 Shibuya Incident II → Zenen Clan → Perfect Preparation → Tokyo Colony → Sendai Colony → Hakuri's Underground → Sakurajima Colony (Cube 17, 4 units, drop rates 10/15/30%…) → Tengen's Barrier → Sukono Reborn → Cursed Archives I → Collector's Panel → Santa's Sorcerers.
**Special Variants** section: Forbidden, Admin, Christmas, AA Exclusive (Admin-Abuse-only).
- Each cube has 4–5 units × 12 variants (e.g. "2/60", "0/48", "0/96").

For JJBA Farm: your 7 tiers can be presented as **story arcs** that unlock in order:
Phantom Blood → Battle Tendency → Stardust Crusaders → Diamond is Unbreakable → Golden Wind → Stone Ocean → Steel Ball Run → JoJolion. Each arc is a "pack" with its own Stands and drop rates, plus **special variant pages** (Event, Admin, Christmas). This gives the Index a story order and gives players a reason to unlock the next arc.

## 20. More events seen
- **"Santa's Sleigh: presents are falling!"** A server event where presents drop around the map and a counter (🎁 10) tracks how many you've picked up. Floating presents are visible around the plaza.
- The **Limited Time Quests** building (a shrine) has a 2-day countdown. My character got **stuck inside its model** and could only escape by teleporting. Check collisions on decorative builds.

For JJBA Farm: **"Arrow Shower"** events where Stand Arrow fragments rain onto the map, and players race to collect them.

## 21. The core loop (finally figured out, ~3:08 PM)
1. **ROLL!** button by the conveyor machine → spawns one crate offer (e.g. "Normal · Mahito's Experiments · $500K") at the top of the conveyor.
2. Walk up → **E "Purchase"** → it is paid with cash and goes into **hotbar slot 1** as a carried crate.
3. Carry it to an empty slot on your plot. It **opens over time** (Open Time Boost upgrade, "READY!" bar) into a unit that sits on a lane and makes orbs → cash.
4. **Crates also sell for cash** ("Cursed Energy Cash Boost: +X% Crate Cash"), so every roll is a choice between keeping the unit and selling the crate.
- **Conveyor Settings** panel: shows the **odds for each crate at your conveyor level** (Lv 4: Cursed Child 25.7%, JJ First Years 31.1%, Cursed Womb 19.9%, Mahito's 11.6%, Kyoto 6.4%, Death Paintings 3.4%, Hidden Inventory 0.8%, Disaster Curses 0.6%, Curse Users 0.1%). You can **tick which crates to auto-buy**, and a **level selector** lets you drop back to a lower conveyor level. The Auto Conveyor pass (499 R$) adds Auto Buy / Auto Spawn / Variant Selection.
- **Upgrade Conveyor** pad: $100M (Lv4→5), then $250M. Raising the conveyor level pushes the odds toward better crates. "Binding Vow" pad: *requires Conveyor Level 11*. Conveyor level is the main progression gate.
- Upgrade costs I paid: Base Expansion $20M → $100M → next $500M (+2/+3/+4 slots). Luck Boost $1M → $5M → $25M → next $125M (+0.2 → +0.5 luck each). Cash Boost $10K…$2M → next $250M (+30% crate cash per 3 levels). Open Time Boost $30K → $7.5M → $30M. That's roughly ×5 per level.

**For JJBA Farm:** your production loop is already this "crate → unit → passive income" shape. Things worth copying:
- A **visible odds table per tier** and a **"which crates to auto-buy" filter**. Both build trust and make a good Auto pass.
- **Conveyor level as the main gate**, with features that unlock at a given level ("Requires Conveyor Lv 11"). JJBA version: "Requiem Arrow pad: requires Arrow Level 11".
- **Sell-or-keep tension.** Let players sell an unopened Arrow/Stand Disc for cash, with an upgrade that boosts the sell value.

## 22. Offline earnings + daily streak (seen on rejoin)
- **"Welcome back! You have earned $929K. Double it? [YES!]"**: offline cash for the ~1 min I was gone. The "double" button is a Robux upsell; I closed it.
- **Advent Calendar** auto-opens on join, then a **Daily Rewards 7-day streak** (Day 1 Free Cube Skip → Day 2 Mythic "Playful Cloud" → Day 3 Weather Token → Day 4 100 Ranking Fingers → Day 5 100 Trait Fingers → Day 6 Lucky Token → **Day 7 a Santa's Sorcerers cube**). It shows "Day 1 streak" and "Next reward in 3h 57m".
- **Time Skip items work**: 2 Hours Time Skip = +$237M, 30 min = +$59M (so I was earning ~$33K/s). These items are a great reward type: they scale with progress automatically.
- The **Roblox game page lists upcoming Events** ("Sat Dec 19 3:00 PM — XMAS UPD 2 + ADMIN ABUSE", Dec 23), and an in-game "Join Event → Notify Me" popup appears. This is Roblox's Events feature, used to hype updates.
- Playtime reward progress **survived a leave + rejoin** (under 5 min away).

**For JJBA Farm:** offline income (needs DataStore first) + "x2 for Robux" upsell. A 7-day streak where Day 7 is a guaranteed high-tier Arrow. Time Skip items as rewards. Use Roblox Events on your game page for update days.

## 23. Weather / world events
- The cloud icon timer turns into **"Rain" weather for 10 min: Cash 1.50x** (the HUD multiplier changed from 1.00x → 1.50x, shown next to the timer).
- A banner: **"Ten Shadows Token — somewhere on the map"**, a hidden token you hunt for.
- **"Black Market has restocked!"** toast.

**For JJBA Farm:** weather events tied to JoJo moments: "Sandstorm (Egypt arc): 1.5x cash", "Weather Report's rain: luck up", "Bites the Dust: time skip for everyone". Plus a **hidden Stand Arrow somewhere on the map** hunt.

## 24. Bugs / UX seen (round 2)
- **Server data froze** in my first server: cash stayed exactly $570.42M for 25 min, and claims, item use and upgrades did nothing. Rejoining fixed it instantly. Add a server heartbeat/"Reconnecting…" notice, or auto-retry remote calls.
- **Roblox buttons need hover before click** (MouseEnter-based buttons). Normal mouse users won't notice, but controller/touch and automation can't press them. Use `Activated` on buttons.
- **Camera keeps snapping** when you walk around the plot (scripted camera). It's hard to find empty slots while carrying a crate. Highlight empty slots when you hold a crate.

## 25. Cursed Jackpot spin, felt in play (3:10 PM)
- Walking into the booth opens a panel: **prize odds on the left** (Admin Variant Token 0.05%, Hakuri's Domain 0.5%, Megumo's Domain 1%, Honored One token 1%, Malevolent token 1.5%, 6h Time Skip 2%…), **4 "featured" big prizes in the middle** (Sukono's Fuga 0.3%, Goju's Domain 0.1%, Higuremi's Domain 0.05%, Yuto's Domain 0.2%), and **"More Spins" Robux packs** (1/5/15/30/50, with "BEST!" on 50) on the right. Pity bars along the bottom: "Goju's Domain 0/350", "Admin 0/1000".
- Spin → the **camera cuts to a 3-reel slot machine**, the reels land on 3 matching icons, then "YOU WON: 6 Hours Time Skip" with a big **SPIN AGAIN (1 left)** button and a small Leave. The free tokens (from playtime rewards) are the hook for buying more.
- My 2 free spins: 6 Hours Time Skip (= **+$758M instantly**) and a Cash Potion (x2 cash for 5 min).

**For JJBA Farm:** a **"Speedwagon Foundation Slot"** or **"D'Arby's Gamble"** (Daniel J. D'Arby is the gambling villain, so it fits perfectly). 3 reels, featured Stand prizes with pity bars, free spins from playtime rewards, Time Skip prizes that scale with income.

## 26. Kogane quest guide (the winged ghost button), 3:24 PM
- A HUD button (winged skull with a "!") opens **"Chapter 1: Your Farm — RULE 2: Potion Power"**: a checklist (Drink a Luck Potion ✓, Roll 10 times while it lasts ✓, Drink a Cash Potion, **Sell your Cursed Energy while it lasts**). Reward: **5 Min Skip**. Buttons: **"Show me how"** (pops a hint bubble: "Sell at your plot's seller while it runs") and **"Skip 99 R$"**.
- **Points 6/100**. At 100 points: **"Kogane deposits your crates into your Binding Vow"**, i.e. the tutorial chain unlocks automation as its final reward.
- The right page is a **Rule book (8 pages)**: "Later cubes are… 1. Cursed Child 2. Jujutsu First Years 3. Cursed Womb 4. Mahito's Experiments 5–20. ???" (reveals as you discover them), then **"Variants multiply…"**:

| Variant | Multiplier | Odds |
|---|---|---|
| Normal | x1 | ~1 in 2 |
| Cursed | x1.5 | ~1 in 5 |
| Black Flash | x2 | ~1 in 7 |
| Special Grade | x3 | ~1 in 13 |
| Electric | x5 | ~1 in 24 |
| Jackpot | x10 | ~1 in 39 |
| Heavenly Restricted | x15 | … |
| Star | x20 | ~1 in 148 |
| Pure Love | x30 | ~1 in 338 |
| Ten Shadows | x50 | ~1 in 986 |
| Malevolent | x75 | ~1 in 2.95K |
| Honored One | x80 | token only |
| Christmas | x85 | token only |
| Admin | x90 | token only |
| Forbidden | x100 | token only |
  Page 8: "RULE: ??? — Kogane hasn't told you this one yet." (a teaser).
- Steps give a toast: **"Step complete: Drink a Cash Potion — 3 of 4 done"**.
- Potions open a **quantity slider** ("Drink 1 Cash Potion", 0–7) before Use.

**The real cash loop (corrected):** units make orbs → orbs become **Cursed Energy** stored at your plot → you **sell it at your plot's seller** to get cash. That's why my cash sat at $570M/$679M for long stretches while "Production 70.2K/s" showed over my plot. **Big UX lesson:** I played ~50 minutes and couldn't find where to sell. Only the quest hint told me it exists. If your game ever has a manual "collect/sell" step, put a **huge glowing seller with a live "$X ready" counter** right at the plot spawn, plus an arrow/beam from "Show me how".

**For JJBA Farm:**
- Copy the **guided "Chapter → Rule → steps" quest** with a JoJo narrator (Speedwagon or Jotaro: "Yare yare… drink a Luck Potion."). Each Rule teaches one system, gives small rewards, and the chapter finale unlocks automation (e.g. "Speedwagon Foundation auto-collects your Arrows").
- Put a **Variant multiplier/odds table inside the game** (a "Rule book"), with token-only variants as aspirational rows.
- A **"???" teaser page** for the next update.

## 27. Selling details
- The Sell NPC's **Sell Inventory** shows an itemized list ("1 Sealed Cube: Mahita's Experiments Cube $125K [x]") with a remove-X on each row, a **Total**, and **Exit / Confirm Sell**. An unopened cube sells back for **25%** of its $500K price.
- Main HUD "Sell" teleport ≠ your plot's seller (which sells Cursed Energy). Two different "sell" places is confusing.

**For JJBA Farm:** your single Zia Mori seller is simpler. Keep one sell point, and show the itemized confirm list before selling anything valuable.

## 28. More plot details (3:31 PM)
- **Upgrade Conveyor** cost jumps hard: Lv4→5 $100M, **Lv5→6 $25B**. That's a big wall (I had $680M).
- Units on the plot have a **level-up sign right in front of each one** ("$20.7K ↑ Lv 21 → 22", with **x1 / x10 / MAX** buttons). That's a nice cash sink at the unit itself.
- Units also have **"Talk" and "View" prompts** (Kiruru: Talk / View), so your own units can be inspected or chatted with.
- **Walk-on Robux pads again:** walking past the "2x Cash" pad on my own plot opened a **real Robux purchase prompt (129 R$)**. Closed it. It's the 2nd time it happened. These pads sit on the main walking route between the conveyor and the lanes.

**For JJBA Farm:** never put touch-to-buy Robux pads on walking paths. Use ProximityPrompt + a preview panel, never an instant MarketplaceService prompt on touch. Do add per-unit level-up signs with x1/x10/MAX.

## 29. Lucky Token wheel (3:35 PM)
- Inventory → Lucky Token → **Spin** opens a full-screen **"LUCKY TOKEN — 100x LUCK BONUS WHEEL — Spin to turn your Lucky Token into a Sealed Cube!"**: a big wheel with ~16 cube slices and an **odds list** (Cursed Womb 0.0000059%, Mahito's 0.13%, Kyoto 6.37%, Death Paintings 26.5%, Hidden Inventory 6.49%, Curse Users 0.1%, Disaster Curses 27.6%, Shibuya I 31.4%, Shibuya II 0.45%, Zenon Clan 0.3%, Perfect Preparation 0.2%, Tokyo Colony 0.14%…).
- Result card: **"YOU GOT: Cursed — Death Paintings Cube"** with a variant label, **Claim** (sends it to the hotbar as a carried cube), and SPIN again. Token counter top-right (x3 → x2).
- The wheel skips your conveyor level. It hands out cubes from higher tiers than you can roll (I'm on conveyor Lv5 and got Death Paintings, a Lv-4 3.4% cube, plus a chance at Shibuya). It's a good "catch-up / taste of later content" item.

**For JJBA Farm:** a **"Stand Arrow wheel"** token (from playtime, daily rewards and the jackpot) that rolls one Arrow from a tier above your current unlock. Show the odds list next to the wheel.

## 30. Plaza layout + Infinity Tower (3:39 PM)
- The Plaza has a **big update countdown sign**: "ADMIN ABUSE + CHRISTMAS UPDATE — 1d 23h 21m 11s". It builds hype for the next update in-world.
- Stalls: Traits, Upgrades, Rankings, **Weapons ("Boost your units!", with a "FREE ROLL!" sign)**, Cursed Jackpot, **Obby Portal**, **Infinity Tower ("Climb the floors!")**.
- **Infinity Tower** panel: a list of towers by story tier with difficulty: **Jujutsu Entrance (Easy, "Best: Floor 0") → Cursed Womb (Medium, locked: "Reach Floor 250 in Jujutsu Entrance") → Kyoto Goodwill…**
- Pick **4 sorcerers** (or **Equip Best**), then Start. The right panel shows **floor rewards** ("Floor 1+: Cash x80, Trait Fingers x2, Ranking Finger x1, Luck Potion x1, Cash Potion x1, Token Speed Potion x1…").
- The battle is a **card-vs-card auto battler**: my team power ⚔️41.8K / ❤️223K vs the enemy's ⚔️26.26. The floor counter ticks up fast, with **Exit / Auto: On-Off / Hide** buttons. I went **Floor 6 → Floor 50 in ~60 s** on Auto.
- This gives your **units a second use** (combat power), so a strong unit matters for income *and* tower progress. Plot skin buff "+10% fight speed" ties into it.

**For JJBA Farm:** an **"Infinity Tower" → "DIO's Tower / Heaven's Ascension"**: climb floors with a team of 4 Stands, each floor a JoJo villain (Floor 1 Gray Fly … Floor 50 Vanilla Ice … Floor 100 DIO). Arcs unlock at Floor 250. Floor rewards are your own items (Arrows, Rokakaka, potions). Auto mode + Hide lets it run while players idle. That's great for AFK retention.

**Tower problems I hit (avoid these):**
- On Auto the floor counter **jumped around** (6 → 50 → 24 → 67 → 36). It seems to restart runs silently, with no "Run ended at Floor X / Best: Y" screen.
- After ~9 minutes, **Exit gave only "Ranking Finger x1 + Cash $80"**. A flat **$80 is meaningless** when I have $680M. Tower cash rewards must **scale with income** (e.g. "X minutes of production"), like the Time Skip items do.
- Only 1 of my 4 team slots showed in battle. Make the team visible.

## 31. Status at 3:52 PM (playtest paused: usage limit)
- Cash $679.75M; 2 sealed cubes in hotbar (Mahito's, Cursed Death Paintings); 2 Lucky Tokens, 4 Weapon Rolls, 24 Trait Fingers, 101 Ranking Fingers left unused.
- Not yet explored: Weapons stall, Traits/Rankings, Black Market, Obby, Limited Time Quests, the plot's Cursed Energy seller.

## 31b. Session 2 (6:41 PM onward)
- On return, cash was **still $679.75M after ~3 hours idle**. That confirms nothing turns into cash until you sell your Cursed Energy. An idle player earns $0 and doesn't know why. **Big lesson: auto-convert, or show a big "Uncollected: $X — go sell!" warning.**
- When you rejoin, the Advent Calendar and "Join Event" popups stack up automatically. Too many popups at login.
- **Playtime rewards loop:** after all 12 are claimed, the whole board restarts (2m → 1h59m). It's an endless retention loop.
- **Curse Market (Black Market):** a rotating shop with a **20-min countdown** and **3 offers**, each a sealed cube with a **pre-rolled variant** (e.g. "Hidden Inventory — Electric — $2.5B or 320 R$"; "Tengen's Barrier — Heavenly Restricted — $185p"). Rule: "Each offer can be bought once per rotation." Carousel arrows. **JJBA idea:** "Pucci's Black Market" selling pre-rolled-variant Arrows every 20 min.
- **Ranking stall:** pick a unit and roll its grade: **F x1 (32%) → E x1.1 → D x1.2 → C x1.35 → B x1.6 → A x2 → S x3 (1%) → SS x6.5 → SG- x8 → SG x10 → CAL x14 (0.01%)**. Costs **$25.6K cash per roll, or 1 Ranking Finger**. "Use Fingers" gives **better odds and speed**, and the odds table updates live (F 32%→10%, S 1%→2%). **Auto Stop checkboxes** per grade (CAL/SG/SG-/SS/S) plus **Auto Roll**. **Pity bars** under it: SG 0/1500, CAL 0/4000. My test: D on the first roll, then Auto Roll hit **S after 30 fingers**, taking Junpai from $9.64K to $28.92K/orb. A finger pack sidebar sells 30/150/650/1500/5000 fingers for Robux. **JJBA idea:** a "Stand Stat Grade" roll (Power/Speed letter grades A–E like the stat cards in the show, plus a secret "∞" grade) using Rokakaka fruit as the reroll item, with auto-stop and pity.

- **Traits stall:** a separate roll from Rank. Traits mix cash with **combat stats**, which ties into the tower: **Limitless (0.01%) 3x cash/damage/health**, Fallen Angel (0.05%), Awakened (0.1%) 1.75x, **Demon King (0.5%) 1.2x cash, 1.5x damage, 1.5x health**, Gambler (0.5%) 2x cash, Possessed (0.76%) 1.5x damage/health, Sorcerer Killer… Each costs 1 Trait Finger. Same layout as Ranking: **toggle-switch Auto Stop per trait icon**, Auto Roll, pity bars (Fallen Angel x/1500, Limitless x/4000), and the trait icon appears on the unit card. My test: Demon King on Nobaba in 7 fingers ($27.91K → $33.50K/orb).
- **Stacking:** a unit's final income = base × **variant** × **rank** × **trait** × global boosts. Four independent roll layers on every unit give huge depth from a small roster. **This is the #1 system to copy.** For JJBA: Stand variant (Shiny/Requiem/…) × Stat Grade × **Stand "Personality/Ability" trait** (e.g. "Over Heaven" 3x, "Golden Spirit", "Ora Rush" damage), with tower combat using the same numbers.
- Both the Ranking and Traits panels open **just by walking near the stall**, so walking through the Plaza keeps popping UIs open. Use a ProximityPrompt (press E) instead.

- **Plot seller still not found.** Even after Kogane's "Show me how", the only guidance was a flat arrow decal on the ground that vanished once I moved. Make the guide a **Beam from the player to the target** that stays until the step is done.
- **Santa Gojo's sleigh** stands at the plot edge: "Hop on, reindeer: it's sleigh time! Catch the presents! Each one is worth 1, golden ones are worth 5. You can grab 100 each ride!" A mini-game feeds the Christmas currency (72 presents).
- **Limited Time Quests** hub near Sell: a "1:20:14:21" countdown sign, "Earn 2 auras and 2 exclusive characters". Its booth area sits next to a **"Skateboard R$ 99" purchase prompt**. Again, Robux prompts placed beside free content.
- A **"Black Market has restocked!"** banner pops up across the screen on every rotation, pulling players back to the shop.

- **Server-wide domain cutscene (7:00 PM):** the whole server got a ~25 s **full-screen cinematic** with letterbox bars, a dialogue line and a **SKIP** button. A courtroom shikigami holds scales: "Judgeman: Have you sold a character you promised to keep?" → close-up "Guilty." → the domain user (the "Higuruma's Domain" featured in the Jackpot) amid floating red papers. Then the world turns **dark with a red vignette** around the screen edge for the domain's duration. It's a very high-production, anime-accurate event that fires on a timer for everyone at once. **JJBA version:** a timed **"ZA WARUDO" event**: a cutscene of DIO stopping time (inverted colors, clock sound), then the world goes greyscale/inverted for 60 s with frozen orbs that pay 2x when time resumes. Others: "Killer Queen — Bites the Dust" loop event, "Made in Heaven" accelerated day/night (production x3 speed).
- The **playtime-reward board** showed both a "Join Event" popup and a red "!" badge again. Popups re-appear after every teleport or cutscene.

## 32. Prioritized roadmap for JJBA Farm (draft)
1. **Saving first**: DataStore player data with session locking and autosave, plus offline earnings on rejoin.
2. **Guided quest chain** (Speedwagon narrator, Chapter → Rule → steps). Its finale unlocks auto-placement. Fixes the "where do I sell/place?" confusion I hit.
3. **Clear core loop UI**: one glowing seller with a live "$X ready" counter, empty-slot highlights, buttons wired with `Activated`.
4. **Playtime rewards + daily streak + Lucky/Arrow wheel**: cheap, high retention.
5. **Stacked roll layers per unit** (variant × rank/grade × trait), each with odds tables, auto-stop, auto-roll and pity bars, and its own reroll item (Arrow fragments / Rokakaka / "Saint's Corpse part"). Highest depth for the least content. Add an in-game rule book with the odds and multipliers.
5b. **Rotating "Black Market"** (20-min restock, 3 pre-rolled-variant offers, once per rotation) with a screen-wide restock banner.
6. **DIO's Tower (AFK auto-battler)** with income-scaled rewards and a clear "run ended" screen.
7. **Events**: weather (Weather Report rain), a server-wide **cinematic "ZA WARUDO" event** (cutscene + SKIP, then a time-stop world tint and a 2x cash window), an update countdown board in the hub, and a repeating playtime-reward board.
7b. **Limit popups:** at most one popup at login, none after teleports, and stall UIs open on ProximityPrompt (E) instead of on touch.
8. **Monetization last, and fair**: no touch-to-buy Robux pads on paths; prompts only through a ProximityPrompt + preview.
