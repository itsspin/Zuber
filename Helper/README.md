# Zuber Helper for Windows

Zuber Helper 1.0.1 is an optional discovery companion for Zuber 3.2 or later on WoW Forever. The addon works without the desktop app. Windows needs .NET Framework 4.8. No other summoning addon, account or companion is required.

## First run

1. Install the Zuber addon. Extract the Windows helper ZIP outside the game folder and run **ZuberHelper.exe**.
2. Select the **_forever_** folder that contains **Interface** and **WTF**. Check the realm and faction. The initial selection is **US-PvE / Horde**.
3. Choose **Install helper**. This creates **Interface/AddOns/ZuberHelper** with a manifest and a local data file. Leave both **Zuber** and **Zuber Helper** enabled. Restart WoW completely after first installation.
4. Type `/zub helper` for local status. Open Ride or use `/zub scan uc` to look for Undercity. Only a driver's own current advertisement can appear as a ride.

## Updates and controls

The top row counts registrations in the selected directory. **Shared drivers** includes drivers with older or unknown opening times. **Riders** and **Clickers** are totals only. The line below counts driver hints after merging local observations and excluding known withdrawals. **Seen in 48h** shows recent contacts. Ride shows only confirmed in-game offers. A directory with no suggested channel can still contain many drivers.

- **Sync now** refreshes hints. **Keep updated while open** refreshes every ten minutes after a sync. Close the window to stop. In an existing game session use `/reload` after an update. WoW reads addon files at load time.
- Turn **Use shared directory** off and sync for local-only discovery. Syncing another realm or side replaces the selected public list. Recent local observations stay separate by faction and realm.
- `/zub helper off` pauses helper checks and local learning. `/zub helper on` resumes them. Ordinary Zuber discovery continues. Disable the Zuber Helper data addon and restart to run without it.
- For removal, close the app and WoW. Remove the ZuberHelper addon folder and executable. Optional local files include **WTF/Account/<account>/SavedVariables/ZuberHelper.lua** and its backup, and **%LOCALAPPDATA%/ZuberHelper/preferences.txt**. Your Zuber settings and trips are separate.

## Data and privacy

With shared discovery enabled, a sync requests the selected public driver directory and server map from **https://helper.wuber.io**. The service sees the requested realm and faction and normal HTTPS connection information. The app sends no local driver data, account names, install identifiers, settings, or ride history. It does not publish your character to any external directory. The service is operated independently and may become unavailable.

A valid public list replaces previous imported hints. When unavailable, the app can reuse a recent snapshot or read an existing WuberHelper/Data.lua as data only. That file is optional. The app never runs the other helper or modifies its files. It saves no rider or clicker names and ignores unrecognized channels. It discards public lists and channel hints older than a day, independent local observations older than two days and server maps older than seven days. Public driver membership expires with the directory. Checks favor more recent sightings and keep the original timestamps, including unknown times.

While enabled, Zuber saves up to 256 recent observations per account on logout or reload. These contain the driver name, network, recognized destination, time, realm and faction, or a numbered channel hint. The helper merges those specific ZuberHelper saved files across accounts in this WoW installation. All characters on the installation can access the generated directory. No price, rating or queue is taken from a hint. In-game checks are limited to active searches and use ordinary addon messages.

## Building from source

From the repository root on Windows, run `./Helper/build.ps1` and `python -B tests/helper32.py`. The Windows package contains the program and this guide. No executable or private directory is included in the CurseForge addon.

For a one-time command-line sync, run `ZuberHelper.exe --sync "C:\Program Files (x86)\World of Warcraft\_forever_" US-PvE H`. Use `--local` for offline mode or `--preview` for a read-only preview.

[Public directory format](https://github.com/WuberAddon/wuber-helper/blob/main/service/README.md)
