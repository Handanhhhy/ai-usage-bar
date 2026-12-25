# AI Usage Bar

Remaining Claude and Codex subscription usage in the macOS menu bar, plus a small CLI.
No third-party dependencies.

## Install

Needs macOS 13+, the Xcode Command Line Tools, and Claude Code and Codex already logged in
(Codex with a ChatGPT account).

```sh
./install.sh      # build, install, start now and at login; run again to update
./uninstall.sh
```

This installs `~/Applications/AIUsageBar.app`, `~/.local/bin/aiusage` and a LaunchAgent.

## Use

The menu bar shows the tightest account-wide limit for each provider. Click it for every
limit and its reset time, and click **Used** / **Remaining** to switch what the numbers
mean (used by default). It updates every 5 minutes and on wake; a `!` means the last
update failed and the number is the previous one.

```sh
aiusage             # text
aiusage --summary   # normalized JSON, read by the app
aiusage --json      # raw responses
```

## How it works

`aiusage` reads the logins Claude Code (Keychain) and Codex (`~/.codex/auth.json`) already
saved, and sends each one only to its own provider. It never refreshes or stores tokens. If a
login has expired, open that CLI once.

Both usage endpoints are undocumented and may change. Claude's returns HTTP 429 when polled
too often, for example after repeated restarts; it clears within minutes.
