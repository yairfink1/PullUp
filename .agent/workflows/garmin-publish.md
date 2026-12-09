---
description: Build a release .iq package and upload a new version to the Connect IQ store (with a safety gate before submit)
---

# /garmin-publish

1. **Verify the version bump**
   - Read the `version` attribute of `<iq:application>` in `manifest.xml`.
   - Compare with the last committed/published version (`git log -p -- manifest.xml`, git tags, or the version shown in the store).
   - If it was not incremented, stop and ask the user which version to use.

2. **Locate the toolchain (Windows)**
   - `monkeyc`: check `$env:APPDATA\Garmin\ConnectIQ\Sdks\*\bin\monkeyc.bat` (pick the newest SDK; `build_prod.ps1` references `connectiq-sdk-win-9.2.0-...`), or `Get-Command monkeyc`.
   - Developer key: look for `developer_key` / `*.der` in the project root, then `$env:USERPROFILE` (e.g. `Get-ChildItem -Recurse -Filter *.der`). Never print or copy the key contents.
   - If either is missing, stop and ask the user.

3. **Export the release package**

   ```powershell
   New-Item -ItemType Directory -Force -Path bin | Out-Null
   & $MONKEYC -e -r -f monkey.jungle -o bin/PullUp.iq -y $KEY
   ```
   (Equivalent: `./build_prod.ps1 -Target iq`.) Confirm `bin/PullUp.iq` exists and has a fresh timestamp.

4. **Prepare the "What's New" text**
   - Use the user's prompt if provided; otherwise summarize commits since the previous version: `git log --oneline <last-version-tag>..HEAD`.
   - Keep it short, user-facing, in English. Show it to the user.

5. **Upload via the Browser Subagent**
   - Open `https://apps-developer.garmin.com`. If a Sign-In page or CAPTCHA appears, stop and ask the user to log in; never enter credentials or solve CAPTCHAs.
   - Open the app matching the manifest `id` / name, go to the upload-new-version form.
   - Attach `bin/PullUp.iq` (stage it into the browser upload sandbox first) and fill in the "What's New" field.

6. **SAFETY GATE**
   - Stop **before** clicking the final Submit/Publish button. Report the form state (app, version, file, changelog) and wait for the user's explicit confirmation.
   - Only click Submit after the user explicitly says to proceed, then report the result.
