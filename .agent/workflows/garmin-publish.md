---
description: Build a release .iq package and upload a new version to the Connect IQ store (auto-publish for beta, single final gate for production)
---

# /garmin-publish

1. **Identify the target app & release track**
   - Determine the project (`PullUp`, `PushUp`, `Calisthenics`) and whether this is **Beta** (`manifest-beta.xml`, `monkey-beta.jungle`, `build_beta.ps1`) or **Production** (`manifest.xml`, `monkey.jungle`, `build_prod.ps1`).

2. **Locate the toolchain (Windows)**
   - `monkeyc`: check `$env:APPDATA\Garmin\ConnectIQ\Sdks\*\bin\monkeyc.bat` (pick the newest SDK; `build_*.ps1` references `connectiq-sdk-win-9.2.0-...`), or `Get-Command monkeyc`.
   - Developer key: look for `developer_key` / `*.der` in the project root, then `$env:USERPROFILE`. Never print or copy the key contents.
   - If either is missing, stop and ask the user.

3. **Check the store version & bump automatically**
   - Open `https://apps-developer.garmin.com` via the Browser Subagent. If a Sign-In page or CAPTCHA appears, stop and ask the user to log in; never enter credentials or solve CAPTCHAs.
   - Open the target app page (matching the manifest `id` / name) and read the current **Version** and **What's New** text.
   - Determine the next version: use the user's requested version if provided, otherwise auto-increment from the current store version (e.g. `1.4` -> `1.5`, or `1.0.0` -> `1.0.1`).
   - Update `<iq:application version="...">` in `manifest-beta.xml` (Beta) or `manifest.xml` (Production) to match (e.g. `1.5.0` for `1.5`).

4. **Export the `.iq` package**
   - Run `./build_beta.ps1 -Target iq` (Beta) or `./build_prod.ps1 -Target iq` (Production) — equivalent to `monkeyc -e -r -f <jungle> -o bin/<App>.iq -y <key>`.
   - Confirm `bin/<App>.iq` exists with a fresh timestamp.
   - Copy `bin/<App>.iq` to `<Artifact Directory Path>/browser_sandbox/uploads/<App>.iq`.
   - **Important:** `browser_sandbox/uploads/` is wiped when a browser subagent turn exits, so attaching the file and clicking `Upload and publish` on Step 1 must run in the **same** subagent turn.

5. **Upload (Step 1) & fill "What's New" (Step 2)**
   - Prepare the "What's New" entry from the user's prompt or a concise English summary of recent git commits (`git log --oneline -10`), appending `<version>: <summary>` to the existing "What's New" list if present.
   - In one Browser Subagent turn:
     1. Open the app's `Upload New Version` page (`/update`).
     2. Attach `<App>.iq` (bare filename in `browser_sandbox/uploads/`), enter `App Version`, and click **Upload and publish** to verify the `.iq` and advance to `Step 2: Update Details`.
     3. Fill in the **What's New** field on Step 2.

6. **Publish Gate (Beta vs. Production)**
   - **Beta apps:** Click **Submit** immediately without pausing for confirmation. Wait for completion and report the resulting URL, version, and "What's New".
   - **Production apps:** Stop **once** right before clicking the final **Submit** button on Step 2. Report the app, version, `.iq` file, and "What's New" text, and click **Submit** only after the user explicitly confirms.

7. **Sync Git**
   - Commit the bumped manifest (and any changes) with a conventional commit message and push to `origin`.
