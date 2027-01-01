# Zuber

[![Test and release Zuber](https://github.com/itsspin/Zuber/actions/workflows/release.yml/badge.svg)](https://github.com/itsspin/Zuber/actions/workflows/release.yml)

Find a Warlock, compare fares and queues, and follow your summon through arrival and trade. Warlocks can recruit clickers, run a queue, and check where riders are waiting.

Zuber runs from a single addon folder in **World of Warcraft Forever** (interface 16001). It works independently and can also discover compatible drivers on shared channels. Network choice and pass tier never buy priority.

![Zuber Explore showing live openings and starting fares for eight destinations](Preview/Explore-30.png)

*Preview with fictional players. Real offers depend on your faction, realm and current driver activity.*

## Getting started

1. Download the [source ZIP](https://github.com/itsspin/Zuber/archive/refs/heads/main.zip) and copy only the inner [Zuber](Zuber) folder into the Forever client's **Interface\AddOns** directory. Check that **Zuber.toc** sits directly inside **Interface\AddOns\Zuber**. Restart the client after a first install.
2. Enable **Zuber** on the character selection screen. Disable any other summon managers for that character and reload. A second manager can treat Zuber's accepted request as an unknown ride and cancel it. If this conflict is detected, tracked bookings and driving are paused. Browsing and manual chat remain available.
3. In **Quick setup**, choose **Find a ride**, **Help a crew** or, on a Warlock, **Drive**. The examples are private. Preferences save as you go. Use **Skip setup** on any page. The guide waits during combat and leaves existing accounts alone.
4. Click the **Z** or type **/zuber**. Drag the window by its header. Right-click the button for Settings. Use **Launchers** to change placement.

Replay the [three-step guide](Preview/Setup-31-drive-1.png) with `/zub setup` or **Settings → Quick setup**.

## Zuber Shoutouts in 3.3.1

Choose **Settings → Zuber Shoutouts → Edit** or type `/zub shoutouts`. Choose a mode for this character. New players start with shoutouts off. The old **On** option maps to **Manual**.

![Review a ride to Undercity with the exact nearby message and a Skip button](Preview/Booking-331.png)

- **On request** (`/zub shoutouts request`) shows the exact line on your ride review. **Send request** tries to post in `/say` once your booking goes out. **Skip** leaves out the public line for this ride only. Your driver whisper works independently.
- **Manual** (`/zub shoutouts manual`) shows **Say nearby** when a matching summon arrives with a verified countdown. Click it to prepare a `/say` draft in WoW. Check the line and press **Enter** to send or **Esc** to cancel. If chat is already in use, Zuber shows a copyable line and leaves your draft alone.
- **Off** (`/zub shoutouts off`) disables nearby messages for this character. In all modes, the game's summon buttons never post to chat.

Use `/zub shoutouts` to [edit and preview five messages](Preview/Shoutouts-331.png). **Shuffle** randomly picks a saved line, avoiding the last one you posted. Choose **Use this line** for a favorite. Add **{stop}** once to include your destination or confirmed entrance. Unrecognized locations appear as “a mystery stop.” Save each edit before reloading.

Zuber starts the shared 15-minute cooldown when WoW reports your character saying the exact preview within one minute. If you don't see it, check chat before using `/zub say` within that minute to copy the line for this ride. Zuber never automatically retries. Chat restrictions, combat and instances pause posting. Check `/zub status` for the current mode and availability.

## Personalize your whispers

Open **Settings → Whispers → Edit** or type **/zub whispers**. Choose a message on the left. Insert **{name}** for the recipient's first name. For rides, **{stop}** fills in the destination or confirmed entrance and **{fare}** uses the quoted or agreed fare before tips. Zuber adds its tag. Check the [private preview](Preview/Whispers-32.png), then choose **Save message**. Changes apply across characters on this account. Gold dots mark drafts that will be lost on reload. Choose **Default** and save to restore the original wording.

- **Ride request** and **Thank you** each have an automatic sending switch. These switches take effect immediately. Your booking and rating still work with both off.
- **Ride drafts** cover checking availability, confirming an entrance and following up on a missing invitation, a queue or a missed ritual.
- **Driver & crew** offers separate drafts for riders, clickers and Warlocks. Use the message button in Drive, Studio, Clickers or Crew pay. Read the draft, edit it if needed and send it yourself.

The main tabs are **Ride**, **Drive** and **Clickers**. The old group check-in tools have been retired. Normal game invitations, group rosters, ritual prompts and crew agreements still work.

## Optional Zuber Helper for Windows in 3.2

Zuber works on its own. The separate [Zuber Helper](Helper/README.md) can remember which channels worked across your characters and look up driver names in a public directory. Install Zuber first. In the Windows app select your **_forever_** folder, realm and faction, choose **Install helper**, then restart WoW. No other helper is required.

Use **Settings → Network details** or `/zub helper` to see how many hints match this character. A hint can suggest whom to ask during an active search. Only a driver's own live offer can show up on Ride or trigger an alert. The helper never books a ride. To pause it, type `/zub helper off`.

For Light's Hope Chapel, use `/zub helper lhc` to check saved sightings on your realm and faction. A directory name alone has no destination. Type `/zub scan lhc` and leave Ride open for up to 45 seconds. The scan can check up to five drivers previously seen there and stops checking helper names once an opening is available. If the spot is quiet, `/zub watch lhc` watches for an opening for ten minutes.

**Local only** is available by switching off **Use shared directory** in the Windows app and syncing. With shared discovery on, the helper downloads the selected public list and server map via HTTPS. Local observations stay on this PC. After the first install, use `/reload` to pick up a new sync.

## Your first ride in 3.1

1. Type **UC** to search for Undercity. Choose [Review ride](Preview/Review-31.png) and check the fare. **Back** restores your previous page, search and filters. **Send request** starts a booking.
2. If the driver is busy, check the [replacement](Preview/Recovery-31.png). A 95s request can return an 85s alternative. Zuber uses the last fare as the ceiling unless you specified an alert maximum. Current limits, available gold, saved drivers and eligibility still apply. You choose whether to send another request.
3. **Track** follows the ride while you play. Check the group's invitation and summon prompt. After landing, the [trade card](Preview/Trade-31.png) separates the agreed fare from any optional tip. Type the gold in game, check the recipient and confirm. Click a star to rate the driver.

On a Warlock, [Drive](Preview/Drive-31.png) helps you find two helpers before taking requests. You can also [start paused](Preview/CrewPaused-31.png) and recruit while listed. The shift can resume as soon as the crew and supplies are ready.

Use **Aa** in setup, **Settings → Large text** or `/zub text` for 20% larger text and controls where space allows. Toggle again to restore your zoom. **Reduced motion** keeps the summon glow steady and skips transitions.

## Explore and Driver Studio in 3.0

On [Ride](Preview/Ride-30.png), choose **Explore** or type `/zub explore`. Try `/zub explore brd` for Blackrock Depths.

- **Open now** filters to recent, exact openings. Sort stops by lowest fare, number of open drivers or name. **Pinned** keeps your starred destinations together. Driver rankings stay independent of pins.
- [Hover over a stop](Preview/Peek-30.png) for eligible fares and reported queues. Picks consider your fare limit, available gold and driver ratings. Advertised openings can include drivers who fall outside those limits.
- **Right-click** for Ride picks without scanning or booking. **Left-click** starts a destination scan when available. Select **Back to Explore** on the highlighted destination to return to your filters and page.

Warlocks can open `/zub studio` and choose **Demand**. [Now](Preview/Forecast-30.png) puts uncovered calls first, then compares recent calls per other open driver. [Next](Preview/Next-30.png) shows the next two-hour UTC window. The 14 squares run from oldest to newest. Gold marks calls on the same weekday in both previous weeks. At least three days with calls are required for a historical suggestion. Driver counts always describe the current market. **Track** follows the stop in Scout without moving your listing.

## Ride tracker in 2.9

On an active ride, choose [**Track**](Preview/Track-29.png) or type `/zub track` to follow your summon with the board closed. The **+** and **−** buttons expand and collapse the tracker. Shift-clicking its header also toggles the details. Click the header normally to reopen the board.

- The [expanded tracker](Preview/Companion-29.png) keeps the agreed fare, driver, rating and elapsed time together. When the driver shares an estimate, you can see how recently it arrived. A stale estimate disappears.
- **Whisper** opens chat. When **Check in** appears, it offers an editable message. You decide when to send it.
- After a confirmed landing with a fare due, [**Open trade**](Preview/Landed-29.png) uses the current trade partner. Check the name, enter the amount and confirm in the game. The tracker steps aside for the summon prompt and trade window.

## Driver Studio in 2.8

Warlocks can open **Drive → Studio** or type `/zub studio`. Shift-click the driving tracker to return. Drag the header to move Studio, press Escape to close it, or use **Drive** for the complete queue. Opening Studio leaves your listing and auto-invite setting unchanged.

- [Queue](Preview/Studio-28.png) shows the next job, fare, rider rating, helpers and free shards. Accept, invite or open trade when the matching action is available. Low ratings need review on the [full board](Preview/Drive-28.png). Target the rider and cast in game. **Finish queue** pauses new requests until you reopen or the last rider leaves.
- [Earnings](Preview/Ledger-28.png) or `/zub ledger` shows the last eight shifts. Estimated net subtracts agreed clicker shares from settled receipts. Shares apply to base fares only. Tips stay with the driver. Net per open hour starts after one minute accepting requests. A manual payment note stays out of earnings. Older shifts show gross when crew shares are unknown. Pay helpers in game.
- [Demand](Preview/Outlook-28.png) shows up to three stops. Recent calls from the last five minutes come first, with uncovered stops preferred. A historical suggestion requires calls during the same two-hour UTC window on at least three of the previous 14 days. Only the current realm and faction count. The chart beside each stop opens fare trends.

Warlocks keep up to 512 local records of which stops had a call in a time window. This history contains no player names, message text or individual call times. It never creates listings, triggers alerts, sets fares or changes rider matching. Coverage depends on the calls and ads received by this character.

## Express and launchers

**Keep a smaller window.** [Express](Preview/Express-26.png) shows three shortcuts and a destination search. Choose a stop or type `/zuber express uc` for Undercity. Compare [value, wait and price](Preview/Express-Fast-26.png) in place. Review opens the full quote and checks for changes. You can always return to the board. Typing stays local until you choose a destination.

**Choose your button.** Open [Settings → Launchers](Preview/Launchers-26.png) or use `/zuber access`. Select Full window or Express for left-click. Shift-click opens the other view and right-click opens Settings. Previous choices to hide the minimap button are preserved.

- **Auto** uses the native ZulUI bottom bar when available, with an optional label. Reorder the block under **Info bar → Blocks** in ZulUI. Without a visible block, Auto uses the minimap or a floating Z.
- **EllesmereUI DataBars** can pin **Broker Plugin → Zuber**. Use Hidden in Zuber to keep only your pinned broker button. Remove that entry in DataBars to hide it too. Minimap organizers control the position of buttons in their own trays.
- **Floating Z** gives you a single draggable icon. **Hidden** switches off the launchers managed by Zuber. The `/zub` shortcut works with all buttons hidden. The standalone addon requires neither UI.

**Check the area.** [Nearby](Preview/Nearby-26.png) groups other stops in the same zone. The listed fare buys a summon to the displayed drop-off. You travel the rest of the way. Distances, when available, compare recent reported positions in a shared map coordinate system. They do not account for walls, water or safe paths. An alternate stop cannot complete a route leg for the original destination.

**Track five stops.** Use [Ride alerts](Preview/Alerts-26.png) to set independent ten-minute alerts. **Saved drivers** adds a separate one-time watch for a starred driver opening at any recognized stop. A qualifying offer can be reviewed for up to 45 seconds. Price changes, closed listings and expired alerts are checked locally. Watches send no chat or booking requests.

**Review fare trends.** [Fare trends](Preview/Trends-26.png) shows 14 days of local observations for a stop. Each hour retains a median from the largest sample of at least three drivers. History is limited to 1,024 summaries per character and separated by faction and realm. It stores no names. Typical prices need five prior hours across at least three days. The chart prefers the current six-hour period and labels a broader fallback. A price hint requires a difference of at least 50% and 25 silver outside the historical middle half. It never changes a fare or penalizes a driver.

**Hear about unmet demand.** As a Warlock, track a stop in [Scout spots](Preview/Opportunity-26.png) and enable **Alert me**. Two distinct calls in five minutes with no open driver can trigger a local notice. Repeat alerts are limited to one per gap with a five-minute cooldown. Tracking ends on reload.

**Recover after a connection change.** World entry rechecks channel memberships and missing message listeners. Recovery respects combat and existing traffic limits. A duplicate broadcast cannot extend the same short burst indefinitely. Zuber never rebooks as part of recovery.

## Ride picks

**Find the right stop.** [For you](Preview/Suggestions-25.png) uses a recognized group finder destination, available quest information and recent trips to suggest where to go. Your pinned stops keep their places. Choose **Picks off** in **Browse stops** to disable suggestions. Quest details stay local. Four new [capital postcards](Preview/Capitals-25.png) join the collection.

**Pick a ride.** Select a stop and choose **Ride picks**, or type `/zuber picks uc`. All three options respect your fare and route limits. **Cheapest** uses the lowest eligible fare. **Best value** weighs fare, queue, crew, fresh replies and your own trip history. **Fastest** compares the midpoints of estimated wait ranges. You still review the driver and fare before booking.

The wait includes your own ritual and the line ahead. A compatible driver must report a full crew, a known queue and three to five consistent recent ritual intervals. Timing disappears after 45 seconds without a fresh report. Zuber then compares known queues or leaves the estimate unavailable. Group invites and travel can add time. When the same driver wins every category, one card shows the fare and you can choose how Zuber should look for a replacement.

**Recover a missed ride.** [Review another offer](Preview/Recovery-25.png) with the difference in fare. Each missed driver sits out recommendations at that stop for two minutes. Your original ride preference, saved-driver filter and alert conditions still apply. If the ride came from an alert, you can restart it when there is no match. A replacement always needs your approval.

**See who is available.** Open [Network details](Preview/Discovery-25.png) in Settings or type `/zuber network`. Check both connections, see counts for busy or filtered listings and follow a suggested fix. If the only qualifying driver becomes unavailable, a focused search can resume within its original time and channel limits.

**Check your history.** Hover over a listing to see [reported ratings, your reviews and verified trips](Preview/Proof-25.png) separately. Zuber checks your recent character history for a detected landing on a known realm and, for paid rides, a matching completed trade for at least the fare. A manual receipt or a driver's own report cannot establish verification. Warlocks see their own verified paid trades with returning riders. These counts stay on your character.

**Choose where to drive.** Use **Scout spots → Demand** or `/zuber demand` to explore [eight regions](Preview/Demand-25.png) inside Zuber. Look for calls from the last five minutes with no open drivers. Compare recent asking prices with your paid base fares over the past seven days among the last 40 arrivals. Tips are excluded. Entrance prices use only offers and receipts for the specific door. Tracking a stop lasts for this session and adds no world map pins.

## Ride and crew tools

**Pick a destination first.** Open [Explore](Preview/Explore-30.png) from Ride or type `/zuber stops`. The directory covers 123 destinations even when nobody is advertising. Choose a card to check for drivers. Pin up to 12 stops per character. The newest three get shortcuts on Ride. Your last eight distinct completed stops appear in the directory. These shortcuts never affect driver ranking. A general area fare cannot set the price shown for a confirmed entrance.

**Wait for the right fare.** Enter a destination and select [Alerts](Preview/Alert-24.png) or type `/zuber alert uc`. Choose a maximum in gold, a queue length and whether the driver must report two helpers. Leave the price blank for any fare within your existing limits, or enter **0** for free. Unknown details fail an explicit queue or crew filter. You can review the lowest eligible price now, or listen locally for one new opening for ten minutes. A reported helper count cannot guarantee a click. The [tracker](Preview/Tracker-24.png) keeps the new quote handy for up to 45 seconds. Your conditions are checked again before sending a request.

**Keep the window closed.** Drag the tracker to move it, left-click to return or right-click to hide it until you reopen Zuber. Progress runs from request through trade. If the invite or ritual stalls, **Check in** opens an editable whisper. If the group falls apart, you can review another driver. Zuber never requests a replacement automatically.

**Run the crew.** [Drive](Preview/Dispatch-24.png) highlights the rider who needs attention and lets you jump across queue pages. [Clickers](Preview/Helper-24.png) can check their remaining shift, see estimated earnings and ask for a missed pay update. Settlement notes stay private. Reloading ends helper agreements.

**Check both networks.** Use `/zuber status` to see which channels connected, whether messages registered and what paused a search. The four rotating checks now sample two slots from 1–100, one from 101–400 and one from 401–1,600. Visibility still depends on sharing a channel. Some clients filter fares below 50s. Zuber continues to allow free summons.

## Planning and travel

**Where is my summon?** After joining a compatible group, watch the [live queue](Preview/Queue-23.png) for the number of riders ahead and the estimated helper count. Your driver can report a shard shortage or combat delay. Wait ranges require at least three recent, consistent intervals between successful rituals. Queue order can change. A status message cannot accept a summon or change your fare. If updates stop for 24 seconds, the details disappear. Older drivers still show normal trip progress.

**Spend less.** Set a private **Fare limit** in gold on the Ride page. Enter **1.25** for 1g 25s, **0** for free rides only or clear the field to remove the cap. [Compare](Preview/Compare-23.png) shows up to three eligible fares and counts skipped offers. You can inspect higher prices on the full board. When the game reports a balance, Instant Match skips unaffordable quotes. Zuber checks again when you book. Watch for partner and denomination warnings in trade.

**Plan a run.** Open [Routes](Preview/Routes-23.png) to save a dungeon itinerary or up to five custom stops per character. Choose **In order** for a fixed route or **Any stop** with a budget to see the lowest eligible price across remaining stops. The smaller of your per-ride cap and remaining route budget applies to matching legs. Completed rides advance the plan, including tips in your spending. You review each booking and pay each driver separately.

## Finding a summon

Try a localized map name, accented destination or a map ID such as `map:1458`. Zuber uses the names your game provides. A region or map ID alone never proves that a driver is at a particular dungeon entrance.

**Try Instant Match.** Click a destination card or type `/zuber uc` for Undercity. A recognized destination starts a search after a short pause. You can switch spots without sending a query for every click. Choose **Review ride** on the recommendation to open the driver's quote. To jump straight to the quote, type `/zuber match uc`. If there is no fresh match, the browser keeps checking the spot for up to 45 seconds. Only **Send request** books a ride.

Instant Match defaults to the **lowest eligible fare** at your exact stop. Ties use replies, crew size, queue and your own trips. In **Settings**, click **Lowest fare** to switch to **Balanced** and let those factors outweigh price differences. New offers and price reductions count as soon as they arrive. Stale ads and drivers with personal or reported ratings below 3/5 stay out of recommendations. You can still inspect their listings. A high score reported by a driver's client gives no ranking bonus.

Use the search box for a destination, abbreviation or driver. **Popular first** prioritizes places with more open drivers. Each shortcut shows the number of advertised openings and the lowest listed fare. Click **Show all spots** to clear the destination. The **Saved** filter shows your starred drivers when they are broadcasting. **Open only** hides full, paused and busy drivers. Cards, destination shortcuts and Instant Match respect these filters. The mouse wheel changes pages.

**Widen the search.** Type `/zuber scan uc` or enter **Undercity** in the search box and press Enter. The Scan button also works for a recognized destination. These manual scans clear Saved and Open only so you can see who is busy while you wait. Leave the browser open for up to 45 seconds. The footer counts drivers asked, leads found and new openings. **Stop** keeps the result filter. Changing the search, selecting a driver or leaving the browser stops the scan.

**Everyone busy?** Select **Watch spot** or type `/zuber watch uc` and close the window. For the next 10 minutes Zuber listens for new openings, including a busy driver becoming available. Use **Stop alert** for one stop or `/zuber watch off` to clear all alerts. Changing realms, requesting a ride or starting a shift also ends all watches.

Hover over a listing to compare **From you** (your own reviews of that driver) and **Reported** (the average and count shared by their client). **With you** shows your experience with that driver across this character's latest 128 requests. Average reply time uses first responses on successful trips. Cancellations, lost groups and connection failures do not lower a driver's score. This history stays local.

Nearby summoners can show a badge above their friendly nameplate when the game displays one. Toggle **Settings → Driver nameplates** to hide or show these badges. Zuber leaves the game's nameplate settings alone.

**No fresh match?** After selecting a destination, use **Call drivers → Send call** to share interest on one faction addon channel. The confirmation shows which stop you’re sharing. Your character name is visible to channel listeners, along with your realm group, faction and destination. Zuber counts distinct callers at each stop for five minutes. A call is optional and does not start a booking, a watch or a visible chat message. You can call once every five minutes per session while ungrouped. **Watch spot** works privately, with or without a call.

**SmartMatch** is the default list order on new installs. You can choose a different list order independently of Instant Match. SmartMatch and Balanced weigh the first two riders ahead like 10 silver each and each additional rider like 20 silver. With other factors equal, an open 1g ride can beat a 50s offer with four ahead. Your quoted fare, actual wait and queue position never change. Each personal star above three offsets 10 silver in SmartMatch. Instant Match distributes otherwise identical recommendations across different riders, with a stable choice for each rider. **Trusted** prioritizes your highest personal scores. SmartMatch and Trusted move scores below 3/5 to the end of each availability group. Click the sort button to cycle through those modes, fare, shortest line, most recent or destination. Returning players keep their previous choice.

### At the Door

Try `/zuber brd`, `/zuber dmn` or `/zuber strat ud`. Zuber recognizes ten entrances across Blackrock Mountain, Dire Maul and Stratholme. **At door** means the driver explicitly listed that entrance. **Area only** means you may need to walk. You can check the drop-off via **Whisper** or deliberately request the area ride. Only entrance offers qualify for an entrance match or opening alert. After sending stars for a door trip, you can privately note whether you had to walk. Zuber remembers your last 96 notes per character, separate from the rating.

Press **M** to see summon pins on the [default map](Preview/WorldMap.png) or [OpenMap](Preview/OpenMap.png). Pins are on by default. A saved choice to turn them off carries over. Use **Settings → Map pins** or **OpenMap → Show → Zuber summons** to change this. Type `/zuber map` to enable pins and open the map.

The number on a pin counts nearby drivers. A mint rim means at least one driver has an opening. Click to compare stops, entrance details and fares without booking. Hold **Shift** to hide the pins temporarily. Only recent listings with usable coordinates appear. The full list remains available when combat, missing coordinates or an unsupported view hides pins. Both previews use sample listings on schematic maps.

**Ride progress** shows Review, Request, Invite, Ritual, Trade and Rate. Trade lights up when Zuber detects arrival. Free rides skip payment. Your game prompts and trade confirmations stay under your control. The short animations stop when they settle and respect reduced motion.

Open a row to review the character, price, party size, and available map coordinates. Older listings and unknown realms can trigger a private availability check. **Check driver** lets you request a new ad manually. **Send request** contacts that driver. **Whisper** opens a chat draft for manual contact. Choose one method. Drafts require you to send them in game and do not start a tracked ride.

**Ride whispers** are on by default. When you click **Send request**, Zuber also whispers your driver the destination and quoted fare. Hover over the button for the wording. Custom locations use “your spot” to avoid repeating untrusted text. A successful star rating adds a short thank-you to the driver. Automatic retries, cancellation and skipping the rating send no visible chat. If the game blocks a whisper, use the manual chat button after combat. You can turn off **Settings → Whispers** and keep tracked bookings and ratings.

**Browse** returns to the board without cancelling. Choose **My ride** to resume. If a driver reports a ritual but no in-game prompt appears after 20 seconds, Zuber sends a private missing-prompt notice to the driver. A driver who has not started casting may be busy. Contact them by whisper.

**If a request falls through**, the trip screen can offer another driver at the same destination after a decline, timeout, unreachable driver or lost group. Zuber waits briefly for a missing roster to recover. Select **Review ride** to inspect the new driver and fare. Without a match, try **Watch 10 min** for a private alert or **Search spot** for a broader scan. Zuber skips recently unsuccessful drivers for two minutes. You decide whether to send another request.

Keep the window open or watch the small tracker. Left-click the tracker to reopen Zuber, or right-click to dismiss it. Accept group invitations and summons through the normal game prompts. A banner announces the ritual. When the game offers your summon, the aura settles into a steady glow until you accept, decline or the prompt expires. Choose full motion, reduced motion or off in Settings. The `/zuber aura` preview fades automatically.

## Recovering a ride

When the game saves your character during a UI reload or logout, Zuber saves a small record of your current trip. Return to the same character within two minutes and use `/zuber ride` to review it. An active ride can resume if it is still valid and the driver is in your group. Recovery never repeats the booking. A crash can prevent the game from saving. If you are unsure whether the driver is still expecting you, whisper them before requesting another ride.

If a trade was interrupted at arrival, check your gold and confirm with the driver before paying again. Zuber can reopen the manual payment review or restore the latest matching unrated receipt. Recovery never transfers gold or submits a rating.

## Trade, ratings and Zuber Pass

Hover over a listing to compare the driver's reported score with your own reviews. At arrival and trade, **Shared** shows the average and review count from the driver's addon. When it supplies no score, **From you** shows this character's average for that driver. **No shared rating** means neither is available. A landing count and average summon time tell you about activity and speed. Neither contributes to a star rating.

When you arrive, click **Open trade** or let the driver open the trade. The fare card shows the partner, destination, agreed fare, current offer and driver’s shared score when available. **10%, 20% and 30%** preview a total with an optional tip rounded to the nearest copper. Click the same button again to clear. Each new trade starts with no tip selected. As you enter gold in the game's trade window, the card updates the balance, shows **Fare matches** or highlights a possible tip. Check the partner and items, then confirm the trade yourself. Zuber never enters, sends or accepts gold.

A matching trade requires the expected character, at least the agreed fare in one trade, no gold offered in the opposite direction, and the game's trade-complete event. The full fare with zero tip counts as paid in full. If payment was split across trades, check the amounts and use manual confirmation to avoid paying twice.

If the game does not report the agreed payment, verify that it went through before using **I already paid** and **Confirm paid**. This records a manual trip and never initiates another payment. A driver's completion notice by itself does not award a ride.

Hover to preview one to five stars after the trip. **Clicking a star immediately sends your rating** to the original driver. If sending fails, click a star to retry. Choose **Skip** to close without rating.

Open **Zuber Pass** to see your character's rider rating. Warlocks also see their driver rating. **Stars you gave** marks the ratings you left on recent trips. Zuber keeps your latest 20 completed trips and your ride count across characters. Bronze starts at 3 rides, Silver at 10 and Gold at 25. Your next request carries your tier and ride count. **NO VIP Privilege** means your badge leaves fares and queue order alone.

Open **Zuber Pass → Passport** to browse twelve postcard themes, see first visits and preview the summon aura for a stop. Seven cosmetic titles unlock as you explore. The initial album uses retained Zuber receipts. Older rides without receipts cannot be recovered. Future stamps stay in the album even when the receipt ages out.

## Helping with the ritual

Open **Clickers → Volunteer** to see Warlocks recruiting helpers. **Offer help** contacts a specific Warlock. **I can click** announces your current zone to the faction channel for up to 30 minutes. **Stop listing** withdraws that announcement. Warlocks can use **Find clickers → Ask for clickers** before starting a shift. The Warlock chooses whom to invite. Answer crew requests and game party invites separately. Agree on any split by whisper and click the ritual portal yourself. Leaving a crew does not remove you from the game party.

**Helper agreements.** When recruiting, choose a percentage per helper and a duration. A compatible volunteer can review your terms before joining. Use [Crew pay](Preview/Clickers-23.png) for a session estimate based on verified fares while the helper is grouped and on shift. Tips are excluded. Both parties should check the final amount and settle in trade. For helpers without this feature, agree by whisper.

## Offering a summon

Check [Soul Shards](Preview/Capacity-23.png) before opening. Your personal reserve and commitments to existing riders reduce available stock. When your usable supply runs out, Zuber pauses new requests. **Finish queue** closes intake until the last rider finishes or you choose **Reopen**. Use **End shift** to close immediately.

**Fare guide** compares other drivers at your exact destination. It uses open and busy first-hand ads less than two minutes old, one per summoner, with matching faction and realm. All realms uses the automatically detected realm for comparisons. If that is unavailable, choose a realm in Settings. Your filters and ratings do not affect the figures. Use refresh to ask for listings.

The guide displays the average and range of asking prices. Three or more drivers unlock **Use** to copy the median, rounded to silver. The difference beside your draft compares it with that suggested amount. You can edit it freely. Riders also see the local median on qualifying quotes. The sample can be small and the prices come from other players. Enter **0** for a free trip. Zuber completes a free ride on arrival without trade. Other clients may enforce their own minimums.

**Scout spots** or `/zuber scout` highlights stops with thin coverage. Fresh queues and voluntary rider calls are the strongest clues. For ranking, the board takes the larger of the total advertised queue and twice the number of callers, caps it at eight and divides by one plus the number of open drivers. Ties favor fewer openings, then your own verified paid rides in the last seven days among the last 40 arrivals. **Fewest open** reorders the other stops. A full group alone never counts as a waiting rider. Calls can outlive a booking, so demand can change before you arrive.

Use **Track** to keep a spot visible during this session. Travel there and verify the destination before going live. Tracking leaves your location, price and active listing alone. If your queue is empty, a tip can point to another stop with recent activity. Drivers waiting on a trade keep that rider in the service list but leave them out of the advertised waiting count.

On a Warlock, open **Drive**, check the spot, and set the fare in gold. For example, **1.50** means one gold and fifty silver. Have your helpers and materials ready. **Go live** announces your destination, location, fare, faction, group capacity, and queue. End the shift before moving away. Moving out of the area also closes it.

**Ritual crew** includes the driver and two nearby helpers. Choose **Find helpers** to review volunteers without losing your draft. **Start paused** shares the listing while you recruit. At regular stops, **List early** lets you take requests before both helpers arrive. It defaults to off and respects saved preferences. Once both helpers are present, losing one pauses new bookings and invitations while keeping current rides.

For an entrance, type a supported stop such as **BRD** and choose **Confirm entrance** only when standing there. The claim resets when you edit the destination or start a shift. A confirmed entrance always waits for two helpers. Zuber estimates availability from the party or raid, excluding riders and checking connection, AFK, death and nearby status where the game allows. It cannot guarantee a player will click.

**Drive → Earnings** shows eight recent shifts per character. **My pace** groups them by stop on this realm and faction. After a minute open for business, the rate includes tips and idle time while accepting requests. Full, paused and winding-down periods are excluded. Earlier shifts without open time keep their totals. The separate split calculator can model shares for one to four helpers.

**Auto-invite** is on by default while you are live. It accepts matching requests and attempts group invitations, accounting for available seats, combat, and invite permissions. Toggle it off in Drive to handle requests manually. If an invite is blocked, use **Invite** in the queue. Have one addon manage the shift to avoid duplicate replies.

Target the grouped rider and cast your ritual normally. Zuber watches ritual events and updates the rider. If the game misses a step, use the status buttons in the queue. **Trade** opens a trade with an arrived rider. A confirmed matching payment completes the ride. **Finish** is also available for manual closure. Logging out or reloading ends the driver's shift and queue.

## Reviewing riders and fares

Open **Drive → Ride log** or type **/zuber log** to see the last 40 arrivals, lifetime verified earnings including tips, and the amount of those tips. The queue footer shows earnings for the current shift. Choose **Rate rider** and click a star to save your review. For a compatible rider within 15 minutes of completion, Zuber also sends it privately right away. **Retry rating** resends the same score if sending failed. Otherwise the review stays on your character.

After a completed ride, Zuber keeps a short receipt reference on the character for up to 15 minutes. This lets a matching incoming rating count once even after a UI reload. Delivery depends on the other player's client and connection.

Use **Finish** after arrival if a trade is missing. **Review fare** lets you confirm a payment manually or select **Unpaid & block** and confirm again. First check the rider, trade, and agreed amount. Missing trade events and missing tips never create a block. Manual payments stay separate from verified income. **Blocked** lets you undo a block even after the trip leaves the log. The blocklist is private to this character and only affects future requests to you.

Scores under **3/5** warn both sides. Low-rated drivers require a second confirmation. Low-rated riders wait for manual acceptance even with auto-invite enabled. New players without ratings receive no penalty. Personal reviews stay on this character. Zuber includes your received driver average and count with your listings and your rider average and count with requests to compatible drivers. **Reported** scores come from the other player's client and can be missing or inaccurate. A high reported score cannot override your own low rating. There is no central reputation service.

## Discovery and privacy

**The Zuber network** uses `ZuberH` for Horde and `ZuberA` for Alliance. Zuber joins automatically and keeps listening to compatible shared channels. Drivers and clickers can post on both networks. Duplicate offers for one driver appear once, carry the same price and count once in local fare comparisons. Channel choice never affects ranking. On native connections, Zuber uses its own addon messages for requests, trip progress and private ratings. Older clients continue to use their existing message format.

In **Settings**, the signal badge shows the active Zuber channel. A number after the name means additional Zuber channels are connected. **Shared only** means the native channel is unavailable and shared listings can still work. Choose **Network details** or use `/zuber status` to print diagnostic counts in your own chat. This does not send your diagnostics to other players.

![Zuber network and shared channel status in Settings](Preview/Settings-22.png)

If a native channel is unavailable, Zuber tries numbered channels through 8. After seeing at least 12 distinct local players send matching queries or visible offers during a one-minute observation window, it can connect to one additional native channel for the session when chat slots permit. This helps drivers reach riders on a busy network. Channels are temporary. Visibility depends on both clients sharing a working route. The addon cannot guarantee coverage across every channel or server.

Zuber listens for first-hand listings on faction channels. It reuses existing memberships, skips inactive slots and gives new joins up to four seconds to settle. Opening the browser requests direct replies and staggers shared requests across two faction channels. A quiet board can also check a legacy channel. When two riders ask a Zuber driver on the same channel during a reply cooldown, the driver can answer both with one public listing. Rider names stay out of that listing. Private checks stay private.

**Looking** means Zuber is checking for a fresh opening. Keep the browser open for up to 72 seconds. When needed it checks up to three additional ordinary channels and four rotating meeting points, one at a time. Extra checks pause in combat, in instances and while the browser and driver tools are closed. They end once a fresh local opening arrives or the search expires. Zuber can release a temporary slot it opened for a check. It leaves pre-existing memberships alone. It remembers a productive faction channel number per character and realm for up to a day. It never needs another addon's saved data.

**Quiet** means the search ended without a fresh opening. Zuber keeps listening. Use **Refresh** when the countdown ends to try again. No guild or ordinary whisper history is read. The addon never runs text it receives.

A destination scan keeps looking for your stop even after an unrelated offer arrives. It shares the same time and channel limits as the wider search. A destination scan can ask up to five current advertisers about the selected stop and check up to five leads, with eight private addon requests total per scan. One recent report can trigger a direct check. Reports from several drivers get priority. The browser can also check up to two sources and two leads while you browse without a destination scan. Fresh leads for your chosen stop carry over into the focused search. If there are no openings, Zuber can use one check to ask a driver who replied earlier in this session for a new listing. These checks never transmit free-form search text, post to public chat, send visible whispers or book a ride.

Only offers sent by the advertising character are listed. No seeded players or relay rosters are displayed. The same visibility and price rules apply to every driver. Network choice, supporter status and cosmetic badges have no effect.

The time on a row is the age of the latest advertisement. **Open** is an advertised status, and **Replied** indicates a recent direct listing. **Recheck** flags an old or unanswered listing. You can still whisper the driver, but booking requires a fresh offer or reply. Choose **Settings → Listing freshness → Last two minutes** to hide older ads. Game reports that a recently contacted driver is offline remove that listing. Closing announcements also remove rows immediately. Listings without updates expire after 11 minutes, or 150 seconds on the legacy channel. A driver may leave before an announcement expires. Realm boundaries, faction, unavailable channels, server restrictions, version changes, missing broadcasts, and throttling can all limit who you see.

If the list is empty, hover over the connection indicator beside **Zuber** for a diagnosis. Click it to open **Settings** or type `/zuber status` for channel counts and scan results. **Limited** means some channels are still unavailable. **Realm?** can mean Auto needs help or that your manual selection differs from the detected realm. Auto checks the game's realm names, then known server IDs from your own character. If neither is available, it keeps otherwise eligible offers. Select the exact world manually or click **Use Auto** to try detection again.

Your preferences and pass history survive an update. Character data includes saved drivers, realm selection, the last fare, personal ratings, local request outcomes and a short-lived record for ride recovery. Live listings stay in memory.

| Command | Action |
| --- | --- |
| /zuber or /zub | Toggle the window |
| /zuber access | Choose button placement and click behavior |
| /zuber minimal | Show one draggable floating Z |
| /zuber hide or /zuber show | Hide Zuber’s launchers or restore the previous placement |
| /zuber express uc | Check Undercity in the compact window |
| /zuber nearby uc | Review other drop-offs around Undercity |
| /zuber alerts | Manage five destinations and a saved-driver alert |
| /zuber trends brd | Inspect typical fares for the Blackrock Depths entrance |
| /zuber brm | Check Blackrock Mountain with your current filters |
| /zuber match uc | Review a recommended Undercity quote or check for openings |
| /zuber picks uc | Compare value, timing and price for Undercity |
| /zuber network | Inspect connections, listing counts and recovery options |
| /zuber demand | Open the regional driver demand map |
| /zuber scan uc | Check Undercity for up to 45 seconds |
| /zub helper lhc | View local Light's Hope Chapel history without contacting anyone |
| /zuber stops or /zuber stops brd | Browse destinations or look up a specific stop |
| /zub explore or /zub explore uc | Open Explore or find Undercity |
| /zuber alert uc | Set a private fare, queue or crew alert for Undercity |
| /zuber watch uc | Alert once when a new Undercity opening appears within 10 minutes |
| /zuber watch off | Clear all opening alerts |
| /zuber list | Browse without cancelling |
| /zuber ride | Reopen your trip |
| /zuber limit | Set a private fare cap and compare the current destination |
| /zuber routes | Plan stops and track a trip budget |
| /zuber clickers | Volunteer or find helpers |
| /zuber drive | Open the driver view |
| /zub studio | Open compact Driver Studio |
| /zub track | Follow an active ride in the expanded tracker |
| /zub ledger | Review receipts and estimated earnings after crew shares |
| /zuber scout or /zuber market | Compare local coverage, calls and prices or track a destination |
| /zuber log | Review arrivals, rate riders, manage unpaid fares and unblock riders |
| /zub whispers | Edit and preview ride, driver and clicker messages |
| /zub shoutouts | Choose and preview optional nearby messages |
| /zub say | Copy a recent unconfirmed shoutout for the current ride |
| /zuber settings | Adjust realm, ride whispers, driver nameplates, listing freshness, minimap button, scale and effects |
| /zuber setup | Replay the three-step guide and adjust your preferences |
| /zub text | Toggle larger text and controls while keeping your personal zoom |
| /zuber hq | Review your shifts and calculate clicker shares |
| /zuber map, map on, map off | Open the map with pins or change the overlay preference |
| /zuber passport | Browse stamps and preview regional auras |
| /zuber pass | View your pass, received rating and recent rides |
| /zuber aura or /zuber aura uc | Preview the default or destination aura |
| /zuber status | Show version, faction, realm, server node, active routes, refusals, extra checks and listing counts |
| /zuber reset | Center the window, restore normal scale and reset the tracker |

## Development

Use Python 3.12 and run `python -m pip install -r requirements-ci.txt` to install the test dependency. See [Releasing Zuber](RELEASING.md) for GitHub and CurseForge publishing.

From the project root, run the commands below with Python 3 and the indicated dependencies. None of the development tools or sample characters are loaded in game.

| Command | Purpose |
| --- | --- |
| python tools/check.py | Run Lua 5.1 scenarios and multi-client simulations with Lupa. Audit the release tree. |
| python tests/rehearsal30.py | Rehearse two riders, one driver and two helpers in a single party. |
| python tools/explore_preview.py | Render the Explore directory, hover card, Ride board and Driver Studio forecasts. |
| python tools/icons.py | Draw the glyphs and logo with Pillow. |
| python tools/textures.py | Generate landscape and glass textures with NumPy and Pillow. |
| python tools/aura.py --preview Preview/Aura.png | Draw and preview the summoning effect. |
| python tools/stamp_art.py | Generate the original travel postcards and aura halo. |
| python tools/preview22.py | Render the entrance, trade, crew, receipt and settings views with mock events. |
| python tools/preview23.py | Render the browser, comparison, quote and live queue with sample data. |
| python tools/preview24.py | Render pinned stops, dungeon search, ride alerts, a quote and the tracker. |
| python tools/preview25.py | Render ride choices, timing fallback, ratings, recovery and capital postcards. |
| python tools/preview26.py | Render Express search, booking, nearby stops and the alternate drop-off warning. |
| python tools/express_art.py | Generate the compact window and glass textures. |
| python tools/alerts26_preview.py | Render the watch list with multiple offers. |
| python tools/launchers26_preview.py | Render button settings with and without supported UI addons. |
| python tools/trends26_preview.py | Render observed fare history, price hints and driver alerts. |
| python tools/choice_art.py | Generate the ride icons, glass cards and button textures. |
| python tools/demand25_art.py | Generate the regional demand map artwork. |
| python tools/demand25_preview.py | Render Scout and two regional demand views. |
| python tools/suggestions25_preview.py | Render the Ride page and suggested stops. |
| python tools/discovery25_preview.py | Render the network diagnostics panel. |
| python tools/dispatch_preview.py | Render the next rider across queue pages. |
| python tools/helper_preview.py | Render a live helper agreement, earnings and settlement. |
| python tools/clicker_preview.py | Render helper recruitment and the crew ledger. |
| python tools/routes_preview.py | Render a route before and after a completed leg. |
| python tools/guide_preview.py | Render all three guide pages and the replay button in Settings. |
| python tools/map_preview.py | Render the map controls over default and OpenMap schematics. |
| python tools/pass_art.py | Generate the pass and tier artwork. |
| python tools/preview.py | Render a preview of the Lua frames with sample data using Pillow and Lupa. |
| python tools/scout_preview.py | Render the fare guide, Scout board, driver call and ride comparison from offline data. |
| python tools/package.py | Make a ZIP containing only Zuber and verify each file. |
| python tools/compat.py | Test the current ZIP and any supported historical releases available locally. |
| python tests/release_test.py | Verify packaging and simulate an upload without sending anything. |

The original artwork is generated locally. Bitstream Vera fonts are included with their license in **Zuber/Art**. The wire prefix and channel identifiers in **Network.lua** are required for compatibility.
