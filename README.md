<img src="Defender%20Uninstall%20Icon.png" alt="Defender Uninstall" width="128">

# Microsoft Defender Uninstall
![platform][platform-Jamf-shield] ![language][language-zshell-shield] ![ui][ui-AppleScript-shield]

**macOS** script for use in **Jamf** that silently removes Microsoft Defender, reports what's left behind, and prompts for a restart if the uninstaller fails.

---

## Overview

| Script | Runs Uninstaller | Checks Tamper Protection | Checks Daemon & Extension | Prompts Restart on Failure | Removes Leftovers Manually |
|--------|------------------|--------------------------|---------------------------|----------------------------|----------------------------|
| [Microsoft Defender Uninstall.zsh](Microsoft%20Defender%20Uninstall.zsh) | ✅ | ✅ | ✅ | ✅ | ❌ |

---

## Table of Contents

- [What It Does](#what-it-does)
- [Where It Looks](#where-it-looks)
- [How It Works](#how-it-works)
- [Usage](#usage)
- [Notes for Developers](#notes-for-developers)

---

## What It Does

- Runs Microsoft Defender's built-in uninstaller silently
- Captures tamper protection state before and after the uninstall
- Checks for a running `wdavdaemon` and a leftover Defender system extension
- Reports a summary classification to Jamf Pro
- Prompts the logged-in user to restart if the uninstaller fails (restarts automatically if no one is logged in)

---

## Where It Looks

**Uninstaller:**
```
/Library/Application Support/Microsoft/Defender/uninstall/uninstall
```

**System-level paths:**
- `/usr/local/bin/mdatp` (tamper protection status)
- `wdavdaemon` process
- `com.microsoft.wdav` system extension (via `systemextensionsctl list`)

**Log file:**
```
~/Library/Logs/ORG/Microsoft Defender Uninstall <date>.log
```
Falls back to `/Library/Logs/ORG/` when no user is logged in. The raw uninstaller output is written only to this log, not to Jamf Pro.

---

## How It Works

1. **Pre-Check**
   - Logs the logged-in user, macOS version, build, and architecture
   - Reads tamper protection mode from `mdatp` (`block`, `audit`, `disabled`, or `enabled`)

2. **Uninstall**
   - Runs the Defender uninstaller if it exists, sending its full output to the log file
   - Exit code `0` = **Success**, anything else = **Fail**, missing uninstaller = **Not Applicable**
   - Reads tamper protection mode again after the uninstall

3. **Leftover Check**
   - Looks for a running `wdavdaemon` and a Defender system extension
   - Classifies the result:
     - **Likely Fully Removed**: no daemon, no extension
     - **Tamper Protection Blocking Removal**: tamper protection still in `block` mode
     - **Partial Removal or Residual Components Present**: anything else

4. **Restart (on failure only)**
   - If someone is logged in, shows a **Later** / **Restart Now** dialog
   - If no one is logged in, restarts automatically
   - Restarts are scheduled 1 minute out so the script can finish and Jamf Pro can submit the policy log

---

## Usage

Intended to be deployed as a Jamf policy:

- Runs as root (Jamf)
- Scope to Mac computers that need Microsoft Defender removed
- Tamper protection should be turned off before running, or removal will likely be blocked

---

## Notes for Developers

- The script always exits `0`. Use the Summary line in the Jamf Pro policy log to find failures.
- `checkTamper` uses `tail -n 1` to skip the "outdated" message `mdatp` sometimes prints before the actual value.
- The restart dialog runs as the logged-in user through `su` and `osascript`. If the dialog times out or errors, it's treated as **Later**.
- A restart is only offered when the uninstaller itself fails, not when leftovers are found after a successful run.

[platform-Jamf-shield]: https://img.shields.io/badge/platform-Jamf-blue
[language-zshell-shield]: https://img.shields.io/badge/language-zshell-green
[ui-AppleScript-shield]: https://img.shields.io/badge/ui-AppleScript-yellow
