# Zuber 3.3.1

- Fixed focused searches that missed known drivers and reported zero checks. Destination scans can now check up to five drivers previously seen at that spot, including sightings from the current session. Offline checks count against the search limit.
- Try `/zub helper lhc` for Light's Hope Chapel history and `/zub scan lhc` to check for live drivers. Only confirmed live offers appear on Ride.
- **Manual** replaces the old **On** setting. Click **Say nearby** on a matching summon to open a `/say` draft, then press **Enter** to send it or **Esc** to cancel. Fixed an outdoor location check that could hide the button.
- Choose **On request** in `/zub shoutouts` to preview the exact line and try posting it when your booking goes out. **Skip** leaves it out of this ride and keeps your driver whisper.
- A blocked attempt no longer starts the 15-minute cooldown. If WoW doesn't confirm your line, check chat before using `/zub say` within one minute to copy it. Combat, instances and chat restrictions can pause shoutouts.
- Duplicate clicks, automatic retries and failed requests never trigger extra shoutouts.
