# SURE Walk Texts

The texting / calling side of SURE Walk, for the rides workbook in **Excel on the web**. No Google services.

> **Windows is the main program.** The texting computer is the Windows laptop: [`windows/`](windows/README.txt)
> (`START-TEXTING.cmd`, the PowerShell iPhone bridge). New work is built and tested for Windows first.
>
> **Linux is deprecated.** The old Linux setup (BlueFerry bridge, systemd service) still runs, as a backup only — its
> dashboard shows a grey "LINUX · DEPRECATED" strip. Its instructions are at the bottom, under
> [Deprecated: Linux](#deprecated-the-linux-texting-computer).

```
Excel rides sheet ── Excel panel (add-in / Script Lab) ──▶ texting server (same Windows laptop) ──▶ PowerShell bridge ──▶ UT iPhone
                  ◀── writes Call Time, cancels… ◀───────── posts its sheet edits back
```

| Part | Folder | What it does |
|---|---|---|
| **Excel panel** | `excel/` | Script Lab snippet. Click a ride's row: **📞 Mark called** (Call Time = now, your name in Dispatcher if blank), **✖ Cancel** with a reason (black row, like dispatch), **⧉ Duplicate** (red row), **✎ Pick-up / drop-off**, **↶ Undo**. **Auto-text** sync with the texting server on this laptop (Connect with the laptop key). |
| **Texting server** | `server/` | Runs on the texting laptop. Takes the Excel panel's ride lines (`/v3`, laptop key), runs the SURE Walk Texts texting code, serves the texting dashboard at **http://127.0.0.1:8787**, and is the phone bridge's endpoint. |
| Sync protocol | `protocol.js` | One line per ride event between the panel and the server (shared by both sides). |

**Snippet (public gist):** https://gist.github.com/leeisaac991/a38e032d2f024ab5d517cb409ba06414 (Script Lab ▸ Import ▸ paste the link)

## Privacy
- Sync stays on this laptop (no GroupMe) and only carries what the sheet holds (time, name, phone, pick-up, drop-off, ADA, dispatcher, call /
  arrival time, crew, cancel reason, row color). **Texts with riders never go into the sync.**
- Every text in and out is logged on the texting computer only (`%LOCALAPPDATA%\surewalk-texts\messages.jsonl`; old Linux: `~/.local/state/surewalk-texts/`,
  readable only by you; the dashboard's Settings ▸ Log downloads it as CSV).
- No keys in this repo. The Excel panel keeps the laptop key in that browser; the server keeps it in
  `%LOCALAPPDATA%\surewalk-texts\config.json` (old Linux: `~/.config/surewalk-texts/config.json`, mode 600).
- The server only listens on 127.0.0.1 and refuses requests from other sites or host names.

## Set up
### 1. The texting computer (Windows laptop)
Follow [`windows/README.txt`](windows/README.txt): pair the UT iPhone with the laptop, then double-click
**START-TEXTING.cmd** — the dashboard opens at http://127.0.0.1:8787. Its **Sync** pill shows the laptop key. Only
**one** computer may text at a time: stop the Linux backup first.

### 2. The Excel panel (one dispatcher's browser)

#### Option A: Real Add-in (Home ▸ Texts button — no Script Lab needed)
1. In Excel on the web, open the rides workbook.
2. **Home ▸ Add-ins ▸ More Add-ins ▸ My Add-ins ▸ Upload My Add-in** ▸ select `manifest.xml`.
3. A **SURE Walk ▸ Texts** button appears on the **Home** tab ribbon. Click it to open the panel.
4. **Auto-text ▸ Connect** ▸ paste the laptop key (dashboard ▸ **Sync** pill). **⚙ Settings**: the rides tab if it isn't the first tab.
   Turn sync on in **one** panel at a time (others can still use the buttons with sync off).

The add-in loads the newest panel from the site (`docs/`) each time it opens or restarts (**↻ Restart**).

#### Option B: Script Lab snippet
1. Excel on the web ▸ open the rides workbook ▸ **Home ▸ Add-ins** ▸ add **Script Lab**.
2. **Script Lab ▸ Code ▸ ☰ ▸ Import** ▸ paste the gist link ▸ **Import** ▸ **Run**.
3. **Auto-text ▸ Connect** ▸ paste the laptop key (dashboard ▸ **Sync** pill).

## How the sync works
- The panel reads the sheet every 4 s. A ride the server doesn't know yet is posted as `ride` (every ride tonight, however old); a changed cell as `upd`.
- The server folds those lines into its ride list (that's "the sheet" for the texting code). Its own sheet edits —
  Call Time when a confirmation goes out, cancels, duplicates, place fixes, ADA → No — go back as `upd` with `was`
  (the value it saw).
- The panel writes a server edit only if the cell still holds `was`. If a dispatcher changed it first, the sheet
  wins and the panel posts the sheet's value back, so both sides agree.
- New form responses that arrive with the row above's highlight (Excel copies it) have it cleared, like the dispatch
  panel does, so they aren't mistaken for cancelled rides.

## Update the snippet
`excel/build.sh` ▸ commit and push ▸ `excel/snippet.sh <that commit>` ▸ update the gist with
`excel/scriptlab/SURE-Walk-Texts.yaml`. The snippet loads `excel/dist` at that exact commit (through jsDelivr).

## Test
`test/run.sh` — fake Excel in headless Chromium + the real panel, server and texting code + a pretend
phone: auto-text → Call Time in the sheet, rider CANCEL → cancelled row, panel actions → server, undo, copied
highlights, a dispatcher edit beating a stale server edit, and no message content in the sync lines.

## Deprecated: the Linux texting computer
Kept only as a backup until the Windows laptop has run real shifts. No new features are built for it; the server
logs a warning at start and its dashboard shows a "LINUX · DEPRECATED" strip.

<details><summary>Old Linux setup</summary>

### The texting computer (Linux)
```
node server/server.mjs --open        # or: server/start.sh
```
- In the dashboard, the **Sync** pill shows the laptop key to paste into the Excel panel (Auto-text ▸ Connect).
- Point the phone bridge here (keeps its old config as `config.google.json`), then restart it:
  ```
  node server/server.mjs link-bridge
  systemctl --user restart surewalk-bridge
  ```
- As a service: `cp server/surewalk-texts.service ~/.config/systemd/user/ && systemctl --user daemon-reload`, then
  `systemctl --user start surewalk-texts` each shift (`server/start.sh` starts it and opens the dashboard).
- The texting code is read from `~/Documents/surewalk/texting/apps-script` (set `SUREWALK_GS` to change it).

</details>
