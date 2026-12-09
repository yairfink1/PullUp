---
description: Fetch Connect IQ device statistics for every published app and compute exact download counts
---

# /garmin-stats

1. Use the Browser Subagent to open `https://apps-developer.garmin.com`.
   - If a Garmin Sign-In page, SSO/2FA prompt, or CAPTCHA appears, **stop immediately** and tell the user the session has expired. Do not attempt to log in, fill credentials, or solve the CAPTCHA. Resume only after the user confirms they are logged in and the dashboard is visible.

2. On the developer dashboard, collect the list of every published app (name + app page URL).

3. For each app:
   1. Open the app page.
   2. Switch to the `Statistics` tab.
   3. Select the `Devices` view.
   4. Click `Show All` (if present) so every watch model is listed.
   5. Extract:
      - the public download count badge (e.g. `10+`, `100+`) as an integer floor (`10`, `100`); use `0` if absent,
      - the full list of `(device_name, percentage)` entries exactly as displayed (keep the original decimal precision, e.g. `12.50` vs `12.5`).
   6. Have the subagent return the data as JSON:
      `{"app": "<name>", "min_downloads": <int>, "devices": [{"device": "<name>", "percentage": "<text>"}]}`

4. For each app, save the JSON to `scratch/garmin_stats_<app>.json` in the artifact directory and run:

   // turbo
   ```
   python scripts/garmin_downloads_calc.py --json-file <path-to-json>
   ```

5. Print a final summary table to the user:

   | App | Badge | Exact downloads | Next valid totals |
   |-----|-------|-----------------|-------------------|

   followed by each app's per-device breakdown (device, reported %, exact installs) from the script output.
