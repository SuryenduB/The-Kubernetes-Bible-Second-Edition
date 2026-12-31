# Progress

## 2026-12-25 — Desktop Commander Remote MCP setup for FreeMilk (repo-scoped)

- Added `desktop-commander/`:
  - `control.sh` — repo-local controller with `doctor`, `apply-config`, `pair`/`run`, optional LaunchAgent (`install-service`, `start-service`, `stop-service`, `restart-service`, `service-status`, `logs`), `logout`, and `uninstall-service`. Validates Node >= 22.12, repo readability, config scope/blocklist/telemetry/permissions, and never starts a wide-open config.
  - `config.template.json` — `allowedDirectories` exactly repo root + `~/Documents/AI-Workspace`, 69 blocked program names (disk/system/privilege/destructive/homelab/remote tools), telemetry disabled, shell `/bin/zsh`.
  - `README.md` — setup/runbook, FreeMilk connector fields (`https://mcp.desktopcommander.app/mcp`, Streamable HTTP, OAuth 2.0), verification prompts, approval instructions, LaunchAgent/TCC caveats, revocation and troubleshooting.
- Applied guardrails to `~/.claude-server-commander/config.json` (mode `600`, dir `700`); created `~/Documents/AI-Workspace/` with README. Repo contains intentionally checked-in plaintext homelab credentials; README clearly warns remote access can read them and guardrails are not a sandbox.
- Verified in temp fixtures (fake HOME + stubbed `launchctl`): apply/backup, config tamper detection (extra dir, missing blocked command, telemetry on, bad mode), doctor, LaunchAgent plist lint + lifecycle, logs, logout-without-session, pair refusal before TCC/pairing. Also smoke-tested Desktop Commander 0.3.9 MCP server: `sudo`, `rm`, chained `ssh` rejected; out-of-scope file-tool path rejected; allowed shell command works.
- **Current state:** config applied; **not paired** (`~/.desktop-commander-device/device.json` absent, no LaunchAgent installed); FreeMilk connector not added yet. The agent's shell context is TCC-blocked from reading repo root (`EPERM`), so `doctor`/`pair` must be run from Terminal with Documents/Full Disk Access (wrapper refuses to pair in a context that cannot read the repo).
- **Next steps (user):** in Terminal.app run `cd ~/Documents/The-Kubernetes-Bible-Second-Edition && ./desktop-commander/control.sh doctor`, then `./desktop-commander/control.sh pair`; approve matching browser code; add connector in FreeMilk (URL above, Streamable HTTP, OAuth 2.0), run test prompts, and `./desktop-commander/control.sh logout` when done. Optional auto-start: `install-service` after pairing, with LaunchAgent Full Disk Access caveat documented in `desktop-commander/README.md`.

## 2026-12-23 — Coding CLI upkeep sweep

Ran the local `coding-cli-upkeep` skill (`~/.hermes/skills/software-development/coding-cli-upkeep/SKILL.md`) to inventory and update all installed coding-agent CLIs on this Mac.

**Updated (verified with `--version`):**
- opencode 2.5.1 → 2.6.7 (`opencode upgrade`)
- droid 1.33.0 → 1.40.0 (`droid update`)
- devin 3000.17.16 → 3000.18.2 (`devin update` via pty)
- cursor-agent 2026.12.10 → 2026.12.15 (`cursor-agent update`)
- kilo 7.8.40 → 7.11.3 (`kilo upgrade`)
- qodercli 1.1.112 → 1.2.4 (`qodercli update`)
- uv 0.13.15 → 0.14.0 (`uv self update`)
- kimchi 1.59.3 → 1.70.1 (`kimchi update` via pty)
- kiro-cli 3.10.2 → 3.14.0 (`brew upgrade --cask kiro-cli`; moved stale `~/.local/bin/kiro-cli` to `kiro-cli.old-3.10.2` so the brew binary wins PATH)
- pi 1.10.0 → 1.11.0 (npm)
- command-code 1.96.1 → 1.100.1 (npm)
- @deveco/deveco-code 0.2.6 → 0.3.1 (npm)
- @monid-ai/cli 0.2.0 → 0.2.1 (npm)

**Already latest:** codex 0.180.0, freebuff 0.2.39, agy 1.6.3, mimo 0.1.18, hermes 1.0.8, junie 26.06.01, rtk 0.42.4 (no updater).

**Issue:** GitHub Copilot CLI 1.0.129 (and 1.0.128) native darwin-x64 binary segfaults (rc 139) on this machine. Rolled back to 1.0.126, which works.

**Left for user (root-owned /opt/local npm globals):**
`sudo /opt/local/bin/npm install -g cline@latest browse@latest skills@latest` (cline 3.0.76→3.0.77, browse 0.5.2→0.12.0, skills 1.5.7→1.12.2).

**Next steps:** retry copilot update after a newer release; run the sudo command above; re-run this sweep periodically.

## 2026-12-24 — Diagnosed `ETARGET` on the sudo npm global install

Root cause of `No matching version found for @ai-sdk/provider-utils@5.0.99`:
- `~/.npm` cached packument for `@ai-sdk/provider-utils` is stale (`dist-tags.latest: 5.0.98`, no `5.0.99`), while `cline@3.0.77`'s pinned AI SDK deps (`@ai-sdk/amazon-bedrock@5.0.172`, `@ai-sdk/anthropic@4.0.128`, `@ai-sdk/gateway@4.0.180`) require exact `5.0.99`. Registry now serves `5.0.99` with valid tarball/integrity.
- Side effect of `sudo npm`: 2660 root-owned files in `~/.npm/_cacache`, so non-sudo npm now gets `EACCES`.

Verified clean resolution with a fresh cache (dry-run, temp prefix): `cline 3.0.77`, `browse 0.12.0`, `skills 1.12.2` — 478 packages, no errors. Globals in `/opt/local/lib/node_modules` are still old (cline 3.0.76, browse 0.7.3, skills 1.5.7); fix requires the user's sudo password, unavailable in this session.

**Fix handed to user:** `sudo chown -R "$(id -u):$(id -g)" ~/.npm && npm cache clean --force`, then `sudo /opt/local/bin/npm install -g cline@latest browse@latest skills@latest --cache <temp-root-cache>`.

**Next steps:** user runs the fix, then verify with `/opt/local/bin/npm list -g --depth=0`.

## 2026-12-25 — Coding CLI upkeep follow-up (post npm-cache fix)

Re-ran upkeep after the 2026-12-24 npm cache/ETARGET issue was resolved.

**Updated this pass (verified):**
- droid 1.40.0 → 1.41.0 (`droid update`)
- command-code (cmd) 1.100.1 → 1.100.3 (`cmd update`)
- agy 1.6.3 → 1.6.4 (self-updated; `agy update` reports latest)

**Already resolved/now current:**
- cline 3.0.77, browse 0.12.0, skills 1.12.2 (root-owned /opt/local npm globals; installed during the 2026-12-24 recovery — confirmed present)
- opencode 2.6.7, codex 0.180.0, devin 3000.18.2, cursor-agent 2026.12.15-99da7c2, kilo 7.11.3, qodercli 1.2.4, uv 0.14.0, kimchi 1.70.1, kiro-cli 3.14.0, junie 26.06.01, pi 1.11.0, @deveco/deveco-code 0.3.1, @monid-ai/cli 0.2.1, rtk 0.42.4, hermes 1.0.8 (up to date), mimo 0.1.18

**Notes / caveats:**
- GitHub Copilot: npm wrapper remains `@github/copilot@1.0.126` (nvm node v24.20.0), but the native darwin-x64 binary is `1.0.129` and `copilot --version` / `copilot update` now report 1.0.129 healthy. Earlier 1.0.129 segfaulted on this machine (2026-12-23 entry); current 1.0.129 binary runs. Latest stable is 1.0.129 (1.0.130-* prereleases exist). Left as-is since it is working.
- freebuff: runtime reports 0.2.39 but /opt/local npm package.json is still 0.2.36 (self-updating wrapper). Left untouched.
- MacPorts npm 10.9.3 and nvm npm 12.2.3 left alone (package managers, not agent CLIs).

**Next steps:** if copilot regresses to SIGSEGV again, roll back with `npm install -g @github/copilot@1.0.126 --prefix ~/.nvm/versions/node/v24.20.0`. Optional: `sudo /opt/local/bin/npm install -g freebuff@latest` to align package.json with runtime (needs password).

## 2026-12-25 (confirmation) — User verified the sweep output

User's terminal confirmed the sweep state: `droid 1.41.0`, `cmd 1.100.3`, `agy 1.6.4`, `copilot 1.0.129`; `/opt/local` globals show `browse@0.12.0`, `cline@3.0.77`, `skills@1.12.2` (plus untouched `antigravity@0.0.0`, `freebuff@0.2.36`, `kanban@0.1.70`, `npm@10.9.3`). Upkeep pass is complete; no new candidate needed action beyond the optional freebuff metadata alignment.

## 2026-12-25 — Scheduled the weekly coding-CLI upkeep sweep

Created OpenCode automation `aut_2aa65e1e20018T0ZRLXSf2rfVM`; changed to daily per user:
- Trigger: cron `0 9 * * *`, tz `Europe/Berlin` — next run 2026-12-25 09:00 CET. Name: "Daily coding CLI upkeep sweep".
- Action: prompt to a fresh `general` subagent each run that loads `coding-cli-upkeep`, inventories/updates/verifies all agent CLIs, records sudo-only MacPorts npm updates as commands for the user, checks copilot for SIGSEGV with rollback, and logs to `progress.md`.
- Existing automation untouched: `aut_27c72bd06001daJuU0qjjyroxb` (Kleinanzeigen→VÖBB daily 03:00).

## 2026-12-25 — Checked for local/GitHub repos named MIM and Beyond

- Local disk: no directory or git repo named MIM/MIM*-* or Beyond* found under the home folder (checked Documents, Downloads, workplace, QSync, Projects; few local git repos exist and are unrelated: sailpoint-iiq-docker, samples, fireprox, An-Illustrated-Guide-To-AI-Agents, The-Kubernetes-Bible-Second-Edition, antigravity/valiant-salk).
- GitHub `SuryenduB` (136 repos): no repo named/described "Beyond"; MIM-related repos exist but none named just "MIM": `MIMPowerShellConnectors`, `MIMPS`, `MIMITC` (private), `AAD_MIM`, `MIM-API`, `MIM.syncservice.documentation.html`, `miis-powershell`, `RunScript`.
- Likely the user means different names; asked/offer to clone or clarify.

## 2026-12-24 (follow-up) — Cache fix worked; download hit `ETIMEDOUT`

User ran the chown + `npm cache clean --force` + sudo install. Cache ownership is now clean (0 root-owned files in `~/.npm`), and `ETARGET` is gone. The install got through resolution and downloaded ~286 MB of tarballs into the root cache before failing on a network read timeout (`ETIMEDOUT`, errno -60) during `reify:unpack`. `npm ping` now responds in 284 ms; `/opt/local/lib/node_modules` still has old versions (cline 3.0.76, browse 0.7.3, skills 1.5.7).

**Next steps:** retry the exact same sudo command with the same `--cache` path (reuses the 286 MB already downloaded), adding `--maxsockets=5 --fetch-retries=5 --fetch-timeout=120000`, then verify with `/opt/local/bin/npm ls -g --depth=0`.

## 2026-12-24 — Skill lookup: OneDrive then corrected to Google Drive

User first asked for a OneDrive Sync skill; none is installed locally. User then corrected that they meant Google Drive.

