## Zuber 2.6 • Express

**Find a ride in a smaller window.** Try `/zuber express uc`. Choose a stop, compare price, value or queue timing, then review the actual driver and fare. You still choose when to send a request. Back returns to your previous selection.

**Put Zuber where you want it.** Open **Settings → Launchers** or type `/zuber access`. Choose the full window or Express as your default. Shift-click opens the other view. Right-click opens Settings.

- **ZulUI** gets a native bottom-bar block with an optional text label. Move it in **Info bar → Blocks**. Auto uses the minimap when the block is unavailable.
- **EllesmereUI** can display Zuber in **DataBars → Broker Plugin**. Choose Zuber there. Minimap trays retain their own positioning.
- **Minimal** gives you one draggable Z. Try `/zuber minimal`, `/zuber hide` or `/zuber show`. Manually pinned broker entries are controlled by the display that owns them. The `/zub` shortcut always works.

### More ways to find a ride

- **Nearby** shows other advertised drop-offs in the same area when the exact stop is busy. Review the alternate destination before booking. Distances are straight-line estimates between two reported spots when the map can compare them. Check the route yourself.
- Watch up to **five stops** at once with separate fare, queue and helper preferences. **Saved drivers** adds a separate alert for a new opening from a favorite. Open `/zuber alerts` to review offers or clear a watch. Alerts expire in ten minutes. Starting a ride or shift clears them.
- World entry now checks for missing listeners and stale channel memberships. Duplicate announcements from older clients cause fewer redraws. The addon never resends a booking as part of network repair.

### For Warlocks

**Fare trends** show up to 14 days of observed hourly medians. Use `/zuber trends brd` to inspect the entrance market. Each sample needs three drivers. Time-of-day comparisons need five earlier hours across three days. Unusual prices receive context without changing the order of offers.

**Scout spots** can alert you when two or more distinct riders call for a tracked stop with no open driver. This is opt-in and lasts for the current session. Drivers set their own fares, including free rides. Tips remain optional.