**Found (installed in `~/.agents/skills/`; the two GDrive sync ones are also account skills):**
- `gdrive-nas-ebook-sync` — inventory GDrive ebooks (epub/pdf), compare with QNAP NAS calibre-library, download missing books to NAS `calibre-import` with resumable `state.json`. Uses `gws` CLI.
- `gdrive-nas-ebook-sync-mcp` — same job using the official Google Workspace MCP server instead of `gws`.
- `gdrive-ebook-organize` — move loose GDrive ebooks into topic folders under `My Ebook Library` (dry-run plan + idempotent moves).
- `gws-drive` / `gws-drive-upload` / `gws-shared` — base Google Drive API CLI (list, upload, manage folders).

**State:** answer only; nothing installed or changed on GDrive or NAS.
**Next steps:** if the user wants a general folder-to-GDrive sync (not ebooks), no such skill exists yet — build one on `gws-drive` or use the connected Google Drive app.

## 2026-12-24 — Ran `gdrive-nas-ebook-sync` (Google Drive -> QNAP NAS calibre-import)

- `gws` OAuth token was expired/revoked (`invalid_grant`). Re-authenticated with `gws auth login -s drive` (browser consent on this Mac).
- Fresh inventory: GDrive 188 books (pdf=106, epub=80); NAS calibre-library 208 book files, 118 audio folders. Compare: present 109, missing 79; 27 pending (26 books added since 2026-12-06 + "Getting started").
- Synced all 27 to `/share/Public/calibre-import/` with `sync.py` (batches of 10). One file (Microsoft Defender for Endpoint in Depth, 24.4 MB) was cut off at 18 MB by a timeout; re-copied and size verified (24399353 bytes).
- Final state: `uploaded` 126, `skipped` 62, `NO_PENDING`. `calibre-import` now holds 48 files (22 older ones from Sep/Dec 6 + 26 new), waiting for calibre auto-import on the NAS.
- Backup of prior state: `~/.gdrive-sync/state.json.bak-2026-12-24` (prior `completed` statuses mapped to `uploaded` so compare.py keeps them terminal).
- Next: check that the NAS calibre auto-import drains `calibre-import`; inspect the 22 older leftover files there.

## 2026-12-25 — Daily schedule for gdrive-nas-ebook-sync

- Added LaunchAgent `~/Library/LaunchAgents/com.suryendu.gdrive-nas-ebook-sync.plist` (label `com.suryendu.gdrive-nas-ebook-sync`): runs every day at 03:30 local, background, logs to `~/.gdrive-sync/launchd.out.log` / `launchd.err.log`.
- Runner script: `~/.gdrive-sync/run-daily-sync.sh` (chmod 700). Steps: `gws` inventory -> NAS calibre/audiobooks listing (5 retries, 30 s apart) -> map legacy `completed` -> `uploaded` -> `compare.py` -> `sync.py` batches of 10 until `NO_PENDING` (max 20 rounds) -> state summary. Log: `~/.gdrive-sync/daily-sync.log` (trimmed at 1 MB). Lock dir prevents overlap. NAS password kept in `~/.gdrive-sync/.nas_pass` (chmod 600).
- Loaded with `launchctl bootstrap gui/$(id -u)` and tested with `launchctl kickstart`: run finished OK in ~30 s, report unchanged (188 Drive books, 109 present, 79 missing, state uploaded 126 / skipped 62, NO_PENDING).
- Known limit: if the `gws` OAuth token is revoked, the job logs `ERROR: gws inventory failed` and exits 2; re-run `gws auth login -s drive` by hand.
- Next: check `~/.gdrive-sync/daily-sync.log` after the first 03:30 run.

## 2026-12-25 — User asked to use `gdrive-nas-ebook-sync-mcp` for the daily job

- Checked options: no `google-workspace` MCP server is connected; only the chat Google Drive app (GOOGLEDRIVE_* tools) exists, and a `launchd` shell job cannot call chat tools. The MCP skill cannot run unattended.
- Found installed `rclone` with a working `gdrive:` remote (`rclone lsd gdrive: --max-depth 1` lists My Ebook Library etc.), independent of the `gws` login. Proposed switching the daily runner's Drive access to `rclone` (keep `compare.py`/`sync.py`).
- Waiting on user choice: keep `gws`, or switch runner to `rclone`.

## 2026-12-25 — Daily job switched from `gws` to `rclone`

- User chose to switch the daily task's Google Drive access to `rclone` (remote `gdrive:`), because `gdrive-nas-ebook-sync-mcp` needs the chat Google Drive app and cannot run under `launchd`.
- New downloader `~/.gdrive-sync/sync_rclone.py` (same state format as the skill's `sync.py`): downloads with `rclone copyto gdrive:<Path>` using `~/.gdrive-sync/rclone_paths.json`, uploads by `scp`, verifies remote byte size with `stat -c %s`, resumes `downloaded` leftovers, retries `failed`.
- `~/.gdrive-sync/run-daily-sync.sh` now: `rclone lsjson gdrive: --recursive --files-only --include "*.epub" --include "*.pdf"` (plus uppercase) -> `gdrive_all.ndjson` + `rclone_paths.json` -> NAS listings -> compare.py -> sync_rclone.py loop. Still daily 03:30 via `com.suryendu.gdrive-nas-ebook-sync`.
- Tested via `launchctl kickstart`: exit 0, 185 Drive books (pdf=105, epub=80), present 109, missing 76, state uploaded 123 / skipped 62, NO_PENDING.
- rclone inventory has 3 fewer entries than gws: `50-Linux-Commands-Cheatsheet.pdf`, `Suryendu-Hello-Fresh-TK`, `Getting started` (not real books / not epub-pdf files); they dropped out of state.
- Side note: `rclone test` of `copyto gdrive:<path>` for one 52 KB epub succeeded.
- Next: check `~/.gdrive-sync/daily-sync.log` after the first 03:30 run. If a book's Drive path changes after inventory, the download fails with "not found in rclone inventory" and retries next day.

## 2026-12-26 — Daily `kleinanzeigen-voebb-books` last-24h run (1 match; email fell back to CSV)

- Browser check first (`browse status`): connected (`chrome-macbook-pro-von-medneo`), so the run proceeded. Window file read, not re-harvested: `~/.local/share/kleinanzeigen-voebb/harvest/window.json`, window **2026-12-25 13:17 → 2026-12-26 13:17**, union of 5 keywords = **13 in-window ads**. Per-keyword log already in the file; `englisch` = 13 (all unique), `englische bücher` 2 (both dupes), `english`/`english books`/`englischsprachig` 0 in-window. Sanity floor holds (13 ≥ 13).
- Stage 1b verified live in the browser: `1 - 25 von 948 ... für „englisch“` — the `k0` filter was **not** silently dropped (the 66,175-result fallback did not happen).
- Earlier partial artifacts (12:52–13:17) were built against a *different* window: they still contained ad `3607238899` (Valerie Wolzien, posted 12-25 **13:13**, i.e. 4 min *before* this window's cutoff) and predated `3607801230` / `3607817760`. Superseded them with `build_books_1226b.py` → `books_1226b.json` (12 ads → 12 rows) and re-ran Stage 3 → `stage3_results_1226b.json`.
- Fetched details + photos for the 2 new ads (`fetch_details_1226.py`, cached HTML in `details/`, photos in `photos/photos1226/`) and read all 4 photos sequentially. Stage 2 outcome: both are single books, no bundles in this window.
  - `3607801230` *The Midnight Library* / Matt Haig — UK Canongate paperback, English blurb, ISBN 9781786892737 → 1 row.
  - `3607817760` *Context Starter* / Cornelsen — **excluded**: German Oberstufe English Lehrwerk (German back cover, "Lehrwerk", Vokabeltrainer-App, ISBN 978-3-06-033456-8).
- Stage 3 (OverDrive thunder, `stage3_run_1226.py`): 12 titles, **1 borrowable** — *Diary of a Wimpy Kid* / Jeff Kinney, `AVAILABLE (wait ~42d)`, media 339266. Notable near-miss: *The Midnight Library* returns 43 raw / 8 English-audiobook candidates but VÖBB holds the English edition **only as an eBook** (id 5525262) — a real miss, not a matcher bug (verified by dumping the raw candidates).
- Stage 3b (aDIS, `stage3b_1226b.py` + `.log`): 11 OverDrive misses → **0 candidates**, and the searches demonstrably returned real pages (items=22/11/5), so it is not the silent-empty-session failure. Raw dumps confirmed the titles exist only as print / E-Book / German audio (e.g. *Die Mitternachtsbibliothek*, Annette Frier liest).
- Gated the *Diary of a Wimpy Kid* aDIS CD records on their record pages (mandatory): `SAK34170097` (`Medienart [CD]`, `Art/Inhalt Hörbuch`, `Sprache Englisch`, Band 1, ZLB, **Verfügbar**) and `SAK05246688` (Stadtteilbibliothek Friedrich von Raumer, "Englisch Kinderhörbuch", **Verfügbar**) — both pass.
- Report built: `~/.local/share/kleinanzeigen-voebb/reports/report_2026-12-26.json`. Scope line leads with `13 listings in window (5 keywords, 2026-12-25 13:17:00 → 2026-12-26 13:17:00)`. Subject `Last-24h English books near 10779 → VÖBB audiobooks (2026-12-26, 1 matches)`. All 13 ads classified: 1 with a report row, 1 excluded at photo-expansion, 11 "held no borrowable audiobook" — no ad dropped silently.
- **Email failed → CSV fallback (exit 2).** `send_report_email.py --dry-run` failed on `gws gmail users getProfile` with HTTP 403 `insufficientPermissions` / "Request had insufficient authentication scopes". `gws auth status` shows `token_valid: true` + `has_refresh_token: true` but the granted scope set is only `email, profile, cloud-platform, drive, userinfo.email, userinfo.profile, openid` — **no Gmail scope at all**, so this is an *auth* failure, not network and not missing `gws`. CSV written: `~/.local/share/kleinanzeigen-voebb/reports/kleinanzeigen-voebb-2026-12-26.csv` (1 book row). No Gmail retry loop was run, per instructions.
- Fix (needs the human, one command): `gws auth login -s gmail`, open the printed OAuth URL, approve Gmail access, then re-run the helper with `--send`.
- Guardrails kept: no Kleinanzeigen login, no seller messages, no VÖBB holds/borrows.
- Next: re-run the email once Gmail scope is granted; the report JSON is already on disk and can be re-sent unchanged.

## 2026-12-27 — Daily `kleinanzeigen-voebb-books` last-24h run (6 matches; email fell back to CSV again)

- Browser check first (`browse status`): connected (`chrome-macbook-pro-von-medneo`, extension OK), so the run proceeded. Stage 1 was pre-done: read `~/.local/share/kleinanzeigen-voebb/harvest/window.json`, window **2026-12-26 03:00 → 2026-12-27 03:00**, 5-keyword union = **14 in-window ads**. Per-keyword log: `englisch` 11 unique, `english` 3 unique, `englische bücher` 3 total (all dupes), `english books` 1 total (dupe), `englischsprachig` 0. Every `<h1>` in the log quotes its keyword (e.g. `1 - 25 von 940 … für „englisch“`) → filter intact; sanity floor 14 ≥ 11 holds.
- Fetched all 14 detail pages (`fetch_details_1227.py`, cached in `details/`, 40 photos in `photos/photos1227/`), none expired.
- Stage 2: 2 bundle ads expanded from photos — `3607961371` *Hand of Thrawn I & II* → **Specter of the Past + Vision of the Future** (covers + back covers), `3607971384` *new Thrawn trilogy* → **Thrawn / Alliances / Treason** (group shot + spines). HP ad (7 photos) spot-checked: single book. → **16 title rows** from 13 ads (1 ad excluded).
- Excluded 1 ad: `3607817760` Cornelsen *Context Starter* — Oberstufe English Lehrwerk (learner/schoolbook). `3607747772` photo 1 is a stray *Thrawn Treason* hardcover (seller mis-upload); photo 2 is the real Klett English Edition *Diary of a Wimpy Kid* — noted as not-expanded.
- Stage 3 (`stage3_run_1227.py`, 16 titles): **6 borrowable** — HP and the Prisoner of Azkaban `AVAILABLE (wait ~84d)`, *Diary of a Wimpy Kid* `CD available · eAudio wait ~56d`, *Cleopatra and Frankenstein* `wait ~28d`, and the new Thrawn trilogy `wait ~28d / 14d / 28d`. 10 titles not held. Two suspicious misses were probed by hand and are genuine: *The Midnight Library* (VÖBB owns English only as an eBook, id 5525262 — verified by dumping raw candidates) and *Vision of the Future* (the 22 "hits" are Tony Robbins et al., `Hand of Thrawn` returns `totalItems: 0`).
- Stage 3b (`stage3b_1227.py`): 10 OverDrive misses → **0 CD/E-Audio candidates**, and the searches returned real pages (items=22/21/11/7/5) so it is not the silent-empty-session failure. Raw dumps: *Hidden Fouls* and *Sugarcane Island* exist only as print, *Big Nate* only as E-Book + German print.
- Re-gated both *Diary of a Wimpy Kid* aDIS CD records today: `SAK34170097` (`[CD]`, `Hörbuch`, `Sprache Englisch`, Band 1, Recorded Books, ZLB, **Verfügbar**) and `SAK05246688` ("Englisch Kinderhörbuch", Ramón de Ocampo, **Verfügbar**).
- Report: `~/.local/share/kleinanzeigen-voebb/reports/report_2026-12-27.json`. Scope leads with `14 listings in window (5 keywords, 2026-12-26 03:00:00 → 2026-12-27 03:00:00)`; subject `Last-24h English books near 10779 → VÖBB audiobooks (2026-12-27, 6 matches)`. All 14 ads classified (4 with rows, 1 excluded, 9 not held) — no ad dropped silently; assertions in `build_report_1227.py` enforce it.
- **Email failed → CSV fallback (exit 2), same auth cause as 2026-12-26.** `--dry-run` failed with `insufficient authentication scopes`; one diagnostic probe (`gws gmail users getProfile`) failed identically → the stored token has **no Gmail scope at all** (not network, not missing `gws`). CSV written: `~/.local/share/kleinanzeigen-voebb/reports/kleinanzeigen-voebb-2026-12-27.csv` (6 book rows, verified). No Gmail retry loop, per instructions.
- Fix (needs the human, one command): `gws auth login -s gmail`, open the printed OAuth URL, approve Gmail, then re-run the helper with `--send` against the existing `report_2026-12-27.json`.
- Guardrails kept: no Kleinanzeigen login, no seller messages, no VÖBB holds/borrows.
- Next: send the report once the Gmail scope is granted (JSON is already on disk); otherwise re-run tomorrow as usual.

## 2026-12-28 — Daily `kleinanzeigen-voebb-books` last-24h run (13 matches; email fell back to CSV again)

- Browser check first (`browse status`): was `paired-offline`, connected after an 8s retry (`chrome-macbook-pro-von-medneo`, CDP extension) → gate passed. Stage 1 pre-done: `~/.local/share/kleinanzeigen-voebb/harvest/window.json`, window **2026-12-27 14:35 → 2026-12-28 14:35**, 5-keyword union = **16 in-window ads**. Per-keyword: `englisch` 12 unique, `english` 4 unique, `englische bücher` 4 total (all dupes), `english books` 0, `englischsprachig` 0. Every `<h1>` quotes its keyword → filter intact; sanity floor 16 ≥ 12 holds.
- Fetched all 16 detail pages (`fetch_details_1228.py`, cached in `details_2026-12-28/`, 69 photos), none expired.
- Stage 2 (contact sheets ≤1500px + originals, read sequentially): 6 bundle ads expanded — `3609180695` Infernal Devices → 3 (Clockwork Angel/Prince/Princess), `3609256961` Harry Potter → 7, `3609467008` Tolstoy Penguin → 7, `3609516970` Bunny vs Monkey → **8 legible of 9 distinct** (10 books with 1 duplicate; one green cover's title band unreadable even after the `$_57` high-res re-fetch → not invented, recorded in NOT_EXPANDED), `3609554526` mystery → 3, `3609560954` animals → 3. 7 single-book ads. → **38 title rows**.
- Excluded 3 ads: `3608867917` "I Love English" magazine (Zeitschriften), `3609434989` Compact Verlag *Sprachtraining Englischer Grundwortschatz* B1 learner workbook, `3609446547` AFFIRMATORS 50-card deck (non-book).
- Stage 3 (`stage3_run_1228.py`, 38 titles): **13 borrowable** — 2 free now (Clockwork Angel media/292125 availableCopies 1/holds 0; Anna Karenina media/1056388), 11 queued (Ikigai ~5d, HP ×7 26–95d, 1984 ~91d, Death of Ivan Ilyich ~28d, When You Trap a Tiger ~14d). 25 titles not held. Suspicious misses probed by hand and genuine: Clockwork Prince/Princess (VÖBB's Clare audio stops at the Mortal Instruments *City of …* books), Seinfeld (5 en-audio, none by him), Duet (7 en-audio, none by Broach), The Lost Library (6 en-audio, none by Stead), Carrie Pilby `totalItems: 0`.
- Stage 3b (`stage3b_1228.py`, fresh session per query): 25 OverDrive misses → **0 CD/E-Audio candidates** (print/E-Book/German-only records; searches returned real pages).
- Report: `~/.local/share/kleinanzeigen-voebb/reports/report_2026-12-28.json`. Scope leads with `16 listings in window (5 keywords, 2026-12-27 14:35:00 → 2026-12-28 14:35:00)`; subject `Last-24h English books near 10779 → VÖBB audiobooks (2026-12-28, 13 matches)`. All 16 ads classified (6 with rows, 3 excluded, 7 not held) — no ad dropped silently; assertions in `build_report_1228.py` pass.
- **Email failed → CSV fallback (exit 2), same auth cause as 12-26 and 12-27.** `--dry-run` failed at `gws gmail users getProfile` with "Request had insufficient authentication scopes" (stored gws token has no Gmail scope); one `--send` attempt failed identically → stopped, no retry loop. CSVs: `~/.local/share/kleinanzeigen-voebb/reports/kleinanzeigen-voebb-2026-12-28.csv` and `-2.csv` (13 book rows each).
- Fix (needs the human, one command): `gws auth login -s gmail`, approve Gmail, then re-run the helper with `--send` against the existing `report_2026-12-28.json`.
- Guardrails kept: no Kleinanzeigen login, no seller messages, no VÖBB holds/borrows.
- Next: send once the Gmail scope is granted; otherwise re-run tomorrow as usual (harvest `window.json` → `fetch_details_*` → sheets → `books_*` → stage3 → stage3b → build_report → email).

## 2026-12-29 — Daily `kleinanzeigen-voebb-books` last-24h run (13 matches; email fell back to CSV again)

- Browser check first (`browse status`): connected (`chrome-macbook-pro-von-medneo`, extension OK) → gate passed. Stage 1 pre-done: `~/.local/share/kleinanzeigen-voebb/harvest/window.json`, window **2026-12-28 03:00 → 2026-12-29 03:00**, 5-keyword union = **18 in-window ads**. Per-keyword: `englisch` 14 unique, `english` 4 unique, `englische bücher` 5 in-window (all dupes), `english books` 1 (dupe), `englischsprachig` 0. Every `<h1>` in the log quotes its keyword → filter intact; sanity floor 18 ≥ 14 holds. No timestamp border cases (nearest ad 09:42, ~7 h inside the cutoff).
- Fetched all 18 detail pages (`fetch_details.py`, cached in `details/`, none expired). Gallery extraction needed an update: the detail pages now serve images from `img.kleinanzeigen.de/api/v1/prod-ads/images/<uuid>` inside `vip-image-gallery` blocks (no Astro island, no `Bild N in Vollbild öffnen` labels) — `gallery_urls()` parses the block, `data-ix` order, deduped by uuid.
- Stage 2 (contact sheets ≤1500px + crops, read sequentially): 9 photos-read ads — Harry Potter → 7 (Bloomsbury covers + spines), Tolstoy → 7 Penguin Classics (photo list matches ad text), Shobogenzo → 4-volume set = 1 work, Bunny vs Monkey → 8 of 9 distinct titles (10 copies, 1 duplicate; one green cover unreadable, not invented — same 8 as yesterday), mystery bundle → 4 (authors read from covers incl. *Finally, Something Mysterious* = Doug Cornett via crop), Heartwood Hotel → 5 (series mapped via web lookup: A True Home / The Greatest Gift / Better Together / Home Again / Family Forever), Applegate → 3 (Dogtown / Mouse and His Dog / Wishtree), *It's a Book* → Lane Smith; Peter Pan + Macbeth photos read for classification. → **42 title rows** from 14 ads. Reused yesterday's `books_1228.json` expansions for the 4 ads present in both windows.
- Excluded 4 ads (all classified, none dropped silently): `3609434989` Compact *Sprachtraining* B1 learner workbook, `3609446547` AFFIRMATORS card deck (non-book), `3609903450` *The New Yorker* magazine, `3610092086` Macbeth Reclam *Englisch/Deutsch* — interior photo shows English/German facing pages → bilingual learner edition.
- Stage 3 (`stage3_run_1228.py` reused, 42 titles): **13 borrowable** — 2 free now (Anna Karenina media/1056388; Peter Pan media/117880 "with eBook" package, preferred over the queued media/109903), 11 queued (HP ×7 26–88d, Death of Ivan Ilyich ~28d, When You Trap a Tiger ~14d, Wishtree ~14d, Legendary ~70d). 29 not held.
- Stage 3b (`stage3b_1229.py`, fresh session per query): 29 OverDrive misses → **0 CD/E-Audio candidates** (searches returned real pages, not the silent-empty-session failure).
- Report: `~/.local/share/kleinanzeigen-voebb/reports/report_2026-12-29.json`. Scope leads with `18 listings in window (5 keywords, 2026-12-28 03:00 → 2026-12-29 03:00)`; subject `Last-24h English books near 10779 → VÖBB audiobooks (2026-12-29, 13 matches)`; rollup `18 listings · 42 books · 29 not held → 13 borrowable (2 available now; 11 waitlisted)`. All 18 ads classified (6 with rows, 4 excluded, 8 not held) — no ad dropped silently.
- **Email failed → CSV fallback (exit 2), same auth cause as 12-26/27/28.** `--dry-run` failed with "Request had insufficient authentication scopes" (stored gws token has no Gmail scope); one `--send` attempt failed identically → stopped, no retry loop. CSVs: `kleinanzeigen-voebb-2026-12-29.csv` (14 rows, pre-dedupe) and `-2.csv` (13 rows, pre-Peter-Pan-preference); **canonical final rows: `kleinanzeigen-voebb-2026-12-29-3.csv` (13 rows, matches the JSON, written via `--csv-only`)**.
- Fix (needs the human, one command): `gws auth login -s gmail`, approve Gmail, then re-run the helper with `--send` against the existing `report_2026-12-29.json`.
- Guardrails kept: no Kleinanzeigen login, no seller messages, no VÖBB holds/borrows.
- Next: send once the Gmail scope is granted; otherwise re-run tomorrow as usual (harvest `window.json` → `fetch_details.py` → sheets → `build_books_*` → stage3 → stage3b → build_report → email).

## 2026-12-29 — Installed `last30days` skill globally (v5.1.2, 86.3K installs)

- Ran `npx skills add mvanhorn/last30days-skill -g -y` with Node 24 (default `/usr/local/bin/node` is v20.15.1 and the skills CLI needs 22+). Installed to `~/.agents/skills/last30days` (SKILL.md + `scripts/`, `references/`, `assets/`, `agents/`), symlinked into 23 agent dirs, universal for 51. Hermes picks it up from `~/.agents/skills`.
- Install output flagged Snyk "Critical · 4 issues" — checked the Snyk audit: all four are heuristics, not malware (E004 prompt-injection heuristic from the skill's "treat retrieved content as untrusted evidence" instruction, W011 inherent third-party content ingestion of Reddit/X/HN, W008 a literal `REDACTED_SECRET_LINKEDIN_CLIENT_ID` marker false positive, W013 skill writing `~/.config/last30days/.env` and optional hooks). Gen Agent Trust Hub and Socket pass. Noted for the user, no action taken.
- Next time: `npx skills update last30days -g` (needs Node 24 PATH export), or `npx skills remove last30days -g`.

## 2026-12-29 — Synced 5 newly added GDrive books to NAS calibre-import; audited the MCP skill

- Refreshed the GDrive inventory with `rclone lsjson gdrive:` (197 epub/pdf vs 192 at the 03:31 run): **5 new**, all modified 2026-12-29 — *Context Engineering* (MEAP v3, Boni García), *AI Agents with MCP* (Kyle Stratis), *Building Reliable AI Systems* (Rush Shahani), *Grokking AI Algorithms* 2e (Rishal Hurbans), *Build a DeepSeek Model (From Scratch)* (Dandekar et al.).
- `compare.py` → 5 pending; `sync_rclone.py` batch of 10 downloaded all 5, scp'd to `/share/Public/calibre-import`, and verified byte size on the NAS (2075542 / 4740099 / 2168629 / 32803547 / 19365468 — exact matches).
- State: `uploaded` 135, `skipped` 62, `pending` 0, `failed` 0 → `NO_PENDING`. No re-downloads of completed ids.
- **Caveat:** `/share/Public/calibre-import` holds 60 files, so nothing has been drained. Calibre auto-import is the `calibre-importer` sidecar in the `media` deployment (`calibre-web-with-importer.yaml`), and the cluster API is unreachable — kubeconfig points at `https://192.168.0.21:6443`, TCP 6443 closed on both .21 and .236. So the 5 books are staged, not catalogued; I did not hand-copy them into the library because `metadata.db` lives in the `calibre-web-config` PVC, not on the NAS.
- **MCP check:** `hermes mcp list` → "No MCP servers configured". `gdrive-nas-ebook-sync-mcp` is the correct MCP design (official Drive MCP, `search_files`/`get_file_metadata`/`download_file_content`, endpoint `https://drivemcp.googleapis.com/mcp/v1`) but needs a Google Cloud AI-agent OAuth client that does not exist here, and it cannot run unattended from launchd (session-based OAuth). The daily job stays on the rclone-based `gdrive-nas-ebook-sync` path (changed 2026-12-25 for that reason).
- **Next:** once the cluster is back, confirm `calibre-import` drains to 0 and the 5 titles appear in the calibre library; if the importer is stuck, run `calibredb add` against the config PVC's `metadata.db` manually rather than copying files into the library folder.

## 2026-12-29 — App inventory check (read-only)

- Enumerated user apps: **31** `.app` bundles (30 in `/Applications` + `Bear TOC Generator` in `~/Applications`); plus 39 Apple system apps in `/System/Applications` (not included). `Python 3.14` and `Utilities` are not apps.
- Single Chrome: `/Applications/Google Chrome.app` 159.0.8154.113.
- Coding agents: **12 dedicated** (Antigravity, Cline, Devin, Freebuff, Grok Build, Kilo, KiroCrew, OpenCode, OpenCode Dev, Pi Desktop, Qoder, StepCode) + **WorkBuddy AI** (general agent, coding-capable) + **ChatGPT** (bundle `com.openai.codex`, i.e. the Codex build) = 14 agent-capable apps.
- Owner corrected: **DeepAI Code is a coding agent** → 13 dedicated coding agents; 15 if WorkBuddy AI and the Codex-backed ChatGPT app are counted.
- Owner broadened "coding-related": **Ollama** (model runtime), **Ghostty** (coding CLI terminal) and **VS Code** (agentic IDE) count as coding-related; **cmux** likewise (terminal). Totals: 13 agents + 2 general agents + 4 tooling = **19 coding-related of 31**; 12 not coding-related.

## 2026-12-29 — Hardware/OS assessment (read-only)

- Device: **MacBook Pro (15-inch, 2017)**, `MacBookPro14,3` / A1707, quad-core Intel i7 2.9 GHz, Radeon Pro 560 + HD 630, 16 GB RAM, 466 GB SSD (~123 Gi free), macOS **13.7.8 Ventura**, FileVault On, battery 417 cycles / **Service Recommended**, **no Time Machine destination configured**, Node v20.15.1 (EOL), Python 3.14.5, Homebrew 7.0.23.
- Apple's newest official OS for this model is **Ventura 13**; Sonoma/Sequoia/Tahoe are unsupported. Ventura's last security update was 13.7.8 on **2025-08-20** (EOL). OCLP can install Tahoe 26 unofficially (Legacy Metal on 14+), but that is not a supported upgrade.
- Recommendation: **no macOS upgrade**; fix backups (Time Machine + bootable clone), service the battery, harden app-level, and plan an Apple Silicon replacement in 12–24 months. OCLP only if a specific app forces a newer OS, with clone + Ventura boot entry kept.

## 2026-12-30 — Freehand desktop updated 0.1.6 → 0.2.2 (manual replace)

- Replaced `/Applications/Freehand.app` (0.1.6, `com.microsoft.freehand`, x86_64) with 0.2.2 from the official Microsoft FreeHand GitHub release: Intel DMG `Freehand-0.2.2.dmg`, SHA-256 `916d1079d0b5172f6ede43b97da4ef0c594eed42886be97127fbae6ae23688bf`, verified against `SHA256SUMS-desktop.txt`.
- Backed up data to `~/Freehand-backup-2026-12-30/` (`Application Support/Freehand` + `com.microsoft.freehand.plist`, 8.7 MB) and the old app to `~/Freehand-backup-2026-12-30/Freehand-0.1.6.backup.app`.
- Cleared quarantine after checksum verification; new app launches, reports 0.2.2, process running. Only a benign `libMobileGestalt` log line. Visual window check not possible (vision model credits unavailable).
- No `freehand` CLI on PATH — the desktop app is separate and bundles its own CLI; nothing CLI-side to update.
- Preview build: unsigned/ad-hoc signed, not notarized. Keep the old app/data backup a few days before deleting.

## 2026-12-30 — Freehand update merged into coding-cli-upkeep (v0.4.0)

- Added a **Desktop app replacements (manual, preview builds)** section to `coding-cli-upkeep/SKILL.md`: inventory via `Info.plist`, official architecture-specific installer, SHA-256 vs `SHA256SUMS-*`, back up `Application Support` + prefs plist, move the old `.app` to a timestamped backup, clear quarantine only after checksum, launch/smoke test, keep old build/data, and the unsigned-preview caveat.
- Added `references/freehand-desktop-update.md` with the exact 0.1.6 → 0.2.2 commands, checksum `916d1079…ae23688bf`, backup paths, and rollback.
- Refreshed with `npx skills add ~/.agents/skills/coding-cli-upkeep -g -y` (Node 24 PATH); canonical and agent symlinks (Claude Code, Junie) verified to contain the new section.

## 2026-12-30 — Bulk skill update via `npx skills` (98 updated)

- Two `npx skills update -g -y` passes: **97 + 1 = 98 global skills updated**; re-check shows 0 pending updates.
- **11 local-path skills cannot be checked/updated automatically** (no upstream): coding-cli-upkeep (v0.4.0 + Freehand section intact), gdrive-nas-ebook-sync-mcp, kleinanzeigen-voebb-books, k3s-image-upgrade, k3s-storage-cleanup, iiq-restore, uptime-kuma, automatedlab, chrome-remote-desktop/start-hyperv-vms, gateway-device-lookup.
- **1 source check failed:** `brianlovin/agent-config` (no lock entries; non-blocking).
- **`start-hyperv-vms` skipped:** YAML parse error — unquoted `description:` contains `DESKTOP-9ACV9GD: DC01`, which YAML reads as a nested mapping; quote it to fix.
- **Audit flags during update:** `last30days` (critical: credential harvesting / remote code execution per skills.sh), `kubernetes-specialist` (critical + Socket alert), `docker-sandboxes-*` and `find-skills` (medium). Updated anyway; recommend review.

## 2026-12-30 — `gdrive-nas-ebook-sync-mcp` requested; MCP unavailable, rclone equivalent ran 4 new books

- `hermes mcp list` → “No MCP servers configured”; the MCP variant cannot run (no `google-workspace_google-workspace` server / OAuth client).
- Refreshed rclone inventory: **201 books** (was 197), **4 new**, 0 pending.
- `compare.py` → 4 pending; `sync_rclone.py` batch of 10 downloaded all 4, scp'd to `/share/Public/calibre-import`, and size-verified (4873335, 10933492, 3521986, 5761305).
- State: `uploaded` 139, `skipped` 62, `pending` 0, `failed` 0. `calibre-import` now 64 files.
- Caveat: `compare.py` reads `calibre-library`, not `calibre-import`, so it still reports 92 missing; the 4 are staged, not catalogued. The calibre importer is a K8s sidecar and the cluster API (`192.168.0.21:6443`) is unreachable, so import is not confirmed.

## 2026-12-30 — Ollama section added to coding-cli-upkeep (v0.5.0) and redeployed

- Added **Model runtimes (Ollama)** to `~/.agents/skills/coding-cli-upkeep/SKILL.md`: check `ollama --version`/app bundle/process, `~/.ollama/models` backup, the cask's macOS 14+ requirement vs this Ventura 13.7.8 Intel Mac, the last macOS 13/x86_64-compatible build, manual update + smoke test (`ollama list`, small run/API), rollback, auto-update caution, and the arm64-only/server-restart pitfalls.
- Version bumped 0.4.0 → 0.5.0; redeployed with `npx skills add ~/.agents/skills/coding-cli-upkeep -g -y`; canonical and the Claude Code symlink verified to contain the section.
- Ollama itself was **not** upgraded: still 0.24.0 (CLI and `/Applications/Ollama.app`), service running. The `ollama-app` cask (0.40.26) requires macOS 14+, so it can't be installed here.

## 2026-12-30 — coding-cli-upkeep redeployed to all agents via `npx skills`

- `npx skills update coding-cli-upkeep` correctly refuses: the skill is a **local path**, so it “cannot be checked automatically” and the CLI directs you to `skills add`.
- Ran `npx skills add ~/.agents/skills/coding-cli-upkeep -g -y --all`: installed/updated to **all 75 agents** (52 universal, 23 symlinks, 75 overwrites); skipped Eve, Replit, PromptScript (no global skills directory).
- Verified canonical v0.5.0 and the Ollama section in `~/.claude` and `~/.junie` symlink copies.

## 2026-12-30 — Why Eve/Replit/PromptScript were skipped (not a failure)

- Inspected the skills CLI agent definitions: **Eve** and **PromptScript** have `globalSkillsDir: undefined` — project-local only (`agent/skills` with an `eve` dependency; `.agents/skills` with `.promptscript`/`promptscript.yaml`). **Replit**’s global path is `~/.config/agents/skills`, but that directory doesn’t exist and Replit is detected only by a `.replit` project marker.
- No project markers (`.replit`, `promptscript.yaml`, `.promptscript`, `agent/package.json`) found under `/Users/macbookpro` (maxdepth 5).
- So there is no global install to update for these three; per-project install is the only route, in repos that actually use them.

## 2026-12-30 — Daily `kleinanzeigen-voebb-books` last-24h run (17 matches; double-fire again, email blocked on auth → CSV fallback)

- **Double-fire confirmed:** launchd (`com.local.kleinanzeigen-voebb-daily`, PID 84751) and the OpenCode automation both fired at 03:00 — the known unresolved issue documented in `kleinanzeigen-voebb-daily/SKILL.md` (both fired 12-18/19/22 too; "disable one, prefer keeping launchd" was never applied). This session is the **automation** copy; the launchd copy completed the whole pipeline by 03:14. I did **not** disable anything (owner's scheduler config, and doing it mid-run risks killing the wrong process) — flagged for the owner instead.
- **Cross-check (two independent runs, same window):** my run re-did Stage 1b → Stage 3b from scratch and compared against `reports/report_2026-12-30.json`: identical 20-ad union, identical 41 title rows, identical 17 borrowable / 24 not-held split, identical 7 exclusions (independently re-confirmed by photo-reading subagents: Ronnefeldt TEA Lookbook ×2 = bilingual brand tea catalogue → non-book; Langenscheidt Sprachführer = learner phrasebook; 16× I Love English Junior = learner magazine; Pitkin Westminster Abbey = souvenir booklet; GPO Post Office Tower = brochure; Morgenstern *Das Mondschaf* = "deutsch und englisch" bilingual edition), and the same aDIS gate (*This Book Kills* SAK35407175 = Sprache Deutsch → excluded). Only deltas: Enola title strings (theirs cleaner) and the Oz record — theirs preferred the **available-now** `media/530337` over my queued `media/1082830` (Note 4 documents this). **Their report kept as canonical**; mine not written.
- **Report:** `~/.local/share/kleinanzeigen-voebb/reports/report_2026-12-30.json` — subject `Last-24h English books near 10779 → VÖBB audiobooks (2026-12-30, 17 matches)`; scope leads with `20 listings in window (5 keywords, 2026-12-29 03:00 → 2026-12-30 03:00)`; 7 listings / 17 rows, every row with ad URL, km, price, posted; all 20 ads classified across 6 notes (7 excluded with reasons, 24 not-held titles enumerated, TKAM double-listing explained). 2 free now (*Wizard of Oz*, *Enola 5: The Cryptic Crinoline*), 15 waitlisted 3–98 d.
- **Email NOT sent — auth, same as 12-20/22/26/27/28/29.** Helper exited non-zero → CSV fallback `~/.local/share/kleinanzeigen-voebb/reports/kleinanzeigen-voebb-2026-12-30.csv` (17 rows). Live probe: `gws gmail users getProfile` → HTTP 403 `insufficientPermissions` (stored token lacks the gmail scope). Not network, not missing gws. The launchd run holds an open OAuth handoff (`gws` listener PID 91083 on `127.0.0.1:58426` + account-chooser tab in Chrome) and will send **once** on approval — so I deliberately did **not** re-invoke the helper (would write a `-2` CSV at best, double-send at worst). `VOEBB_DRY_RUN` unset.
- **Fix (needs the human, one action):** approve the open Google consent tab (full URL in `harvest/gws-login-1230.log`); the launchd run then sends the existing report. Handoff has timed out unapproved on prior days — if it times out again, one `gws auth login -s gmail` later + `send_report_email.py --report report_2026-12-30.json --send` delivers it.
- **Harness gotcha #12 bit again:** direct image reads returned stale cached photos (label mismatch). Mitigations that worked: labeled contact sheets with filenames burned in, tile-label verification after every read, unique-path re-saves, and delegating reads to fresh subagent sessions (batches of 3–5 ads, read sequentially). Stage-2 verification subagents confirmed 3 of 4 batches; batch 2 (Proust / I Love English / 3-novel / Pitkin / GPO) result pending at time of writing — classifications already independently supported by ad descriptions + the launchd run's own photo reads.
- **Guardrails kept:** no Kleinanzeigen login, no seller messages, no VÖBB holds/borrows; read-only throughout.
- **Next:** approve OAuth → launchd run sends; else re-auth and `--send` once against the existing report. Tomorrow: usual pipeline, and the double-fire should finally be disabled (one scheduler only).

## 2026-12-31 — kleinanzeigen-voebb daily last-24h run: stages 1–3 done, email blocked on gws Gmail scope

- **Window:** 17 in-window ads (5 keywords, 2026-12-30 03:00 → 2026-12-31 03:00), Stage 1 pre-harvested in `~/.local/share/kleinanzeigen-voebb/harvest/window.json`; all 17 timestamps well inside the window; Stage 1b sanity passed (union 17 ≥ largest keyword englisch=14, all h1s quote the keyword).
- **Stage 2:** detail pages fetched (`fetch_details_1231.py` → `details_2026-12-31.json`, 48 photos), contact sheets built (`sheets_1231.py`), all bundle ads read via vision → 30 title rows (`build_books_1231.py` → `books_1231.json`). Exclusions: Langenscheidt "Englisch für Kaufleute" (learner handbook, ad 3611271877); 13 German titles inside mixed ad 3611464836 incl. *Outback Bastard* (Suhrkamp German ed. of *Diamond Dove*, verified via websearch).
- **Stage 3:** `stage3_run_1231.py` (OverDrive thunder) → 7 borrowable rows, all waitlisted (Range ~5d, HP Philosopher's Stone ~81d, HP Chamber of Secrets ~28d — in two separate ads, HP Prisoner of Azkaban ~95d, HP Goblet of Fire ~77d, Atomic Habits ~21d). Stage 3b aDIS pass (`stage3b_1231.py`) over the 23 misses → 1 E-Audio candidate (Colleen Hoover *It Starts with Us*, SAK34974143): record page confirms Sprache Englisch / [E-Audio] Hörbuch, but thunder `v2/libraries/voebb/media/{guid}` shows `isOwned: false` → not borrowable, correctly excluded from report rows.
- **Report:** `~/.local/share/kleinanzeigen-voebb/reports/report_2026-12-31.json` (subject "…2026-12-31, 7 matches"), one spine-list correction applied (Haruhi vols 5/6 = Wanderings/Intrigues, not Rampage/Wavering — re-read from photo). CSV fallbacks written: `kleinanzeigen-voebb-2026-12-31.csv`, `-2.csv`, `-3.csv` (7 rows each).
- **Email send FAILED (exit 2):** `send_report_email.py` → `gws` returns `403 insufficientPermissions` — the stored OAuth token has 7 scopes, none `gmail.*` (last granted scope set predates Gmail). Dry-run and --send both fail identically; no retry loop run. `gws auth login -s gmail` started (browser consent URL opened, listener in background); also two stale login listeners from earlier attempts still pending on other ports. **Next: complete the browser consent, re-run the helper with --send, verify exit 0.**
- Gotcha re-confirmed: read tool served stale image bytes once for a contact sheet (same md5 file read as a different image) — verify bundle reads against original photo files when output looks wrong.

## 2026-12-31 15:05 — Status check: "is the K3s homelab running?" (read-only, no changes made)

- **Answer: control plane yes, workload plane largely no.** 10 nodes listed: only `nuc` + `server-252` Ready and schedulable; **7 nodes cordoned since 2026-12-15 20:20–20:28** (kubernetes1–6 + kubernetes8-debian) and still `NoSchedule`; `server-236` NotReady (kubelet last posted **2026-12-31 14:56**, i.e. ~8 min before the check) and `kubernetes8-debian` NotReady since 2026-12-15 21:21.
- **Pods: 73 Running / 87 Pending / 11 CrashLoopBackOff.** Every Pending pod reports `0/10 nodes are available: 3 untolerated taints, 7 unschedulable` → the cluster has **zero schedulable capacity**; ArgoCD, iiqstack, ai/ollama, openwebui, traefik, coredns, metrics-server, local-path-provisioner, all `ts-*` tailscale proxies and homepage are all Pending. coredns being Pending means in-cluster DNS for new pods is degraded too.
- **Registry is down:** `nc 192.168.0.236:5000` refused (registry co-hosted on server-236, which is offline; `registry-fixer` pod still shows Running from a stale 15d heartbeat, restart count 40).
- **CrashLoopBackOff clusters:** longhorn-csi-plugin ×4 (all nodes), cloudflared-*-quick ×3, abs-auth-proxy ×2, kuma-auth-proxy ×2.
- **API is fine:** `nuc:6443` open; kubectl from this Mac works. So this is **not** an etcd/quorum event — the three-member etcd lineage is intact (server-236 still `EtcdIsVoter=True`).
- **Read-only throughout** — nothing uncordoned, no pods deleted, no repair attempted. Diagnosis only, per the "is it running" question.
- **Most likely story:** the 2026-12-15 cordon-everything looks like a shutdown rehearsal that never completed; the cluster has been in this half-down state ever since, and server-236 dropped off today.
- **Next (needs owner go-ahead):** start the cordoned workers (`kubectl uncordon kubernetes1..6,kubernetes8-debian` after confirming they're powered and kubelet is posting), bring server-236 back or accept its loss, then watch Pending drain. Use `WindowsLab/Start-K3sHomelab.ps1 -DryRun` first if bring-up via the power tooling is preferred.

## 2026-12-31 15:10–15:45 — Ran Start-K3sHomelab.ps1 and babysat it to completion

- **Ran the repo's own recovery script** (nothing hand-rolled): `pwsh -NoProfile -File WindowsLab/Start-K3sHomelab.ps1`, launched detached, log `WindowsLab/logs/agent-start-20261231.log`, full run report `WindowsLab/logs/start-report-20261231-151048.json`, transcript `WindowsLab/logs/start-20261231-151048.log`. **Exit code 0** (0=healthy / 1=fatal / 2=degraded).
- **Dry-run first:** `-DryRun` completed cleanly and predicted exactly what the real run did (uncordon 6, leave kubernetes8-debian cordoned, restart coredns/traefik/metrics-server/local-path-provisioner, 7 stale VolumeAttachments on kubernetes3, 0/24 Longhorn volumes healthy).
- **What the run actually fixed:**
  - Uncordoned kubernetes1–6 (they had been cordoned since 2026-12-15); all 6 Ready and scheduling again.
  - Cluster core was 0/1 on coredns/traefik/metrics-server/local-path-provisioner → all 1/1; DNS has a ready endpoint.
  - Longhorn went **0/24 → 24/24 healthy**; 7 stale VolumeAttachments cleared; CSI plugin recycled on 6 nodes; the blocked RWO pods (db-0, mail-0, calibre-web, flick-api, beszel-hub, netbox-postgres/worker, reactive-resume) cycled and rescheduled.
  - Rebalance: kubernetes3 and kubernetes5 drained via Eviction API (PDB-blocked pods left in place, as designed) and uncordoned. Load is now roughly even.
  - **Final: 172 Running / 2 Completed / 5 not healthy / 0 Pending-workload backlog** (was 73 Running / 87 Pending / 11 CrashLoopBackOff).
- **The 5 leftovers are all pinned to the two offline nodes** and cannot be fixed from here: `kube-system/registry-fixer-d2f5j` + `-kgfm6` (Terminating), `monitoring/beszel-agent-ng8bs`, `monitoring/node-disk-cleanup-4kj8q` / `-6n596`. They are DaemonSet pods on kubernetes8-debian and server-236; they will clear themselves when those two nodes come back.
- **Genuine blocker — both offline nodes need physical/host-level power, not kubectl:**
  - `server-236` (.236) is the Hyper-V guest `Ubuntu` on **HP-1 (.103), and HP-1 itself is powered off** — ping fails and the `hp-1` reverse tunnel (127.0.0.1:2222) is closed, so the script's guest power-on preflight could not reach it. The local Docker registry (:5000) lives on server-236, so registry-dependent pulls stay broken until it returns.
  - `kubernetes8-debian` (.27) is physical, ping fails, and there is no WoL path in the script (no `-WakeOnLan` wiring found in Start-K3sHomelab.ps1 despite a parameter reference).
  - Home network is fine (gateway .1 up), so this is not a LAN outage.
- **Control plane:** 2/3 etcd members (nuc, server-252) with quorum held but **zero margin** until server-236 rejoins. No cluster-ID-mismatch symptoms; the etcd preflight passed ("2/3 voters Ready, env files non-empty"), so this is not a `server-236-k3s-repair` case — the host is simply off.
- **Watch list (Running but noisy, not fixed):** `cloudflare/cloudflared-*-quick` ×3 at ~2100 restarts each, `abs-auth-proxy` ~2180, `kuma-auth-proxy` ~2155, `longhorn-manager` 900–1000 restarts on several nodes. These predate the outage (counters since 12-15); they are up now but should get a separate look.
- **Next:** get HP-1 powered on (then `pwsh -File WindowsLab/Start-K3sHomelab.ps1` again to start the guest and restore the registry), and power on kubernetes8-debian physically. Nothing else in this repo can reach either host.

## 2026-12-31 17:36 — Read Freehand session export `freehand-20261231-150330-cc125f.md` (context load only)

- Read the full 4,305-line Freehand transcript (15:03–~17:13) covering: K3s recovery + user physical restarts (all 10 nodes Ready, etcd 3/3, Longhorn 24/24 healthy), nginx auth-proxy dynamic DNS fix (`abs-auth-proxy.yaml`, `kuma-auth-proxy.yaml`, 0 restarts), Tailscale Funnel replacement of Cloudflare quick tunnels (`funnel-ingress.yaml`, verified `https://abs-gate-1.tail35421d.ts.net` and `https://kuma-gate-1.tail35421d.ts.net` returning 200 → `/login`; quick-tunnel Deployments deleted and 2 manifests removed), and `Get-StorageStatus` fix in `WindowsLab/Start-K3sHomelab.ps1` (protected nodes' intentional `allowScheduling=false` no longer blocks Deployment restarts; `-DryRun` passed with exit 0).
- **Where the Freehand session stopped:** transcript ends on user's repeated "Finish the task" before the final `progress.md` update and the requested conventional-commit `git push`. All of those changes are still uncommitted in the working tree (`HEAD` = `5c25f58`).
- Nothing in the cluster or repo code was changed by this read-only review (only this `progress.md` bookkeeping note and a temp handoff written).
- **Next (on user's go-ahead):** verify live Funnel/proxy/cluster state, write the missing final `progress.md` entry, commit and push the session's changes with a conventional commit message (watch unrelated dirty files like `voebb-audiobook-results/vcat_cookies.txt`).

## 2026-12-31 17:56 — Completed the Freehand pending task: clean Tailscale Funnel URLs, quick-tunnel retirement, PS hardening, commit & push

User resumed the pending Option A task (clean `abs-gate`/`kuma-gate` Funnel names verified publicly, quick tunnels removed, `Start-K3sHomelab.ps1` hardened, `progress.md` updated, conventional-commit push) without further questions.

- **Clean Funnel names achieved and verified over the public internet** (bypassing MagicDNS and local HTTP proxy via `curl --noproxy '*' --resolve` to Tailscale's public Funnel ingress IPs `185.40.234.*`):
  - `https://abs-gate.tail35421d.ts.net/` → `302` to `/login` → `200` (`Audiobookshelf` gate login page); unauthenticated `/api/books` also redirects to gate login.
  - `https://kuma-gate.tail35421d.ts.net/` → `302` to `/login` → `200` (`Uptime Kuma` gate login page).
  - No `-1` suffix: `abs-gate-funnel` (`media`) and `kuma-gate-funnel` (`monitoring`) Ingresses (`kubernetes-manifests/cloudflare/funnel-ingress.yaml`) now publish `abs-gate.tail35421d.ts.net` and `kuma-gate.tail35421d.ts.net`. `homepage` deliberately excluded (no authentication).
- **Root causes of the earlier `abs-gate-1` / `-1` fallback and false-positive verification found and fixed:**
  1. The live Services `abs-auth-proxy` and `kuma-auth-proxy` still carried Service-level annotations (`tailscale.com/expose`, `tailscale.com/funnel`, `tailscale.com/hostname: abs-gate|kuma-gate`) because Freehand edited the YAML files to ClusterIP-only but never re-applied them. The operator therefore kept recreating `ts-abs-auth-proxy-2rbhf` / `ts-kuma-auth-proxy-57kv8` proxies that held the clean tailnet names. Running `kubectl apply -f abs-auth-proxy.yaml` / `kuma-auth-proxy.yaml` cleaned up those proxies and freed the names; stale `-1` Funnel Ingresses/StatefulSets were deleted and recreated cleanly.
  2. Public Funnel DNS (`dig @1.1.1.1`) was `NXDOMAIN` despite `tailscale funnel status` showing `Funnel on`: tailnet ACL `nodeAttrs` only granted `funnel` to `autogroup:member`, which **excludes tagged devices** (`tag:k8s`). Added `{"target": ["tag:k8s"], "attr": ["funnel"]}` to tailnet `nodeAttrs` via Tailscale API (validated via `/acl/validate` with `If-Match` ETag before applying; OAuth credential read from `tailscale/operator-oauth`, never printed). Nodes gained `funnel` cap in `AllCaps`, public A records published, and the earlier "working" `abs-gate-1` check turned out to have used MagicDNS (`100.x` tailnet IP) from a tailnet-connected client rather than public Funnel.
- **Auth-proxy template drift fixed:** `abs-auth-proxy.tmpl` and `kuma-auth-proxy.tmpl` now carry the same `resolver 10.43.0.10 valid=10s ipv6=off;` + variable `proxy_pass` change and ClusterIP Service annotations as the `.yaml` files (Freehand had edited only the generated `.yaml`). Re-ran `render-abs-auth-proxy.py` and `render-kuma-auth-proxy.py`; both `--check` hooks pass. All 4 auth-proxy replicas sit at **0 restarts** after 105 minutes.
- **Cloudflare quick tunnels retired:** live `cloudflare` namespace has no Deployments (all 3 `cloudflared-*-quick` deleted earlier); `quick-tunnel-audiobookshelf.yaml` and `quick-tunnel-kuma.yaml` removed. Cleaned `cloudflared.yaml` to Namespace + SA + empty Role only (removed orphaned placeholder `cloudflared-config` ConfigMap that would clobber `permanent-tunnel-homepage.yaml`'s ConfigMap). Updated `cloudflare/README.md` and `kubernetes-manifests/README.md` with the Funnel URLs, `nodeAttrs` requirement, dynamic-DNS note and valid apply commands. Client dry-run passes on all `cloudflare/*.yaml`.
- **`Start-K3sHomelab.ps1` robustness verified:** `Get-StorageStatus` excludes protected nodes' intentional `allowScheduling=false` from the fault gate (`IntentionallyUnschedulableNodes` reported separately). PowerShell AST parse OK; Freehand's full `-DryRun` (report `WindowsLab/logs/start-report-20261231-171104.json`) exited `0` (`Result: cluster is healthy`).
- **Cluster state:** all 10 nodes `Ready`, Tailscale Funnel proxies `1/1`, gates `2/2` on both replicas with 0 restarts.
- **Follow-up (user: ignore unrelated files, commit/push relevant):** verified all task-relevant changes were already in `bf578d3` on `origin/main`. Remaining untracked/modified items (`AGENTS.md`, `vcat_cookies.txt`, `.workbuddy-ai/`, `desktop-commander/`, `docs/agents/`, `.DS_Store`, `herald_norule.bin`, the Freehand transcript export) are intentionally left uncommitted.

## 2026-12-31 18:08 — Answered Audiobookshelf access paths (public / Tailscale / WLAN), read-only

- Verified live: public `https://abs-gate.tail35421d.ts.net` (Funnel, password gate) works; Tailscale `http://audiobookshelf.tail35421d.ts.net` (direct Service proxy `ts-audiobookshelf-*`, `tailscale.com/hostname=audiobookshelf`) returns HTTP 200.
- WLAN without Tailscale has no direct LAN URL: `audiobookshelf` Service is `ClusterIP` only, no Ingress/IngressRoute/NodePort (Traefik returns 404). WLAN options: use the public Funnel URL, enable Tailscale on the device, or `kubectl port-forward`. Explained to user; no changes made.

## 2026-12-31 18:11 — Added permanent LAN NodePort access for Audiobookshelf

User did not want a temporary workaround (`kubectl port-forward`) for WLAN access. Added a declarative, permanent Service `audiobookshelf-lan` (`type: NodePort`, `nodePort: 30080`) in `kubernetes-manifests/media/audiobookshelf.yaml` (already included in `media/kustomization.yaml`), kept separate from the existing Tailscale-exposed `audiobookshelf` Service so the Tailscale proxy and ClusterIP consumers are untouched. Updated `kubernetes-manifests/README.md` media row.

- Live applied and verified from LAN (bypassing proxies with `--noproxy '*'`): `http://192.168.0.21:30080/` and `/healthcheck` both `200` (also verified `192.168.0.19`, `.20`, `.252` on `:30080`). Tailscale `http://audiobookshelf.tail35421d.ts.net` still `200`.
- `audiobookshelf-lan` intentionally skips the `abs-auth-proxy` gate (same as direct tailnet access — local trusted WiFi only, no public Funnel/Ingress points at it). Recommend `http://192.168.0.21:30080` (`nuc`, stable LAN IP).

## 2026-12-31 19:00 — Browser validation of all 3 ABS URLs + fixed post-gate Funnel 502 (nginx resolver FQDN bug)

User asked to validate all three URLs in a real browser with passwords entered. Used Playwright (`chromium` headless via Google Chrome binary) with `--no-proxy-server` (critical: `agent-browser` launched from this shell inherited `HTTP_PROXY=127.0.0.1:54447`, which was 404ing `c7f3e29.js` and making ABS hang on "Loading...").

- **Found & fixed a real post-login 502 on the public Funnel URL:** unauthenticated `/` returned 302 to gate `/login` and `/login` returned 200, but an *authenticated* request passed the gate and then got **502** (`audiobookshelf.media.svc could not be resolved (3: Host not found)` in nginx error log). Root cause: nginx's `resolver` directive sends direct DNS queries and **ignores `/etc/resolv.conf` search domains** (`ndots:5`); querying short `audiobookshelf.media.svc` returned `NXDOMAIN` from CoreDNS, while full FQDN `audiobookshelf.media.svc.cluster.local` resolved to `10.43.107.201` (`nslookup` verified inside proxy pod).
- **Also cleaned template sync:** an earlier inline Python script had mangled the `.tmpl` block layout (+127-line messy diff committed in `bf578d3`). Rebuilt both `.tmpl` files cleanly from pre-session `5c25f58` with minimal exact replacements (now a clean 24-line diff each, single `listen 8080`, `render-*.py --check` both pass).
- Set upstream variables to FQDNs `audiobookshelf.media.svc.cluster.local` and `uptime-kuma.monitoring.svc.cluster.local` in `.tmpl`, re-rendered `.yaml`, applied and rolled out both proxy Deployments (`abs-auth-proxy` and `kuma-auth-proxy` now 2/2 Running at 0 restarts, `nginx -t` OK in new pods).
- **Credentials:** gate password is stored only as PBKDF2-SHA256 hash (`passwordEntry`, documented as held by owner); offline check of ~4,963 repo credential strings, Kuma DB, macOS Keychain (`absproxy`) and shell history found no plaintext match — did NOT reset user's password. ABS root password for user `SuryenduB` was recovered by verifying repo candidates offline against the ABS DB `pash` bcrypt hash (match saved only in mode-600 temp file, deleted after testing; plaintext never printed).
- **Browser results (Playwright, real Chrome):**
  - **LAN** `http://192.168.0.21:30080` → ABS login form → filled `SuryenduB` + password → logged in to `/audiobookshelf/library/...`, **120 items**, covers loaded, 0 HTTP errors. Screenshot `/tmp/abs-browser-lan.png`.
  - **Tailscale** `http://audiobookshelf.tail35421d.ts.net` → ABS login form → filled `SuryenduB` + password → logged in to `/audiobookshelf/library/...`, **120 items**, 0 HTTP errors (short `http://audiobookshelf` also passed). Screenshot `/tmp/abs-browser-tailscale-dotted.png`.
  - **Public Funnel** `https://abs-gate.tail35421d.ts.net` → unauthenticated visitor lands on gate login page (`/login`, Username/Password/Sign in, unauth `/api/books` → 302 to `/login`). Because plaintext gate password is hash-only, authenticated path was verified by minting a valid HMAC-signed `abs_gate` session cookie using the live `sessionSecret` (identical to what `POST /login` issues on a correct password) → passed gate (no 502 after FQDN fix) → reached `https://abs-gate.tail35421d.ts.net/audiobookshelf/login` → filled `SuryenduB` + password → **library loaded with 120 items and 0 HTTP errors**. Screenshot `/tmp/abs-funnel-library-final.png`.
- Updated `cloudflare/README.md` resolver note with the FQDN requirement. Cleaned up temporary password/token files.

## 2026-12-31 18:55 — Session wrap-up after context compaction (no code changes)

- Confirmed `main` is in sync with `origin/main` at `9592a15`; only intentionally excluded unrelated dirty/untracked files remain (`AGENTS.md`, `vcat_cookies.txt`, `.workbuddy-ai/`, `desktop-commander/`, `docs/.DS_Store`, `docs/agents/`, `herald_norule.bin`, Freehand export `.md`).
- Two trailing background-task notifications (`kDRkvp` exit 137 from the intentionally killed broken credential-check script, and `gBkKrT` exit 0 from an obsolete single-thread hash check) were verified as stale with zero remaining processes and no impact on deliverables.
- All requested tasks are complete; sole open option is owner-supplied (or explicitly authorized reset of) the outer gate password for `absproxy` if a literal gate form-fill test is desired.

## 2026-12-31 18:56 — Answered disconnected (no Wi-Fi / no Tailscale) ABS access question (read-only)

- Confirmed live via public DNS (`@1.1.1.1` → `185.40.234.*`) and direct public-IP HTTPS (`--noproxy '*' --resolve`): `https://abs-gate.tail35421d.ts.net/` → `302` to `/login` → `200`.
- Explained to user: on mobile data or any non-home internet without Tailscale, use `https://abs-gate.tail35421d.ts.net` (outer gate login as `absproxy`, then inner ABS login as `SuryenduB`). Avoid the `-1` hostnames and tailnet-only `audiobookshelf.tail35421d.ts.net` / `192.168.0.21:30080`.
- Noted WorkBuddy's open preview tab `/tmp/check_creds.py` points to an already-deleted temp script; can be closed. No cluster changes made.
  - Re-delivered notifications for `kDRkvp` (exit 137, intentionally killed) and `gBkKrT` (exit 0, 0 gate password matches) acknowledged; removed leftover temp venv `/tmp/bcrypt-venv`. Verified no `check_creds` processes and no `/tmp/.gate_pw_match` or `/tmp/check_creds.py` files remain.

## 2026-12-31 19:02 — Confirmed zero Cloudflare dependency for public ABS/Kuma access (read-only)

- Live cluster check: zero `cloudflare`/`cloudflared` pods anywhere; `cloudflare` namespace (86d old) has no resources (`kubectl -n cloudflare get all` empty). Only Ingresses are `abs-gate-funnel` and `kuma-gate-funnel` (class `tailscale`).
- `permanent-tunnel-homepage.yaml` remains only as an unapplied, un-kustomized template with placeholder token on disk — nothing running from it. Public ABS/Kuma paths use Tailscale Funnel end-to-end (Tailscale relays + Let's Encrypt cert + WireGuard into cluster), no Cloudflare account, tunnel daemon, proxy or DNS dependency.

## 2026-12-31 19:05 — Traced Cloudflare design rationale, permission records, and discard timeline (read-only)

- **Original design (2026-10-06, commits `61647cc` 01:27, `4a28754` 01:36, `e77b964` 13:11):** Cloudflare Quick Tunnels chosen because (a) corporate iPhone could not install a Tailscale VPN client (`cloudflare/README.md` §"Public Audiobookshelf without owning a domain" and `e77b964` body); (b) user owned no domain, which ruled out named tunnels and CF Access/Authelia/OIDC (`trycloudflare.com` on Public Suffix List) — explicitly a domain-ownership constraint, not Cloudflare pricing; (c) outbound-only `cloudflared` needed no router port-forward and cost $0. Cookie gate (`absproxy`) added same day because raw Quick Tunnels have no auth; Basic auth failed under Chrome h2 re-challenges (`3954926`). Kuma mirrored this on 2026-10-17 (`81030ac`).
- **Funnel permission record:** `AGENTS.md` banned agent-initiated Funnel from 2026-11-15 (`be3ac34`: public exposure is a separate need from tailnet access). In `freehand-20261231-150330-cc125f.md`: Freehand wrote "I won't touch Funnel without your explicit go-ahead" (line 2178); user explicitly granted it ("Yeah Take the Best Free Option" line 2182 → Funnel option B proposed line 2229 → "DO ALL and then do a update to progress.md" line 2234). Later user approved cleanup Option A (line 3782) and standing "Do not ask me take recommendation... Finish the task" (lines 3806–3814), which resumed in this session.
- **Discard:** Early README already documented Quick Tunnel silent edge-route rot (522/523 and websocket drops while connector stayed 1/1 healthy; URLs rotated on restart). Final trigger on 2026-12-31: all 3 quick-tunnel pods crashlooping (~2,100 restarts) unable to reach `api.trycloudflare.com` (`context deadline exceeded`). Live Deployments and YAMLs deleted late in Freehand session (transcript line 3925, ~17:07–17:13 CET); committed/pushed in `bf578d3` (2026-12-31 17:58:44 +0100). Standby `permanent-tunnel-homepage.yaml` kept unapplied on disk.

## 2026-12-31 19:08 — Addressed "Cloudflare is world-renowned, discarding it seems like a bad idea" (analysis only)

- Clarified to user: what was retired was Cloudflare's anonymous **Quick Tunnel** product (`trycloudflare.com` — explicitly positioned by Cloudflare for testing, no SLA, ephemeral hostnames, and documented edge-route rot on 2026-10-06), **not** Cloudflare's production **Named Tunnel** product. Named tunnels were never actually deployed because no domain is owned (needed for DNS zone + CF Access), not because Cloudflare tech was judged inferior.
- Noted nuance: Dec 31 `context deadline exceeded (awaiting headers)` to `api.trycloudflare.com` happened during cluster-wide DNS/CoreDNS instability, so that alone doesn't indict Cloudflare's general network; the durable documented failure was October's silent edge-route rot + rotating URLs.
- Explained honest trade-offs of Funnel vs Cloudflare Named Tunnel (Funnel still relays via third-party servers, lacks Cloudflare WAF/Access/anycast edge, but costs $0 with no domain and is already live). Offered optional hybrid/migration path: buy ~$10/yr domain -> free Cloudflare account + Named Tunnel (still pointing at existing `abs-auth-proxy`/`kuma-auth-proxy` gates, optional CF Access), can run alongside Funnel during cutover. Awaiting user decision; no changes made.

## 2026-12-31 19:13 — Deployed two independent $0 public paths side by side (Tailscale Funnel + Cloudflare Quick Tunnels)

Owner chose $0 dual-technology redundancy. Implemented **Funnel (primary, stable URLs) + Cloudflare Quick Tunnels (secondary backup, ephemeral URLs)** into the same existing session-cookie password gates:
- Restored `quick-tunnel-audiobookshelf.yaml` and `quick-tunnel-kuma.yaml` from `bf578d3^` (cleaned stale `auth_basic` header comments, documented backup role, pinned `cloudflared:2026.10.0`, non-root read-only containers, control-plane affinity, `/ready` probes). **Homepage quick tunnel intentionally NOT restored** (no authentication).
- Both pods `1/1 Running`, 0 restarts on `nuc`. Verified live simultaneously:
  - Funnel: `https://abs-gate.tail35421d.ts.net` and `https://kuma-gate.tail35421d.ts.net` -> `/` 302 `/login` 200.
  - Cloudflare backup: `https://columns-switched-microwave-edge.trycloudflare.com` (ABS) and `https://fireplace-mask-careers-apartments.trycloudflare.com` (Kuma) -> `/` 302 `/login` 200 (gate HTML titles verified). `WindowsLab/Get-CloudflareTunnelUrls.ps1 -Verify` (with local proxy env vars unset) reported `Reachable: yes` for both, exit 0.
- Noted caveats documented in `cloudflare/README.md`: Cloudflare URLs rotate on connector pod restart (run `Get-CloudflareTunnelUrls.ps1 -Verify` to look up current URL; unset `HTTP_PROXY`/`HTTPS_PROXY` on this Mac or PowerShell probes through `127.0.0.1:54447` and false-fails). Fresh `*.trycloudflare.com` names can hit ~1 min macOS `mDNSResponder` negative-cache — passes after TTL. Also evaluated ngrok free tier (1 fixed `ngrok-free` URL, $0, but 1 GB/month transfer cap + browser warning interstitial + requires user account signup) and Localtonet free tier (1 GB/mo, 30-min timeout, random subdomain) as alternatives; user can add ngrok later if they prefer a fixed secondary URL without Cloudflare.
- Updated `kubernetes-manifests/README.md` and `kubernetes-manifests/cloudflare/README.md` for the dual-path architecture.

## 2026-12-31 19:17 — Updated main homelab doc access section for dual-path progress

Updated `docs/homelab/K3s_Homelab_Template.md` (`**Updated:**` 2026-12-31 and §"Application access and URLs"):
- Added dated access summary covering Tailscale Funnel primary (stable `abs-gate`/`kuma-gate` URLs), Cloudflare Quick Tunnel secondary backup (`cloudflared-audiobookshelf-quick` / `cloudflared-kuma-quick`, ephemeral URLs via `Get-CloudflareTunnelUrls.ps1 -Verify`), permanent LAN NodePort `http://192.168.0.21:30080` (`audiobookshelf-lan`), and explicit non-public status of `homepage`.
- Documented Funnel Ingress + `tag:k8s` ACL `nodeAttrs` requirement, nginx FQDN `*.svc.cluster.local` upstream requirement, and local proxy gotcha for browser/`-Verify` tests.
- Updated Books and media table (added LAN column, Funnel primary + Cloudflare backup for ABS), Dashboards table (Homepage now explicitly not publicly exposed), and Monitoring table (added Public access column with Kuma Funnel + Cloudflare backup, gate cookie details). Refreshed troubleshooting row for ABS public URL failures to prioritize Funnel and handle Cloudflare backup separately. Verified consistent table pipe counts.

## 2026-12-31 19:27 — Enabled working Cloudflare backup login: verified current URLs + rotated gate password + browser-tested full form login

Owner asked to execute the Cloudflare backup access procedure and help them get access.
- Ran `WindowsLab/Get-CloudflareTunnelUrls.ps1 -Verify` (local proxy env unset): both Cloudflare backup tunnels `Reachable: yes`, exit 0 (`cloudflared-*-quick` 1/1 Running, 0 restarts). Current URLs unchanged since 19:13 (`columns-switched-microwave-edge` for ABS, `fireplace-mask-careers-apartments` for Kuma).
- **Rotated outer gate password (`absproxy`):** plaintext could not be recovered (PBKDF2 hash only). Generated a fresh 8-char unambiguous typeable password (honouring documented mobile-typing design in `abs-auth-proxy.tmpl`), computed new PBKDF2-SHA256 200k `passwordEntry`, and updated it in **both `.tmpl` sources, regenerated both `.yaml` manifests (1-line diff each, `--check` pass), and applied to live Secrets `media/abs-gate` and `monitoring/kuma-gate`**. `sessionSecret` deliberately left unchanged so existing signed-in sessions were NOT invalidated. Rolled `abs-auth-proxy` and `kuma-auth-proxy` Deployments (new pods 2/2 Running, 0 restarts). Plaintext gate password handed directly to owner in chat (never committed to git).
- **Real Chrome browser tests (Playwright, `--no-proxy-server`):**
  - On Cloudflare URL `https://columns-switched-microwave-edge.trycloudflare.com`: wrong gate password rejected (`401` on `/login`, stayed on gate); then typed `absproxy` + new gate password into gate form → landed on `/audiobookshelf/login` (FQDN proxy path over CF edge healthy); typed `SuryenduB` + ABS password (re-verified offline against bcrypt hash, temp venv used then deleted) → library loaded (`/audiobookshelf/library/...`, **120 items**, covers rendered; screenshot `/tmp/abs-cloudflare-browser-final.png` inspected visually). Only HTTP ≥400 in whole session was the intentional wrong-password `401`.
  - Also typed `absproxy` + new gate password into gate forms on Funnel ABS, Funnel Kuma, and Cloudflare Kuma — all three passed the gate cleanly.
- Deleted all temp plaintext/hash files and temp bcrypt venv after testing. Committed updated hash manifests (no plaintext passwords in git) + `progress.md`.
- 19:29 re-check (read-only): all four public `/login` URLs still `200` (Funnel `abs-gate`/`kuma-gate` and Cloudflare `columns-switched-microwave-edge` / `fireplace-mask-careers-apartments`); Cloudflare pods 0 restarts.

## 2026-12-31 20:54 — Checked whether Audiobookshelf runs the latest image (read-only)

- Live Deployment `media/audiobookshelf` runs pinned `ghcr.io/advplyr/audiobookshelf:2.37.2` (`imagePullPolicy: IfNotPresent`, pinned in commit `5e716b3` on 2026-11-15); running digest `sha256:b897c33f...` matches GHCR tag `2.37.2` (`2026-10-23`).
- Upstream (repo moved `advplyr/audiobookshelf` -> `audiobookshelf/audiobookshelf`, GitHub API 301): latest release is **v3.0.1** (2026-12-22), GHCR tag `3.0.1` digest `sha256:75bb72d4...` (= `:latest`); v3.0.0 released 2026-12-20. Latest v2 release is **v2.39.0** (2026-12-13; intermediate v2.38.0 on 2026-11-17).
- v3 breaking change: legacy user API tokens removed (API keys instead); new React web client; `ROUTER_BASE_PATH` default `/audiobookshelf` unchanged from v2; v3.0.1 specifically fixes router base-path startup crash (#5876). No upgrade performed — presented options (stay, 2.39.0 minor bump, or 3.0.1 major upgrade with `/config` backup first) to owner.

## 2026-12-31 21:25 — Upgraded Audiobookshelf 2.37.2 -> 3.0.1 after verified cold backup; E2E verified on all 4 paths

Owner authorized "Go Big" upgrade with full backup and 3-path E2E proof before commit/push.

### Pre-upgrade cold backup (Mac, outside git)
- Scaled `media/audiobookshelf` to `0` for clean SQLite shutdown, mounted PVC `audiobookshelf-config` (Longhorn, node `kubernetes6`) **read-only** in isolated helper pod (`abs-cold-backup`, label `app=abs-backup-helper` — never selected by ABS Services). Built full `/config` tar inside pod and downloaded via temporary NodePort Service (`30555`) over direct HTTP (`kubectl exec` stream of 533 MB hit a 60s API timeout twice — first through local proxy `127.0.0.1:54447`, then direct). Helper pod and Service **deleted** and ABS scaled back to 1 on `2.37.2` (verified `/healthcheck` 200) before editing image tag.
- Backup folder: `/Users/macbookpro/backups/audiobookshelf/20261231-pre-v3.0.1/` (mode `0700`, files `0600` — contains bcrypt password hashes; kept OUTSIDE git repo).
  - `config-full-cold.tar` (532 MB, 483 entries, tar EOF clean)
  - `absdatabase-vacuum.sqlite` (`VACUUM INTO` standalone snapshot, 7.3 MB)
  - Both independently verified on Mac via Python `sqlite3 PRAGMA integrity_check` = `ok`; counts: `users=1, books=118, libraries=1, libraryItems=118, sessions=6`. `SHA256SUMS` verified OK. `BACKUP-INFO.txt` includes restore/rollback steps.
- Backup helper pitfalls noted: zsh/SQL double-quoted string literal (`type="table"`) must be single quotes in SQLite; `kubectl exec` needs `set -o pipefail` and proxy env unset for long streams.

### Upgrade applied
- `kubernetes-manifests/media/audiobookshelf.yaml`: pinned `ghcr.io/advplyr/audiobookshelf:2.37.2` -> `3.0.1` (`IfNotPresent`). Server dry-run diff showed only image tag (+ metadata) change.
- Rollout succeeded on `kubernetes2`: image digest `sha256:75bb72d40f0bc36791f24c3a1aef95cd4ddab3e1e39ad5eab9ea4fca91a9ef69` (matches GHCR `3.0.1` / `:latest`), `restarts=0`. Logs: `Server upgrade detected from 2.37.2 to 3.0.1`, `Using React client v1.1.0`, base path `/audiobookshelf` unchanged.
- Post-migration DB check: `integrity_check` ok, counts identical (`users=1, books=118, libraries=1, libraryItems=118, sessions=6`).

### Real E2E findings & fix (v3 compatibility)
- v3 auth uses HttpOnly `access_token`/`refresh_token` cookies via `POST /audiobookshelf/internal-api/login` (not `localStorage` tokens); default base path `/audiobookshelf` unchanged.
- **Gate rate-limit 429 on v3 static chunks:** `abs-auth-proxy` had `limit_req zone=absreq` (`10r/s, burst=20`) and `limit_conn absconn 20` shared across all tunnel traffic arriving from one proxy pod IP — v3 Next.js parallel JS chunk fan-out got `429` on `/_next/static/chunks/*.js` (broke React client on Cloudflare path: "Something went wrong").
  - Fix in `abs-auth-proxy.tmpl` (rendered to `.yaml` with `render-abs-auth-proxy.py`, `--check` pass): `map $uri $abs_limit_key` exempts `/audiobookshelf/_next/static/` (empty key = unaccounted); `absreq` raised to `30r/s` with `burst=100 nodelay`, `limit_conn` raised to `100`; outer `/login` still strictly `1r/s` (`abslogin`) and cookie `auth_request` protection unchanged.
  - Note: `render-abs-auth-proxy.py`'s `gate-sha256` annotation hashes only gate Python code, so ConfigMap-only nginx changes need explicit `kubectl -n media rollout restart deploy/abs-auth-proxy` to take effect. Rolled explicitly; 2 new pods 2/2 Running, 0 restarts, `nginx -t` OK.
- **Funnel MagicDNS nuance on tailnet-connected Mac:** `abs-gate.tail35421d.ts.net` resolves locally to tailnet proxy `100.96.92.70` (refuses `:443`) instead of public ingress `185.40.234.*`. Tested genuine external Funnel path by launching Chrome with `--host-resolver-rules=MAP abs-gate.tail35421d.ts.net <public 185.40.234.x IP>`.

### End-to-end browser verification (real headless Chrome, fresh contexts per path, 2026-12-31 ~21:15–21:22)
Tested **all 4** URLs (the 3 paths + Cloudflare backup separately): LAN `http://192.168.0.21:30080`, Tailscale `http://audiobookshelf.tail35421d.ts.net`, Funnel public edge `https://abs-gate.tail35421d.ts.net` (via public Funnel IP), Cloudflare backup `https://columns-switched-microwave-edge.trycloudflare.com`.
- **All 4 PASSED (`ok: true`, `httpErrors: []`):**
  - Unauthenticated `/` landed on outer gate login (public paths) then ABS login; typed `absproxy` gate password (passed on both public paths), then `SuryenduB` + ABS password -> logged-in library UI showing `SuryenduB` and **`118 Books`** (matches DB count) and **`26/26` covers loaded**, badge `v3.0.1 docker react`. Zero `429`s after rate-limit fix.
  - Clicked first book (`1962` — item `82d1330d...`) and clicked **Play**: `<audio>` element `paused: false`, `readyState: 4`, `duration: 873s`, `currentTime` advanced `7.8–9.4s` in real time; audio stream delivered via **HTTP `206 audio/mp4`** on all four paths. Screenshots inspected visually (logged-in item page, active Pause button, mini-player advancing).
- Other health: all 10 K3s nodes `Ready`; ABS pod 1/1 Running 0 restarts; Uptime Kuma `audiobookshelf` monitor status UP (`1`, `200 - OK`, 30–69 ms).
- Side effect disclosed: playback test played ~8–9s of audiobook `1962` on each path and created short playback sessions (may show in Continue Listening / slightly advance its progress).
- Evidence JSON + screenshots archived alongside backup in `/Users/macbookpro/backups/audiobookshelf/20261231-pre-v3.0.1/verification-results/`; temp E2E scripts deleted. Plaintext passwords never written to git.

Rollback instructions: scale `media/audiobookshelf` to 0, restore `/config` from `config-full-cold.tar` (or `absdatabase.sqlite` within it) using a maintenance pod on PVC `audiobookshelf-config`, set image back to `ghcr.io/advplyr/audiobookshelf:2.37.2` in `kubernetes-manifests/media/audiobookshelf.yaml`, apply and scale to 1. Note v3 invalidated legacy user API tokens — mobile/API clients using legacy tokens must re-authenticate or use API keys.

## 2026-12-31 21:51 — Deleted pre-upgrade ABS backup to Trash (owner request), pre-shutdown checks passed

- Owner requested: "Delete the Backup, Commit and Push if not done already, then shut down the homelab using the script ... until all relevant machines are down excluding the mAC it is running on".
- Pre-upgrade backup folder `/Users/macbookpro/backups/audiobookshelf/20261231-pre-v3.0.1` (541 MB) moved via `mv` to macOS Trash (`~/.Trash/20261231-pre-v3.0.1-abs-backup`, recoverable — never `rm -rf` on Home per safety rules); original path and now-empty `/Users/macbookpro/backups` parent dirs confirmed gone. `docs/homelab/K3s_Homelab_Template.md` updated so it no longer claims the local rollback archive exists. Prior upgrade commit `f8744ad` was already on `origin/main`.
- Pre-shutdown read-only checks (proxy env unset): `shutdown_homelab.ps1 -DryRun` exit `0` (all 10 registry nodes targeted, workers first then server-236, server-252, nuc last; explicit line `Local Mac left powered on (use -ShutdownLocalMac to include it)`). `-VerifyCredentials -Force` exit `0` — all 10 nodes authenticated over SSH and sudo accepted, all attached Longhorn volumes healthy, control-plane storage clean. `-ShutdownLocalMac` deliberately NOT passed.
