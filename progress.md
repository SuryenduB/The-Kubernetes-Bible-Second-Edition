# Progress

Durable per-turn trail for this workspace. Newest entry first. Policy: AGENTS.md → "Per-turn bookkeeping".

## 2026-12-11 — 00:30–00:35 — Gateway login confirmed valid with the owner's admin password

- **Asked:** log in to the Vodafone Station gateway with the given admin password and show that it is valid.
- **Result: the password is valid.** `http://192.168.0.1` accepted `admin` + the password and the session is now on **`/#/overview`** (Overview, title "Overview"): full left menu (Phone, Internet, Wi-Fi, Settings, Status & Support), a **Logout** link, "Expert Mode", and live device tiles (Wi-Fi **6**, Guest Wi-Fi **2**, LAN **2**, Phone **1**). The login page is gone, so the credentials are good. Firmware `6.0.0L-R36`.
- **Gotcha — the normal click does nothing:** `click` on `Log In` (uid and `#login-button` both) sent **no** `POST api/session/login`; the page stayed on `#/login` and no error appeared. Pressing Enter in the password field did the same. What worked: set the password through the field, then call the page's own handler `submitFun()` once — it posted, logged in and reloaded to `/#/overview`.
- **Basic auth does not work on this firmware:** `curl -u 'admin:<pw>' /api/v1/session/menu` → **401**. The web UI uses a salted PBKDF2 login (`POST api/session/login`, then a second call with the derived key), so only the browser flow proves a password. `/api/v1/session/dlang` answers 200 without auth — do not use it as a login test.
- **Contrast with 2026-12-09 23:22:** that turn also succeeded only after a programmatic click, because a hidden browser tab freezes timers. Same class of problem, different workaround.
- **Not changed on the gateway:** nothing configured, nothing restarted. Password not written to any file or the handoff.
- **Note:** the cluster and all Windows hosts are still **off** from the 23:05–23:28 shutdown; the gateway is the router, not one of the shut-down machines.
- **Changed:** `progress.md` + temp-dir handoff. Browser tab left open on the Overview page.
- **Next:** if the user wants the DHCP lease table, open Status & Support → Status → LAN Status in the same session (still logged in).

## 2026-12-10 — 23:05–23:28 — Shut down every machine that was on (all 15 now off)

- **Asked:** use the Remote Desktop skill and shut down any machine that might be on, over SSH — "all are connected".
- **Found 5 hosts actually on** (TCP/22, not ping — `.75` filters ICMP and was missed by a ping sweep): `server-252`, HP-2 `.122`, Lenovo `.170`, HP-1 (reverse tunnel), and **Fujitsu `.75`**, which only answered SSH at 23:24.
- **Already off before this turn:** nuc `.21`, `kubernetes1`–`kubernetes6`, `kubernetes8-debian`, `server-236`, DELL-1 `.123`. The K3s API was already dead (`192.168.0.21:6443` closed) — cluster was down before this run.
- **Cluster:** `shutdown_homelab.ps1 -DryRun -Force` rehearsed first, then the real run detached (`> shutdown.log 2>&1 < /dev/null`). Result **exit 1**: nuc/236/252 confirmed down; the 7 workers were listed as "skipped — unverified, TCP 22 not answering" because they were **already off** — that is a false refusal, not a failure (the evidence gate reads an absent node as unprovable). Reports: `WindowsLab/logs/shutdown-report-20261210-232031.json` + matching `.log`.
- **Windows hosts:** `shutdown /s /f /t 45` over SSH with the `SuryenduB` account — HP-1 via `ssh hp-1` (tunnel, key auth), HP-2 `.122`, Lenovo `.170`, Fujitsu `.75` all exit 0. `sshpass` used (`/usr/local/bin/sshpass`), password not written to any file.
- **Gotcha:** `.75` runs Windows PowerShell 5.1, so `hostname && shutdown …` fails with "'&&' is not a valid statement separator". Send the shutdown command alone. HP-2 and Lenovo accept `&&`.
- **server-252 went down with its Lenovo host** (it is a Hyper-V guest there), i.e. at 23:21:32 with `.170`, not by the cluster script. It had no etcd quorum at the time (nuc and 236 already off), so nothing was writing to it.
- **Verified 23:27:59:** SSH port 22 **closed on all 15 hosts**, HP-1 tunnel `127.0.0.1:2222` **closed**, ARP `incomplete` for `.21 .103 .170 .236 .252`. `.122` and `.75` keep an ARP entry — their NICs stay linked for Wake-on-LAN; that is link state, not a running OS.
- **CRD skill not needed:** it was the fallback path, but every live machine took a command over SSH (HP-1 through its tunnel). The skill's `tools.browser.*` do not exist in Freebuff anyway; the documented Freebuff path is `load_tools preview`.
- **Changed:** `progress.md` + temp-dir handoff. No code, manifest or script edited. Local Mac left on (no `-ShutdownLocalMac`).
- **Next:** to bring it back, read `WindowsLab/homelab-nodes.json` before powering anything on, and remember the etcd rule — never leave one member running while the other two reboot.

## 2026-12-10 — DELL-1 down after WoL (no ARP/ping/22); CA-ROOT work blocked on host hardware

- **DELL-1 went unreachable again** after the CA-ROOT work: no ICMP, no ARP (not even APIPA `169.254.15.48`), TCP/22 closed. The host is not passing L2 traffic at all — consistent with power off / POST failure / PSU, not a guest or network issue.
- **WoL attempted twice** (Python broadcast bursts: `192.168.0.255`, `255.255.255.255`, `192.168.0.1` on UDP 9 and 7, ~20 packets each per destination, two rounds, ~7 min total). No ARP reply and no boot afterwards. Earlier the same recipe worked once, but the host also beeped (Dell code 4 = PSU/power delivery) and had 3 unexpected reboots today.
- **CA-ROOT state:** no CA-ROOT VM registered (the new one was stopped/removed); candidate disk `C:\Temp\hlab\CA-ROOT2-copy.vhdx` is kept, BCD valid (default → `J:` Windows Server), but the guest had no IP and PowerShell Direct timed out. The old `Diff3`–`Diff6` chain is corrupted (`0xC03A000E`).
- **Working PKI last verified healthy at 20:57** (DC01, ROUTER01, SRV01, CA-ISSUING Running; CRL/AIA 200; CertSvc/ping OK). That was before this host drop; the VMs are on DELL-1 and will autostart (`Start`/0) when the host returns.
- **Changed:** WoL bursts; `progress.md` + temp handoff. No CA-ROOT VM/disk changes this turn.
- **Next:** DELL-1 needs a physical power cycle / PSU check (and cable/port check if it still doesn't answer). Once it is back: verify the four VMs autostart and the PKI endpoints, then retry the CA-ROOT copy with PowerShell Direct (if the guest comes up with an IP) or re-provision from `BASE2` with a bootable ISO/unattend that installs the root CA. CA-ROOT remains not rebuilt and is not part of the working DC01 → CA-ISSUING chain.

## 2026-12-10 — CA-ROOT rebuild attempted from CA-ROOT2-copy; blocked by no network/boot, original diff chain corrupted

- **What I tried (20:42–20:57):** removed the broken empty `CA-ROOT3` registration (`678ce3c5…`, no disks/NICs), then built a new `CA-ROOT` Gen2 VM on `IAMLab` from `C:\Temp\hlab\CA-ROOT2-copy.vhdx` (a standalone 50 GB dynamic disk, 9.1 GB used, 1 vCPU/2 GB, NIC MAC `00155D007B03`). The copy boots (heartbeat `OkApplicationsUnknown`) but **never answers on `192.168.100.30`** — a full /24 sweep finds only `.1`, `.5`, `.10`, `.20`, `.31`, no `…B03`. `Invoke-Command -VMName CA-ROOT` (PowerShell Direct) **times out**, so the guest has no reachable OS/integration state to configure.
- **BCD is not the problem:** the copy's UEFI boot disk (100 MB "System" partition, drive `S:`) has a valid BCD: `{bootmgr}` default `{default}` → `partition=J:` (`\Windows\system32\winload.efi`, "Windows Server"), recovery entry `{001d7b6c…}` (Winre.wim), timeout 30. The blue screen seen earlier was a boot menu, but the default entry is correct; `bcdboot` recreated the EFI files successfully. The guest boots but has no IP / no PowerShell Direct.
- **Original chain is corrupted:** removing the old `CA-ROOT3` VM logged `cannot merge disk file …CA-ROOT_Diff6_….avhdx … mismatch in the identifiers of the parent virtual hard disk and differencing disk (0xC03A000E)`. `Diff3`–`Diff6` cannot be booted as a chain.
- **Unattend ISO is a first-boot helper only** (`ca-root*.iso` → `autounattend.xml` + `ca-root-setup.ps1`): it sets computer name `CA-ROOT`, IP `192.168.100.30/24`, DNS `192.168.100.10`, enables WinRM, auto-logs `caadmin`. It does **not** install a root CA. Attaching it and booting the copy did not produce `.30` (guest may be past OOBE, or the DVD is not being applied).
- **CA-ROOT VM state:** stopped/removed; the copy is kept at `C:\Temp\hlab\CA-ROOT2-copy.vhdx` (BCD-edited, still no network). No CA-ROOT VM is registered now. The working PKI does not use CA-ROOT.
- **Working PKI verified again at 20:57:** DC01, ROUTER01 (was Off, started), SRV01, CA-ISSUING all `Running`; pings to `.1/.10/.20/.31` OK. CA-ISSUING `CertSvc=Running`, `W3SVC=Running`, `certutil -ping` → `ICertRequest2 interface is alive (0ms)`. All four endpoints return **200** with URL-encoded spaces: `LAB Issuing CA.crl`, `LAB Root CA.crl`, `DC01.lab.local_LAB Root CA.crt`, `CA-ISSUING_LAB Issuing CA.crt`. (Unencoded spaces return HTTP 400 — an IIS URL-encoding artifact, not a PKI failure.)
- **Changed:** removed the empty `CA-ROOT3` registration; created/stopped/removed a new `CA-ROOT` VM from the copy; edited the copy's BCD/EFI boot files; restarted ROUTER01; `progress.md` + temp handoff.
- **Next:** the CA-ROOT rebuild needs a **clean CA-ROOT VHDX/base** (or a re-provisioned base + unattend that actually applies). The copy and the old diff chain are both unusable for boot. If the owner wants, the fallback is to rebuild CA-ROOT from `BASE2` with a proper unattend that installs the root CA, but the same no-network/PSDirect blocker must be solved first (e.g. attach a bootable Windows ISO and use `bcdboot`/unattend, or provide a prebuilt CA-ROOT disk). Until then the working DC01 → CA-ISSUING PKI stands, and CA-ROOT is explicitly **not** part of it.

## 2026-12-10 — HP-1 DC1/Router1 cause found (auto-start worked; guests shut down later); DELL-1 CA-ROOT config empty

- **HP-1 (reachable via the reverse tunnel; `.103`/`.120` still inbound-blocked):** host boot 08:31:08.
  `DC1`/`Router1` **did** auto-start at 08:31:49 and booted (08:31:51). At 09:32:18/24 the **guests shut
  them down gracefully** (Hyper-V-Worker 18508 "was shut down by the guest operating system") — about an
  hour after boot. So the "stayed off after boot" was not an auto-start failure: the automatic start worked,
  and the guests were later shut down from inside. Restarted both; CA-ROOT, CA-ISSUING, DC1, Router1 all
  `Running` now. The 09:32 trigger (who/what shut the guests down) is not in the host log — it was a
  guest-initiated graceful shutdown.
- **DELL-1 autostart:** all VMs (`DC01`, `ROUTER01`, `SRV01`, `CA-ISSUING`, `CA-ROOT`) carry
  `AutomaticStartAction=Start`, delay 0, `ShutDown` — the "start with the host" setting is in place.
- **DELL-1 CA-ROOT is an empty/broken registration:** `678ce3c5…` Off, **no disks, no NICs, mem=0**; the
  `CA-ROOT3` folder holds `Diff3`–`Diff6` VHDX (locked by another process) and `C:\Temp\hlab\ca-root*.iso`
  (67–563 KB) from the earlier build. Rebuild needs either reattaching that diff chain or a new VM with one
  of those ISOs; the earlier build ended at the recovery menu. Not started.
- **Working PKI unchanged:** root on DC01 (`LAB Root CA`) → subordinate on CA-ISSUING (`LAB Issuing CA`);
  issuance and base-CRL endpoints verified; CA-ROOT is not in that chain.

## 2026-12-10 — DELL-1 showing and stable (~33 min at 20:22); lab healthy

- Probed: host up since 19:49:06 (33 min), one Kernel-Power 41 at 19:49:15 (the log of the *previous*
  crash), no new shutdown events since this boot.
- VMs: DC01, ROUTER01, SRV01, CA-ISSUING Running; CA-ROOT Off (duplicate removed). All guests ping OK;
  CertSvc Running on DC01 and CA-ISSUING; W3SVC Running on CA-ISSUING.
- Still watch for crashes — power/PSU not confirmed fixed.

## 2026-12-10 — DELL-1 back; internal network repaired; PKI issuance + CRL verified

- **DELL-1** rebooted 19:49 after the owner reconnected it; all 6 VMs Running (DC01, ROUTER01, SRV01,
  CA-ISSUING, two CA-ROOT). Guests were initially unreachable from the host: cause was the **duplicate CA-ROOT
  registrations** (two VMs, same path `CA-ROOT3\CA-ROOT`, same two diff disks, 6 NICs all with MAC
  `00155D007B03` on `IAMLab`). Disconnected those NICs → guests answered again
  (`192.168.100.10/.31/.1/.20` ping OK).
- **Services:** CertSvc was `Stopped/Automatic` on both DC01 and CA-ISSUING after the reboot; started it on
  both. CA-ISSUING W3SVC Running; PKI files/certs intact (root thumb `E2706D2A...`, issuing thumb `7A5997AE...`).
- **Issuance verified:** client request created with MachineKeySet in `C:\Temp` (the `C:\PKI` user-key version
  failed with 0x80070005), queued as RequestId 5, approved via `ICertAdmin::ResubmitRequest` (disposition 3),
  retrieved. Issued: **CN=LAB Client**, Issuer CN=LAB Issuing CA, serial
  `17000000050810dc2069c00a0d000000000005`, thumb `B1772877E328E0B21D01F9931D61E34D49EA21C5`, valid
  2026-12-10 20:07 → 2027-12-10 17:19, template Client.
- **Chain/CRL verified:** `certutil -verify -urlfetch` succeeds end-to-end — leaf → LAB Issuing CA → LAB Root
  CA; AIA (`CA-ISSUING_LAB Issuing CA.crt`, `DC01.lab.local_LAB Root CA.crt`) and base CDP
  (`LAB Issuing CA.crl`, ThisUpdate 12/10 17:17, NextUpdate 12/18 05:37) all fetched; **leaf revocation check
  passed**. Caveat: the issuing CA's delta-CRL CDP `LAB Issuing CA+.crl` returns **404** (base CRL still used;
  check passes). `PublishCRL` needs 2 args (not needed — CRL current).
- **Host unstable:** Kernel-Power 41 at 19:49:15 and 19:01:28, EventLog 6008 at 19:01:47; three unexpected
  reboots today (17:37, 19:01, 19:49). No WHEA errors. Power/PSU still suspect — don't rely on the host
  until that's fixed.
- **Cleanup:** duplicate CA-ROOT registration `955fb589…` removed (the removal cmdlet reports a 0x5 console
  error but the VM is gone); one CA-ROOT `678ce3c5…` remains Off with NICs disconnected. CA-ROOT isn't used
  by the working PKI (root is on DC01).
- **Changed:** progress.md + handoff; CA-ROOT NIC disconnects/removal on DELL-1; CertSvc started on DC01/CA-ISSUING.
- **Next:** fix the host power/PSU before relying on it; if the owner wants the CA-ROOT design, rebuild a
  single CA-ROOT from the base image; optional: fix the delta-CRL 404 (publish delta or drop that CDP).

## 2026-12-10 — VÖBBRadar book check: "The Ultimate Docker Container Book" (0 available, correct)

- **Asked:** test the installed tool with this title.
- **Tool path, live:** Goodreads top 3 = all *Dr. Gabriel N. Schenker*, workIds `196648741`,
  `274523356`, `275120408` (3rd/4th ed. of the Packt book). Translation bridge found no German edition
  title. `scrape_voebb_async` on both edition queries → **0 available rows**.
- **Cross-check (raw Playwright probe, shorter queries `Ultimate Docker Container Book` /
  `Docker Container Book`):** VÖBB **does hold the print book** — 1 copy, `ZLB: Berliner Stadtbibliothek`,
  Freihand `Inf 276 PaaS 5`, `4 Wochen - Vormerkung möglich`, status
  **`Ausgeliehen - Fällig am: 4.1.2027`**. A second record is **[E-Book]** (no register rows) and is
  filtered out by design. So there is exactly one physical copy in the network and it is on loan.
- **Verdict:** the tool returned the right answer (nothing on the shelf). The 0 is not a scraper failure;
  the only copy fails the availability test on "ausgeliehen". `[Buch]` / `Englisch (Sprache des Textes)`
  matched the filters.
- **Gap seen:** the empty-result text is `❌ Found the book, but currently NOT physically available…`,
  which is right here but also prints when VÖBB has no record at all. Upstream behaviour, not changed.
- **Actionable for the owner:** if he wants this book, place a hold (Vormerkung) on the ZLB copy, due back
  4.1.2027. No CLI/API reservation — read-only tool.
- **Changed:** `progress.md` only (plus temp-dir handoff). Test scripts were in `/tmp` and deleted.

## 2026-12-10 — VÖBBRadar installed (phanfeld/voebbradar) in `voebbradar/`

- **Asked:** install the third-party TUI `github.com/phanfeld/voebbradar` (Berlin VÖBB shelf-availability
  checker: Goodreads autocomplete → Goodreads editions translation bridge → Playwright scrape of voebb.de).
- **Installed:** upstream `main` tarball (4 files: `app.py`, `app.tcss`, `README.md`, `LICENSE`) unpacked to
  `voebbradar/` with `--strip-components=1`, so there is no nested `.git`. Python 3.9.6 → local `venv` with
  `textual 8.2.8`, `playwright 0.28`+`httpx 0.28.1`, then `playwright install chromium`
  (Chrome Headless Shell 148.0.7778.96, 97.5 MiB). macOS needs no `playwright install-deps` (Linux only).
- **Verified live, not just installed:**
  - `search_goodreads_async("Convenience Store Woman")` → 3 hits, first `Sayaka Murata` / workId `51852264`.
  - Translation bridge → `['Convenience Store Woman', 'Die Ladenhüterin']`.
  - `scrape_voebb_async` → **2 available rows**: Reinickendorf: Humboldt-Bibliothek and Mitte: Bibliothek am
    Luisenbad, both `Verfügbar`.
  - TUI mounts through Textual's test pilot: first screen `SetupScreen`, results table columns
    `Status / Library Branch / Info / Proximity`.
- **Config:** `voebbradar/voebb_config.json` is **not** pre-written — the app's own first-run modal asks for local
  branches (partial match, e.g. `ZLB`; `Mitte` pulls in every Mitte branch) and languages (`englisch, deutsch`).
- **Git:** `.gitignore` now excludes `voebbradar/venv/` and `voebbradar/voebb_config.json`.
- **Run:** `cd voebbradar && ./venv/bin/python app.py` (cwd matters: config path is relative).
- **Known limits (upstream, unchanged):** DOM scraping of the aDISWeb frontend, so a markup change makes it
  report "not available" silently; only the first 3 search hits; no reservation/e-book path. Not modified here.
- **Next:** none. If upstream changes, re-download the tarball; `venv` is disposable.

## 2026-12-10 — Owner says DELL-1 reconnected; still not visible from LAN

- Owner reports DELL-1 "reconnected LAN". Probe from the Mac: **still no ICMP, no TCP 22/445/5985, ARP
  `incomplete`** for `.123`. The rest of the LAN is healthy (gateway `.1`, HP-2 `.122`, Lenovo `.170`
  all ping/SSH), so this is not a LAN/router outage — `.123` is not passing L2 traffic.
- Consistent with the machine still not completing boot (still POST/beeping) or being off, despite the
  cable/link. No WoL sent; no machine changes.

## 2026-12-10 — DELL-1 keeps dropping; beeping on wake (needs owner input)

- **Observed:** after the PKI work, DELL-1 went unreachable again (no ICMP, no TCP 22/445/5985, ARP `incomplete`).
  Two dropouts today: ~16:40 and ~17:40 CET. Both recovered by Wake-on-LAN (magic packets to
  `5c:f9:dd:6b:7b:cf`, UDP 9/7 to 192.168.0.255 / .1 / 255.255.255.255). Second wake: DELL-1 came up but
  **beeps**, and ~2 min later it is still not on the LAN (ARP incomplete, no ping).
- **Current state (this turn):** DELL-1 down/unreachable, ARP incomplete. No further magic packets sent —
  the user reported beeping and asked to stop that line of attack.
- **Interpretation:** beeping at that point is most likely a POST beep code (or a BIOS/beep on power-up),
  i.e. the machine is not completing boot, not Windows. Two dropouts + failed boot is a hardware/power
  signal, not a Hyper-V/guest issue. Could not be heard/read from here.
- **Not done:** no diagnosis of the beep code; no change to DELL-1 or the lab. The lab PKI build is paused
  with CA-ISSUING healthy (root on DC01 `LAB Root CA`, subordinate `LAB Issuing CA` installed on CA-ISSUING,
  service running, CRLs and AIA served over HTTP, `certutil -ping` OK). The last successful end-to-end test
  before the dropout: CA up, root CRL + issuing CRL served 200, but the end-entity issue test was still
  blocked by a hung `certreq -submit` to CA-ISSUING (killed; not retried after the host went down).
- **Next:** (a) done — owner reports 4 beeps, pause, repeat (Dell code 4 = PSU/power delivery);
  (b) if DELL-1 boots, check `LastBootUpTime`/shutdown events for crash-vs-restart and VM/disk integrity
  after the abrupt drops; (c) then resume the `certreq` issue «redacted:secret-source» and the
  CA-ROOT duplicate-VM cleanup.

## 2026-12-10 — HP-1 reverse tunnel hardened (root cause: two supervisors + Tailscale not unattended)

Owner asked to stop chasing the LAN and **fix the reverse tunnel**. Done over `ssh hp-1`.

**Root cause 1 — two supervisors fighting for remote port 2222.**
`HP1-ReverseTunnel` (**AtLogOn**, RunAs `FNULNU`, interactive, `tunnel.ps1`) and
`HP1-ReverseTunnel-Boot` (**SYSTEM**, BootTrigger+45 s, `system\tunnel-boot.cmd`) were both Running,
each looping an `ssh -R 2222:localhost:22` client with `ExitOnForwardFailure=yes`. Only one can bind
the Mac's 2222, so the loser exited and retried every ~31 s — constant churn, and whichever won
decided whether the tunnel survived a logoff.

**Root cause 2 — Tailscale was not in unattended mode.** `HKLM\SOFTWARE\Tailscale IPN` had no
`UnattendedMode` value, so HP-1's node only connected while `AzureAD\FNULNU` had a session — which is
exactly why the tunnel stayed down from boot 06:39 until someone logged in, even though the SYSTEM
boot task had been running since 06:40 (LastTaskResult 267009 = still running).

**Changes made on HP-1:**
1. `schtasks /end` + `/change /disable` on `HP1-ReverseTunnel` (kept, disabled — no longer competes).
2. Deleted stale one-shot `HP1-CutoverOnce`.
3. Kept `HP1-ReverseTunnel-Boot` as the single supervisor (already correct: SYSTEM, boot trigger +45 s,
   `ExecutionTimeLimit PT0S`, `MultipleInstances IgnoreNew`, `tunnel-boot.cmd` loops forever).
4. New `HP1-ReverseTunnel-Watchdog`: SYSTEM, every 5 min, `Start-ScheduledTask HP1-ReverseTunnel-Boot`
   only when it is not Running (IgnoreNew, so it is a no-op when healthy — proved: ran it, ssh pid unchanged).
5. `sc failure sshd reset= 86400 actions= restart/5000/restart/10000/restart/30000` (was `reset=0`,
   no recovery) so a crashed sshd comes back instead of leaving the tunnel forwarding to a dead port.
6. `UnattendedMode=1` (DWORD) in `HKLM\SOFTWARE\Tailscale IPN`, then `Restart-Service Tailscale`
   via a one-shot SYSTEM task (`HP1-TS-Restart`, helper `C:\ProgramData\hp1bridge\system\ts-restart.ps1`).

**Verified:**
- Killed `ssh.exe` (PID 7852) → **back in 34 s** as PID 15372, owner **SYSTEM**, boot task Running.
- After the Tailscale restart the tunnel returned in **~10 s** (2 refused attempts, then `DESKTOP-32DRFM7`).
- `tailscale status` now answers **as SYSTEM** (it previously failed `401 Unauthorized: Tailscale already
  in use by AzureAD\FNULNU`), i.e. unattended mode is really active.
- State: `HP1-ReverseTunnel` Disabled, `HP1-ReverseTunnel-Boot` Running, `HP1-ReverseTunnel-Watchdog` Ready.

**Not yet proven:** a full reboot with nobody logged in. Everything above says it will come up
(BootTrigger + SYSTEM + unattended Tailscale + looping cmd + watchdog), but only a reboot proves it.

**LAN (dropped by owner's instruction):** HP-1's Ethernet is now **Up at 1 Gbps** with traffic, yet
`.103` stays unreachable inbound from this Mac (and `.120` also blocked inbound) — owner's read is that
the firewall drops it; not pursued. The tunnel is the management path regardless.

## 2026-12-10 — HP-1 LAN diagnosis over SSH: wired NIC dead, Wi-Fi inbound dropped

Asked why HP-1 is off the LAN; investigated live over the reverse tunnel (`ssh hp-1`), not over CRD.

**Fault 1 — the wired NIC has no link at all (physical).**
- `Ethernet` = Intel I219-LM, MAC `C8-D3-FF-6A-72-2E`: `Status Disconnected`,
  `MediaConnectionState Disconnected`, `LinkSpeed 0 bps`, `ConnectorPresent True`, driver
  12.19.1.37 for 2021-06-22. **Zero bytes rx/tx since boot 06:39:31** → no carrier at any point.
- `Disable-NetAdapter` + `Enable-NetAdapter` (8 s settle) did not restore it → not a wedged driver.
- `.103` is not on the physical NIC: it sits on `vEthernet (WiFI External)` (Hyper-V **external**
  switch bound to the I219-LM, `AllowManagementOS=True`), static `192.168.0.103/24`. Nothing to
  reconfigure — it returns by itself when the cable/port comes back. Same vNIC also carries a stray
  `10.250.250.100/24` left over from the AD-lab CrossHost work (worth a cleanup, unrelated).
- Only fixable at the machine: cable, wall/switch port, or the I219-LM itself.

**Fault 2 — Wi-Fi carries HP-1 outbound but nothing comes back in.**
- `Wi-Fi` = Intel 8260, `F0-D5-BF-26-11-BE`, 802.11ac, **SSID `Vodafone-F8CC`, BSSID
  `38-3F-B3-1C-F8-D8`, ch 100**, 866.7 Mbps, DHCP `192.168.0.120/24`, gw `.1`.
- **Outbound is fine:** TCP `.1:80`, `.1:53`, `.9:22`, `.122:22`, `.123:22`, `8.8.8.8:53`,
  `google.com:443` all succeed. (ICMP is blocked outbound too — `ping 8.8.8.8` fails — so ping is
  **not** a usable probe from HP-1.)
- **Inbound is dead on every port:** from this Mac `.120:22/3389/445/5985` all closed, and a fresh
  throwaway listener on `9999`/`9998` was equally unreachable (so not an sshd/firewall-rule issue).
- `pktmon --comp nics`, filter `192.168.0.9`, capturing 20 s while probing from the Mac: **1266
  formatted lines, 16 mentions of `.9`, all of them HP-1 → .9 Tailscale UDP 41641. Zero packets
  from .9 ever arrived** — the frames do not reach HP-1's Wi-Fi miniport.
- HP-1's side is innocent: sshd listens `0.0.0.0:22` + `::22`, firewall `DefaultInboundAction
  Allow`, five enabled allow rules for 22/Any, **no** enabled block rules, and HP-1 reaches its own
  `.120:22` = True.
- Both ends are on the same SSID/BSSID/channel, and HP-1's ARP for `.9` (and the Mac's for `.120`)
  resolve, so this is the **access point not forwarding unicast to HP-1's station**, not L2/ARP.
- Tailscale is up but also inbound-blocked: `100.123.57.107:22` closed from the Mac, ICMP fails,
  while `tailscale status` shows `active; direct 192.168.0.120:41641` with real tx/rx.

**Verdict:** two independent faults. Wired = physical (no carrier). Wi-Fi = inbound forwarding at the
Vodafone Station. HP-1 is *not* "disconnected" — it reaches the LAN and the internet, it just cannot
be dialled into. The **reverse tunnel remains the only management path**; `check-hp1-tunnel.sh`
re-verified **HEALTHY** at 16:42 during this work.

**Changed:** HP-1 — one Ethernet disable/enable cycle (left enabled), pktmon filters added then
removed, temp capture files deleted. No config altered. This file + temp-dir handoff.
**Next:** physically check HP-1's Ethernet cable + switch port (restores `.103` by itself). For the
Wi-Fi inbound drop, inspect the Vodafone Station at `http://192.168.0.1` (client isolation / device
list, and whether HP-1 is listed twice).

## 2026-12-10 — HP-1 reverse tunnel STARTED (CRD login, verified HEALTHY)

- **Asked:** start HP-1's reverse proxy/tunnel using the Chrome Remote Desktop skill.
- **Done.** Sequence:
  1. CRD host list is under **`u/1` = `suryendubbhattacharyya2@gmail.com`**; `u/0` (the default the
     page opens on) has no hosts. HP-1 listed **Online**.
  2. `Connect to HP-1 (HP EliteBook 840 G3)` → state machine
     `closed → started → signaling → connecting → authenticated → connected; transport = direct`.
     First frames were blank; a click + `Shift` woke the display.
  3. Lock screen → sign-in for **FNU LNU**. Owner supplied the PIN. **First entry failed** because the
     click that dismissed the lock screen swallowed the keystrokes: click the PIN box **after** the
     wallpaper clears, then type. Second attempt signed in ("Welcome").
  4. Tunnel did **not** auto-start (AtLogOn task had already fired at an earlier logon or was skipped).
     Started it by hand: `Win+R` → `schtasks /run /tn HP1-ReverseTunnel` (typed key-by-key; CRD maps
     the Mac's **Cmd to Win**, so `Cmd+V` is Win+V = clipboard history, not paste).
- **Verified:** `WindowsLab/check-hp1-tunnel.sh` → listener **OPEN**, key registered, `ssh hp-1 hostname`
  → `DESKTOP-32DRFM7`, autostart task **Running**, tunnel client **running**, `verdict: HEALTHY`.
  `whoami` = `desktop-32drfm7\suryendub`.
- **HP-1 is on Wi-Fi, not the wired LAN:** `.103` still ARP-incomplete and `.120` does not answer
  ICMP/TCP, so the reverse tunnel remains the only management path. Host clock is correct but set to
  **Pacific Standard Time** (`-08:00`) — note the 9 h offset vs this Mac (Europe/Berlin) when reading
  logs.
- **Changed:** this file + temp-dir handoff. HP-1 gained a logged-on session and a running tunnel; no
  configuration was altered.
- **Next:** the tunnel dies on logoff/reboot until someone logs on (task is AtLogOn). If unattended
  recovery matters, convert it to AtStartup + RunWhetherUserIsLoggedOn with stored credentials.

## 2026-12-10 — HP-1 login attempt: PIN rejected once (stopped, not retried)

- **Did:** entered the PIN supplied by the owner into the `FNU LNU` sign-in field on HP-1 over CRD.
- **Result:** Windows answered **"The PIN is incorrect. Try again."** Clicked OK and **stopped** — no
  second attempt, so no risk of an account lockout. The value was not written to this file, a log, or
  any commit.
- **Tunnel still CLOSED** (`127.0.0.1:2222`), as expected — no session, so the AtLogOn task has not run.
- **Note for the next agent:** the PIN recorded from the 2026-12-09 session no longer works for this
  account. The sign-in screen offers **Sign-in options** → password; that is the fallback. Do not
  blind-retry PINs on this machine.
- **Changed:** this file only. CRD session left connected and idle on the lock screen.

## 2026-12-10 — CRD reached HP-1: powered on, at the sign-in screen

- **Correction to the entry below:** the CRD host list was empty only because the page opened on
  **`u/0`**. The hosts belong to **`u/1` = `suryendubbhattacharyya2@gmail.com`** ("Bookish Drive").
  At `remotedesktop.google.com/u/1/access` all five machines list: DELL-1, HP-1, HP-2, Lenovo,
  fujitsu — all **Online**.
- **HP-1 connected** (`Connect to HP-1 (HP EliteBook 840 G3)`, session
  `c0ba5693-d91d-c75f-b776-5a5958a4f5bb`). Console state machine: `closed → started → signaling →
  connecting → authenticated → connected; transport = direct`.
- **What HP-1 is doing:** Windows 11 **sign-in screen** for account **FNU LNU** (the `azuread\fnulnu`
  account), PIN field, "I forgot my PIN" / "Sign-in options", Wi-Fi icon connected. Nobody is logged
  in — which is exactly why `HP1-ReverseTunnel` (AtLogOn) has not run.
- **Why HP-1 is invisible on the LAN:** it is up on **Wi-Fi**, not on the wired I219-LM. `.103` stays
  ARP-incomplete and `.120` does not answer ICMP/TCP either (client isolation or the Wi-Fi subnet),
  yet CRD reaches it directly over the internet. The first screenshot was a blank blue canvas — the
  stream had not painted until a click + `Shift` woke the display.
- **Blocker now:** a Windows credential for `FNU LNU` is needed to log in. The PIN is the user's to
  supply; it is not recorded here or anywhere on disk.
- **Changed:** this file + temp-dir handoff. Nothing on HP-1 touched beyond a click/Shift on the
  lock screen (only to wake the display). CRD session left open.

## 2026-12-10 — CRD attempt to start HP-1 reverse tunnel (blocked)

- **Asked:** use the `chrome-remote-desktop` skill to start HP-1's reverse proxy/tunnel.
- **Blocker 1 — OpenCode's built-in browser is unavailable:** `tools.browser.tabs.open` fails with
  `[browser.unsupported] no compatible browser engine is published (expected revision 40, manifest
  served 156.0.26.44)`. `tools.browser.tabs.list` still answers (empty), so the host is alive but the
  engine manifest does not match. Fallback used: `tools.browse.*` over the browse relay
  (`127.0.0.1:19988`, pid 78826, extension 0.3.0) driving the user's real Chrome — that path works.
- **Blocker 2 — CRD shows zero remote devices for this Chrome profile.** `remotedesktop.google.com/access`
  opens signed in as `suryendubbhattacharyya@gmail.com` (Chrome profile "Profile 4"); the
  **Remote devices** section renders empty — no machine cards at all, only "This device → Set up remote
  access". Verified by screenshot and by DOM/text probes, twice, with and without the install prompt
  dismissed ("No thanks"). So there is no `Connect to HP-1` link to click. The hosts reached on
  2026-12-09 must have been registered under a different Google account or from the embedded browser's
  session; this profile cannot see them.
- **Blocker 3 — HP-1 is still powered off** (this one is decisive; CRD is a viewer, not a power switch):
  - `arp -an` → `192.168.0.103 at (incomplete)` (no L2 reply).
  - `.120` (Wi-Fi MAC `f0:d5:bf:26:11:be`) has only a stale cache entry: ICMP fails, TCP 22 and 3389 closed.
  - `tailscale ping 100.123.57.107` (`desktop-32drfm7`) → no reply; status "offline, last seen 17h ago".
  - Tunnel listener `127.0.0.1:2222` CLOSED.
  - Wake-on-LAN attempted: 102-byte magic packet for `c8:d3:ff:6a:72:2e` sent 3x each to
    `192.168.0.255` and `255.255.255.255` on UDP 9 and 7 (`$TMPDIR/opencode/wol.py`) → no ARP reply in 60 s.
- **Conclusion:** the reverse tunnel cannot be started from here. It needs HP-1 powered on **and** a
  logged-on session (the `HP1-ReverseTunnel` task is AtLogOn only).
- **Changed:** this file + temp-dir handoff. No machine or service touched; CRD tab left open for the
  user to inspect the account.
- **Next:** owner powers HP-1 on (physical or console); then either the tunnel returns by itself, or the
  correct Google account for CRD is supplied so the tunnel can be restarted from the console.

## 2026-12-10 — Baseline: all Windows devices accessible?

- **Asked:** establish a baseline that every device listed as a Windows machine is accessible.
- **Scope:** the 5 physical Windows machines in `WindowsLab/README.md` §1 (DELL-1, HP-1, HP-2, Lenovo `DESKTOP-F3QNNA5`, Fujitsu `DESKTOP-8D64UC6`).
- **Result: 4/5 accessible, HP-1 down.**
  - DELL-1 `.123` — ICMP ok, TCP/22 open, MAC `5c:f9:dd:6b:7b:cf` matches, banner `OpenSSH_for_Windows_7.7`.
  - HP-2 `.122` — ICMP ok, TCP/22 open, MAC `fc:3f:db:86:1a:81` matches, banner `OpenSSH_for_Windows_9.5`.
  - Lenovo `.170` — ICMP ok, TCP/22 open, MAC `00:23:24:bd:64:3f` matches, banner 9.5; `tailscale ping` direct 5 ms.
  - Fujitsu `.75` — **ICMP blocked but host up**: ARP resolves to `90:1b:0e:3c:59:08`, TCP/22 open, banner 9.5. ICMP is not a valid liveness test on this LAN.
  - HP-1 `.103` — **down**: reverse tunnel `127.0.0.1:2222` closed (`check-hp1-tunnel.sh` verdict DOWN), tailscale peer `desktop-32drfm7` offline 16 h, and **ARP for .103 is (incomplete)** — L2 evidence, not a firewall artifact. Its guests `.236`/`.115`/`.130` also fail ARP, so `server-236`'s absence is the documented HP-1 dependency, not a separate fault.
- **Auth caveat:** passwordless SSH is not configured on the 4 reachable boxes (they offer `publickey,password`; `~/.ssh/id_ed25519` is rejected). Baseline is network + SSH-service reachability, not authenticated login.
- **Context observed:** `/24` ping sweep returned only `.1 .9(self) .99 .122 .123 .128 .170 .234 .252` — the K3s cluster is mostly down; `kubectl` times out on `192.168.0.21:6443` (nuc absent); only `server-252` (.252) is powered. Out of scope here; noted for the next power-up run.
- **Changed:** this file + temp-dir handoff. No code.
- **Current state:** baseline recorded; 1 gap (HP-1 powered off / unplugged).
- **Next steps:** power HP-1 on (console or Chrome Remote Desktop) and re-run `WindowsLab/check-hp1-tunnel.sh`; optionally install SSH keys on the 4 reachable Windows boxes for authenticated verification.

## 2026-12-09

### 23:39 — Confirm all five hosts are down (answered, no change)

- **Asked:** are fujitsu, DELL-1 and HP-1 also down?
- **Re-checked all five at 23:39:05** — every one: ping **no reply**, port 22 **closed**, **no ARP entry**. HP-1's reverse tunnel `127.0.0.1:2222` is **closed**.
- **Answer:** yes. HP-1, HP-2, Lenovo ThinkCentre, fujitsu and DELL-1 are all off.
- **Changed:** this file plus a temp-dir handoff. No machine touched.

### 23:40 — "So HP-2 has WoL nothing else" (answered, no change)

- **Asked:** confirm that Wake-on-LAN is the only thing keeping HP-2 on the router list.
- **Answer:** yes. HP-2 is off. The only sign of life is the Ethernet link on its NIC, held up for Wake-on-LAN (Windows fast startup also leaves the NIC powered). Nothing on the machine answers: no ICMP, no TCP 22, no ARP.
- **Same for fujitsu `.75`** — it is also off and also still listed by the gateway.
- **Not verified:** whether WoL is enabled in HP-2's BIOS/driver. The machine is off, so this cannot be read now. The link staying up is the usual sign that it is.
- **Changed:** this file plus a temp-dir handoff. No machine touched.

### 23:35 — "Try shut down HP-2" (already off, nothing sent)

- **Asked:** try to shut down HP-2 again.
- **Checked 23:35:13:** `.122` — ping **no reply**, port 22 **closed**, ARP entry **incomplete** (no MAC). A running host answers ARP, so HP-2 is off.
- **No shutdown command sent.** It was already shut down at 23:17 (`shutdown /s /f /t 30` over SSH, verified 23:19).
- **Why the router still lists it:** the NIC keeps the Ethernet link up in S5 for Wake-on-LAN, so the gateway shows HP-2 as an active LAN device. That is link state, not a running OS.
- **CRD host list not readable this turn:** the page stayed unrendered while its tab was hidden (timers paused). Network probes were used instead.
- **Changed:** this file plus a temp-dir handoff. No machine touched.

### 23:22–23:27 — Gateway check after the shutdown (skill `gateway-device-lookup`)

- **Asked:** validate with the gateway skill that the machines are no longer connected to the router.
- **Login:** `http://192.168.0.1` was at `#/login` (no saved session). Owner gave the admin password; login succeeded after a programmatic click on **Log In** (the normal click did nothing while the tab was hidden). Firmware `6.0.0L-R36`. Password not stored.
- **LAN Status → DHCP leases (read 23:26):**
  - HP-1 `DESKTOP-32DRFM7` `.120` — **Inactive** ✔
  - Lenovo `DESKTOP-F3QNNA5` `.170` — **Inactive** ✔
  - DELL-1 `.123` — **Inactive** ✔
  - HP-2 `.122` — **Active** (static lease, 160h 30m)
  - fujitsu `DESKTOP-8D64UC6` `.75` — **Active** (DHCP, 167h 37m)
- **Overview page:** LAN shows **3** devices — `HP-2`, `NASECDE55`, `DESKTOP-8D64UC6`. HP-1, Lenovo and DELL-1 are gone from the list.
- **Why 2 still show:** the router reports **link state**, not the OS. Both NICs keep the Ethernet link up in S5 for Wake-on-LAN (and Windows 10 "fast startup" leaves the NIC powered), so the port stays "connected".
- **Proof the machines are off (23:24):** `.122` and `.75` — no ICMP reply, port 22 closed, **no ARP entry** on this Mac. A running host answers ARP.
- **Changed:** this file plus a temp-dir handoff. No router setting changed; the gateway tab was closed.

### 23:00–23:16 — Night shutdown of all machines (partial: HP-1 only)

- **Asked:** shut down all machines for the night using the Chrome Remote Desktop skill; PIN `558068` for all hosts.
- **CRD host list (live):** HP-1, HP-2, Lenovo ThinkCentre = **Online**; DELL-1 last online 22:19; fujitsu last online 20:22.
- **LAN truth check:** `.122` (HP-2), `.170` (Lenovo), `.75` (fujitsu) all have **SSH 22 open** — fujitsu is up even though it does not answer ping (ICMP filtered). `.120` (HP-1) and `.123` (DELL-1) are down.
- **HP-1: shut down, verified.** `ssh hp-1 "shutdown /s /f /t 60"` at 23:05, then `/t 0` at 23:13. Tunnel `127.0.0.1:2222` now **refused**, `.120` no ping → host is off. The Lab0 guests (DC1, Router1, CA-ROOT, CA-ISSUING) went down with it.
- **HP-2: connected over CRD, NOT shut down.** PIN accepted, session live. Synthetic canvas clicks worked once (Start menu opened at remote 10,750), and the CRD "Press Ctrl + Alt + Del" button reached the Windows security screen. After that the tab went `document.hidden = true` (the Freebuff browser window is not on screen), Chrome froze frames and input: `Meta+x`, `u`, `u`, `Escape`, `Tab` and canvas clicks at the Cancel/power positions changed nothing, and `.122:22` stayed open. The skill's `tools.browser.*` do not exist in Freebuff, so the fallback is `load_tools preview` + `preview_debug evaluate`.
- **Lenovo `.170` and fujitsu `.75`: not attempted.** No Windows credentials for them (the `SuryenduB` password in `/tmp/hlab/runf.sh` is rejected on `.122`, `.170`, `.75`), and CRD input is not reliable from this client.
- **DELL-1 `.123`: already off** (no ping, no SSH, CRD last online 22:19).
- **Changed:** this file plus a temp-dir handoff. No manifest, cluster or repo code touched. Temp screenshot `.tmp-crd-hp2.png` deleted.
- **Finished 23:17–23:19 — all machines off.** Owner supplied the Windows account (`SuryenduB`) and password. SSH login verified on all three (`DESKTOP-EAJUV53` = HP-2, `DESKTOP-F3QNNA5` = Lenovo, `DESKTOP-8D64UC6` = fujitsu), then `shutdown /s /f /t 30` on each. Verified at 23:19: port 22 **closed** on `.122`, `.170`, `.75`.
- **Final state for the night:** HP-1, HP-2, Lenovo ThinkCentre, fujitsu and DELL-1 are all **off**. The password was kept in a 0600 temp file for the run and deleted afterwards; it is not in this file or the handoff.
- **Lesson for next time:** the CRD web client only takes input while its browser tab is visible (`document.hidden` must be false). If the panel is hidden, use SSH on port 22 instead — all Windows hosts run OpenSSH and accept `SuryenduB`.

### Read back: newest entry in this file (read-only, no machine changes)

- **Asked:** "What is last written task on progress.md"
- **Answer:** the entry at 21:45 — **DELL-1 PKI status check**. It was read-only and found no working PKI: DELL-1 host was down (no ARP, no ports), `CA-ROOT` wedged, `CA-ISSUING` without the ADCS role. Next step in it: user powers DELL-1 or approves Wake-on-LAN, then re-run the same check.
- **Note:** entries are newest-first, but the file has more than one `## 2026-12-09` heading. Read the top block, not the first matching heading.
- **Changed:** this file plus a temp-dir handoff only. No host touched.
- **Next:** none for this turn.

### 21:45 — DELL-1 PKI status check (read-only, no changes)

- **Asked:** quick status only. Is a working PKI on DELL-1 right now?
- **DELL-1 host is unreachable:** ping `.123` 3/3 timeout; `arp -n 192.168.0.123` → **incomplete** (no MAC); ports 22 / 445 / 5985 / 3389 all closed; WinRM could not be tested. A stale ARP entry showed MAC `5c:f9:dd:6b:7b:cf` at `169.254.15.48` (APIPA), but re-probing flipped it back to incomplete, so the host is off or asleep, not merely re-addressing.
- **VMs, ADCS, CA-ROOT: not verifiable this turn** (host down). Last known from local build logs: at 21:23 `CA-ROOT` was rebuilt (`New-VM` + diff VHDX + unattend ISO) and started, but heartbeat **NoContact** and no IP; 20:22 script set autostart `Start` on DC01 / ROUTER01 / SRV01 / CA-ISSUING and rebooted the host; `CA-ISSUING` still had no ADCS role, no `certsvc`, no `C:\PKI`.
- **Answer given:** no working PKI. Blockers: host down, `CA-ROOT` never reaches a usable OS state, `CA-ISSUING` has no CA role.
- **Changed:** this file only. No machine was touched; Wake-on-LAN deliberately not sent.
- **Next:** user powers DELL-1 (or approves Wake-on-LAN), then re-run the same read-only check before any build.

### PKI lab: resume HP-1 (done) + bring up DELL-1 (blocked on CA-ROOT)

- **Access:** `ssh hp-1` works (tunnel). DELL-1 has **no ssh alias**; reach it as `sshpass … SuryenduB@192.168.0.123` (`runf.sh <ip> <script.ps1>` already does this). DELL-1 hostname `DESKTOP-9ACV9GD`, Windows 10 Pro, boot 17:18.
- **HP-1 / mim.com PKI — resumed and finished, verified:**
  - `verify-after-reboot.ps1`: host had **not** rebooted (`lastBoot 2026-12-06T20:18:36`), `CA-ROOT`/`CA-ISSUING` up ~2 d 12 h, but **`DC1` and `Router1` were Off** despite `AutomaticStartAction Start` + 15 s delay. `hp-startdc.ps1` started them → all four `Running` + heartbeat `OK`.
  - `DC1`: NTDS/Netlogon/DNS/KDC Running; `nltest /dsgetdc:mim.com` → `\\DC1.mim.com` 192.168.11.3.
  - `CA-ISSUING`: `secureChannel=True`, `certsvc=Running`, `certutil -ping` alive 16 ms; `MIM Issuing CA.crl` 200/796 b, `MIM Root CA.crl` 200/708 b, `/certsrv/` 200/3 683 b.
  - **`publish-root-to-ad.ps1` → `RESULT: PASS`** (exit 0): root `CN=MIM Root CA`, thumb `28027A1FC9226F7A88CDE7E2E5A79844E203EFE0`, exp 2046-12-06; `certutil -dspublish -f … RootCA` exit 0 → AD object at `CN=MIM Root CA,CN=Certification Authorities,…DC=mim,DC=com` **plus** the `CN=AIA` object; `CA-ISSUING` Root store now has it, enterprise store not yet (GP cycle). Closes the last open PKI item on HP-1. The old "dspublish impossible" note applied to the *Enterprise CA install*, not to publishing a root trust anchor.
  - `WindowsLab/README.md` §11: new "Verified state (2026-12-09)" subsection added.
- **DELL-1 / lab.local — lab brought up, PKI not built:**
  - `DC01`, `ROUTER01`, `SRV01` were **Off** (autostart `Nothing`); `dell-startlab.ps1` started them → all three `Running` + heartbeat `OK`. DC01 = `lab.local`, WinRM with `LAB\LabAdmin`, 192.168.100.10 / 10.250.250.10; ROUTER01 192.168.100.1 / 192.168.0.130.
  - **CA guests are bare:** `CA-ISSUING` = `WORKGROUP`, `certsvc=MISSING`, no `CertSvc\Configuration` key, **no `C:\PKI`**, ADCS roles only `Available`. No PKI exists on DELL-1 yet.
  - **`CA-ROOT` is wedged:** Running but heartbeat `No Contact`, no IP; Hyper-V thumbnail capture (`dell-shot.ps1`) shows the **Windows Boot Manager “Choose an option” recovery screen**. Hard reset (`Stop-VM -TurnOff` + `Start-VM`) did not change it. Needs console Startup Repair or a VM rebuild — not possible through the PowerShell API.
  - `lab.local` AD: `Certification Authorities` / `Enrollment Services` / `Certificate Templates` all **0 objects**; schema `cACertificate` healthy (`1/32768`) → an Enterprise CA there would likely hit the mim.com wall; stand-alone pair is the proven pattern.
- **Blocked / needs the owner:** (a) DELL-1 `CA-ROOT` repair or rebuild; (b) DELL-1 PKI design (stand-alone pair vs enterprise attempt); (c) autostart settings for the DELL-1 guests.
- Scripts (temp, may be cleared): `/tmp/hlab/{verify-after-reboot,hp-startdc,publish-root-to-ad,dell-inspect,dell-startlab,dell-ca2,dell-winrm,dell-ca3,dell-ca4,dell-boot,dell-shot,dell-fixroot}.ps1`; console shot `/tmp/hlab/ca-root2.png`.

## 2026-12-09

### 17:51 — QNAP NAS over Tailscale? (answered, read-only)

- **Question:** is the QNAP NAS (`NASECDE55`, 192.168.0.128) reachable over Tailscale for off-network uploads, and what alternatives?
- **Evidence:** NAS is powered on and LAN-reachable: ARP `NASECDE55 → 192.168.0.128` (MAC 00:08:9b:ec:de:55); TCP 22/80/443/445/2049/8080 all open. Its Tailscale node `nasecde55` exists at `100.90.123.122` but is **offline, last seen 2026-09-24T18:53:39Z** (~75d); key expires **2026-12-24**. So no, it is not currently reachable over Tailscale — the LAN IP works, the 100.x path does not. It is not configured as a subnet router (`AdvertisedRoutes: null`).
- **Docs drift:** `docs/homelab/K3s_Homelab_Template.md` and `docs/EXECUTIVE_SUMMARY_DATA_SAFETY.md` cite an old NAS Tailscale IP `100.70.79.12`; live tailnet shows `100.90.123.122`. Use the live value.
- **Likely cause:** NAS is up on LAN but its Tailscale app/daemon is stopped/disconnected (not power). Could be a QTS update/app crash or service not auto-starting. The node key is valid until 2026-12-24.
- **Fix path:** QNAP App Center → Communications → Tailscale → Open → log in → Connect; or SSH and run the QPKG `tailscale status` / `tailscale up`. Tailscale's current QNAP docs list x86-64/arm64; this NAS is documented as ARMv7l, so app availability may be limited — fallback is an always-on subnet router on the LAN advertising `192.168.0.0/24`.
- **Alternatives:** QNAP WireGuard/QVPN (self-hosted, needs reachable endpoint/port forward), router WireGuard (best if public IP; CGNAT may block), myQNAPcloud Link + Qfile/Qmanager (easiest mobile/browser uploads, relay-based/slower), ZeroTier/NetBird (similar mesh; ZeroTier had QuTS 6 issues), Cloudflare Tunnel (web UI only, not SMB/NFS). Tailscale remains best default for private SMB/NFS/SFTP.
- **Changed:** None. Read-only.
- **Next steps:** User brings the NAS Tailscale online (or approves a subnet-router design), then verify with `tailscale ping nasecde55` / SMB/NFS from a tailnet client. No credentials included; do not use the documented QNAP admin password without user direction.

### DELL-1 back online via Wake-on-LAN (finished, verified this turn)

- **Question:** user reported DELL-1 (192.168.0.123, MAC 5c:f9:dd:6b:7b:cf) suddenly offline and asked what to try next.
- **Diagnosis:** ping 100% loss, ARP `192.168.0.123 → incomplete`, MAC absent from ARP cache → host fully powered off (consistent with the recorded 2026-12-06 power-off; CRD had it "last online 2026-12-06").
- **Fix — Wake-on-LAN worked:** 24 raw magic packets (6× each to 192.168.0.255:9, 192.168.0.123:9, 192.168.0.255:7, 255.255.255.255:9) via `nc -u` did not take effect immediately; a second burst from Python `SO_BROADCAST` (192.168.0.255:9/7, 255.255.255.255:9, directed at 192.168.0.1:9) brought the NIC up. During boot the MAC first appeared at **169.254.15.48** (APIPA) before the static .123 took effect — that APIPA entry is transient.
- **Note:** a prior attempt on 2026-12-07 (6 packets, UDP 9/7) had failed — this time volume/broadcast targets differed, so WoL on this NIC looks sensitive to how many packets/where they go; keep the recipe.
- **Verified up:** ping .123 0% loss (~3 ms), CRD host **22 OPEN**, SMB **445 OPEN**, static ARP intact.
- **Still down (guest, not host):** RDP 3389 closed, LDAP 389 / Kerberos 88 / GC 3268 closed, `lab.local` does not resolve → the **IAMLab Hyper-V guest (DC1) has not auto-started** on the host. Host ports only were checked; no guest console access this turn.
- **Next:** connect to DELL-1 (CRD) and start the IAMLab VMs (DC1 etc.), or check Hyper-V VM autostart settings; then verify `lab.local` DNS/LDAP. Lenovo ThinkCentre .170 still off.


### Kleinanzeigen → VÖBB daily report: repair + OCR model + backfills (finished, verified 17:07)

- **Root cause (diagnosed 2026-12-06):** the schedule was never broken — LaunchAgent `com.local.kleinanzeigen-voebb-daily` (03:00 → `~/.config/kleinanzeigen-voebb/run.sh`) was healthy. Gmail OAuth refresh token had expired/been revoked (`invalid_grant: Token has been expired or revoked`), so every run Nov 30 – Dec 6 fell back to CSV; the Dec 5 run never fired (Mac off 21:37 → 19:52, launchd skipped it).
- **Fix 1 — mail:** `gws auth login -s gmail` re-approved by the user; `gws auth status` → `token_valid: true`. Live-verified since: three scheduled runs sent without fallback.
- **Fix 2 — OCR-capable model:** `run.sh` no longer pins `opencode/big-pickle` (`attachment:false`, caused the Dec 6 bundle-photo failure — only 3 of 19 titles checked). New pick step runs `~/.config/kleinanzeigen-voebb/pick_model.py` against live `https://models.dev/api.json` (fallback `~/.cache/opencode/models.json`), choosing a free Zen model with `attachment:true` + tool calling (preference order starts `nemotron-3.5-super-vl-free`); if none available it exits 3 and refuses to run rather than silently skipping Stage 2 photo expansion. Tested: live→`nemotron-3.5-super-vl-free`, stale cache→`mimo-v2.6-flash-free`, garbage→exit 3.
- **Backfills sent 2026-12-06 (6 emails, all delivered):** Nov 30, Dec 2, Dec 3, Dec 4 (0-match reports recovered from `execute` blobs in `~/Library/Logs/kleinanzeigen-voebb-daily.err.log` via JSON-parse + brace-match + node eval), Dec 1 (3 matches: both Kinsella CD sets re-verified `Verfügbar` at ZLB, To Kill a Kingdom free), and `AMENDED — … (2026-12-06, 1 matches)` (all 5 stored Goosebumps photos re-read with the VL model → 25 distinct titles checked, 0/25 borrowable on OverDrive — pipeline control-tested on 2 known-good titles; voebb.de catalogue holds only German `Gänsehaut` print/DVD/cassette, no English audio). User chose per-day emails over a digest.
- **Live verification (2026-12-07/08/09):** each run logged `[pick_model] using opencode/nemotron-3.5-super-vl-free` and sent: `1a24e49db914df38` (Dec 7), `1a2536b80985ef81` (Dec 8), `1a2588e3e02924a1` (Dec 9 — Flight Behavior, `AVAILABLE (wait ~42d)`). No CSV fallback files since Dec 6; `launchctl list` → `-0 com.local.kleinanzeigen-voebb-daily`.
- **Artifacts:** `~/.config/kleinanzeigen-voebb/{run.sh,pick_model.py}`; skill helper `~/.agents/skills/kleinanzeigen-voebb-books/scripts/send_report_email.py`; extracted backfill JSONs at `/private/var/folders/yn/kd7d4f2n0p92c7pfq8bc3mc40000gp/T/opencode/backfill/` (temp — may be cleared); logs `~/Library/Logs/kleinanzeigen-voebb-daily.{log,err.log}`; stored CSVs `~/.local/share/kleinanzeigen-voebb/reports/`.
- **Next:** none — task closed. (Side observation only: `…-2026-12-06-last30days.{csv,md,email.json}` in the reports dir came from a separate Dec 6 15:26 session, untouched here.)

### Which Tailscale is active (investigation, 16:35)

- **Two launchd jobs share the label `homebrew.mxcl.tailscale`.** Only one of them runs.
- **Active instance:** the system LaunchDaemon `/Library/LaunchDaemons/homebrew.mxcl.tailscale.plist` (root, dated 2026-03-31). It started `tailscaled` as **PID 298 (root)** on 2026-12-05 19:53:11 at boot. `tailscale status --json` → `BackendState: Running`, `Version: 1.98.5-t295179bf2`, tailnet `tail35421d.ts.net` (`suryendubbhattacharyya2@gmail.com`), self `macbook-pro-von-medneo`, IPs `100.98.66.97` / `fd7a:115c:a1e0::a038:4261`, `RouteAll: false`, no exit node, not logged out.
- **Binary:** `/usr/local/opt/tailscale/bin/tailscaled` → `Cellar/tailscale/1.98.5`. `tailscale` CLI at `/usr/local/bin/tailscale` → same Cellar. State dir `/Library/Tailscale` (root-only), socket `/var/run/tailscaled.socket`, log `/usr/local/var/log/tailscaled.log`.
- **Broken duplicate:** `~/Library/LaunchAgents/homebrew.mxcl.tailscale.plist` (user, created 2026-06-17 16:21, likely by a `brew services start` during the 1.96.4 → 1.98.5 upgrade). It launches `tailscaled` as `macbookpro`, which exits 1 every time: `tailscaled requires root`. `KeepAlive` retries forever — `launchctl print gui/502/...` shows `state = spawn scheduled`, `active count = 0`, last exit status 1. `brew services list` misleadingly reports it as `started`.
- **Log damage:** shared log is **243 MB / 2,431,333 lines**; **954,116** of them are the repeated `requires root` failure (~93%). Real daemon lines are interleaved (first 2026-03-31 20:33:58 v1.96.4, latest 2026-12-09 16:30:16 portmapper UPnP on `192.168.0.1`).
- **Old version:** `Cellar/tailscale/1.96.4` is still installed but unlinked and unused — no process references it. Latest `Program starting` v1.96.4 was 2026-03-31; all starts from 2026-10-15 on are v1.98.5.
- **No other Tailscale exists on this Mac:** no `/Applications/Tailscale.app`, no Macsys/App Store `io.tailscale.ipn.macsys` container, no `~/Library/Group Containers/*tailscale*`, no userspace daemon.
- Read-only turn. No jobs unloaded, no files deleted, log not truncated. **Not done (needs user OK):** unload + delete the user LaunchAgent and truncate/rotate the 243 MB log.
- Sizes at 16:45: each Cellar version 38 MB (1.96.4 unlinked, 1.98.5 in use); log 241 MB. Running daemon PID 298-0.0% CPU, 0.2% MEM, up 3 days 20 h. User agent still exit status 1, no live PID.
- **16:48 cleanup executed (user-approved):** `launchctl bootout gui/502/homebrew.mxcl.tailscale` (exit 0), deleted `~/Library/LaunchAgents/homebrew.mxcl.tailscale.plist`, truncated `/usr/local/var/log/tailscaled.log` (241 MB → 0B, now 4 KB of fresh lines). One root daemon still up: PID 298, `root`, 1.98.5, node `100.98.66.97`.
- **Old version only partly removed:** `brew cleanup tailscale` did nothing (warned only that cask `tailscale` is now `tailscale-app`), and `rm -rf /usr/local/Cellar/tailscale/1.96.4` deleted the user-owned parts but hit `Permission denied` on `bin/tailscaled` (root-owned, 23 MB). 1.96.4 is unlinked, so nothing uses it; `brew list --versions` still shows it. Finishing needs ONE admin command.
- 16:54: user interrupted the elevated-command step; nothing more changed.
- **16:58 cleanup finished by the user (admin rm).** Verified: `Cellar/tailscale/` holds only `1.98.5`; `brew list --versions tailscale` → `1.98.5` only; `Cellar` 1.96.4 gone.
- **Tailscale health at 16:58:** daemon PID 298 `root`, up 3 d 21 h, `BackendState: Running`, `Online: true`, version 1.98.5-t295179bf2, node `macbook-pro-von-medneo` = `100.98.66.97`, key expiry 2027-04-02. No user LaunchAgent loaded. Log 4 KB.
- `tailscale netcheck`: `UDP: true`, public IPv4 `95.90.239.129:3173`, IPv6 yes, `MappingVariesByDestIP: false`, nearest DERP Frankfurt 30.1 ms (par 33, nue 41, ams 41, lhr 43). So NAT traversal and DERP reachability work.
- **Not verified at 17:00:** no peer-to-peer test — every other device then showed `offline, last seen 16d ago`.
- **17:05 full tailnet inventory (33 peers, 2 online):**
  - Online: `desktop-32drfm7` = **HP-1**, Windows, `100.123.57.107`, session `active; direct 192.168.0.120:41641` (NAL/ARP host seen earlier at `.120` — so HP-1 is on Wi-Fi, not the wired `.103`). Reverse tunnel port `127.0.0.1:2222` OPEN and `ssh -o BatchMode=yes hp-1 "hostname; whoami"` → `DESKTOP-32DRFM7` / `desktop-32drfm7\suryendub`. Tailnet ICMP to `100.123.57.107` is 100% loss (HP-1 filters inbound TCP/ICMP), tunnel is the only working path — matches AGENTS.md.
  - Online: `muse`, `100.94.112.95`, no OS reported, own account.
  - 24 tagged `tag:k8s`/`tag:k8s-operator` service peers (argocd, audiobookshelf, beszel, calibre-web, chaptarr, dozzle, flick, gotify, homepage-homepage, 8x iiq-*, immich, linguacafe, netbox, openwebui, reactive-resume, remotepower, tailscale-operator, uptime-kuma) all `offline, last seen 16d ago` — they share one cause: the K3s homelab is powered off.
  - 7 personal peers offline: `desktop-f3qnna5` 2d, `suryendub-vmware-virtual-platform` 7d, `nasecde55` 75d, `suryendus-gadget` 159d, `lenovo-tb-x505f` 162d, `dehepcn6gzl-1` 210d, `dehepcn6gzl` 288d.
  - Key expiry: `dehepcn6gzl` 2026-07-30, `dehepcn6gzl-1` 2026-09-27, `suryendus-gadget` 2026-10-02 are **already expired** (re-auth on next use); `nasecde55` 2026-12-24 and `lenovo-tb-x505f` 2026-12-25 expire within ~2 weeks. Tagged peers never expire. Self key 2027-04-02.
  - `tailscale status --json` in this build returns empty `LastSeen` for offline peers, so ages come from the plain `tailscale status` text.
- **Correction to an earlier note:** the 16:29/16:58 statements that *every* peer was offline are now stale — HP-1 and `muse` came online. Re-check, never assume.

### Chrome Remote Desktop status (skill `chrome-remote-desktop`, 17:35)

- Used the project skill `.agents/skills/chrome-remote-desktop/SKILL.md`, but its `tools.browser.*` (OpenCode Code Mode) do not exist in Freebuff; equivalent path used instead: `load_tools preview` → local Chromium tab signed in as `Bookish Drive (suryendubbhattacharyya2@gmail.com)` → `https://remotedesktop.google.com/access` → `preview_page snapshot`. Tab closed afterwards. No PIN entered, no host touched.
- **CRD result (5 machines):** `fujitsu (FUJITSU ESPRIMO C720)` **Online**; `HP-1 (HP EliteBook 840 G3)` **Online**; `HP-2 (HP Notebook)` **Online**; `DELL-1 (Dell Vostro 470)` last online 2026-12-06; `Lenovo ThinkCentre` last online 2026-12-06.
- Cross-check on the LAN: HP-2 `192.168.0.122` **answers ping** (MAC `fc:3f:db:86:1a:81`). fujitsu `192.168.0.75` has an ARP entry (`90:1b:e:3c:59:8`) but **no ICMP reply** — Windows firewall drops ping, so CRD is the authority that it is up. DELL-1 `192.168.0.123` no ARP and no ping → powered off (matches the 2026-12-06 shutdown).
- **Important gap:** HP-2 and `fujitsu` are Online in CRD but have **no online node in the tailnet** (and no matching Tailscale peer at all), i.e. they run CRD but not a working `tailscaled`. Only `desktop-32drfm7` (HP-1) and `muse` are online on Tailscale. So "online" differs by tool: 3 machines online in CRD vs 2 nodes online in Tailscale.
- Lenovo ThinkCentre and DELL-1 have not been online since 2026-12-06, consistent with the recorded power-off of both.
- No files changed except this entry.
- **17:45 clarification asked ("So Dell-1 and Fujitsu and Lenovo Tab is down?"):** No — only DELL-1 and the Lenovo **desktop** are down. `fujitsu` is **up** (CRD Online, ARP `90:1b:e:3c:59:8` at `192.168.0.75`; ICMP dropped by its firewall). The **Lenovo Tab** (`lenovo-tb-x505f`, `100.66.5.3`, Android) is a different device from the Lenovo ThinkCentre desktop, and it is only known to be offline in Tailscale (`last seen 162d ago`, key expires 2026-12-25); CRD cannot see tablets, so its power state is unknown.
- Re-checked at 17:45: `192.168.0.123` no ARP/no ping (DELL-1 off), `192.168.0.75` ARP yes/ping no (fujitsu up), `192.168.0.170` no ARP/no ping (Lenovo ThinkCentre off).

### After user's physical power-cycle (17:55) — validation

- **Chrome Remote Desktop: all 5 hosts Online** — DELL-1, fujitsu, HP-1, HP-2, Lenovo ThinkCentre. Read via Freebuff local browser → `remotedesktop.google.com/access` (DOM extract), no PIN, tab closed.
- **LAN confirms the power-on:** `.123` DELL-1 ping reply + ARP `5c:f9:dd:6b:7b:cf`; `.170` Lenovo ThinkCentre ping reply + ARP `0:23:24:bd:64:3f`; `.122` HP-2 ping reply; `.75` fujitsu ARP only (ICMP filtered); `.120` HP-1 ARP only (ICMP filtered).
- **Tailscale online nodes (3):** `desktop-32drfm7` (HP-1, direct to `192.168.0.120:41641`), `DESKTOP-F3QNNA5` (`100.120.142.61`, relay fra — came online during the power-cycle), `muse`. No endpoints/relay-only for the latter two, so LAN IP not derivable from status.
- **Lenovo Tab not validated:** `lenovo-tb-x505f` still `offline, last seen 162d ago`; it is not a Chrome Remote Desktop host, so the skill cannot see it. Needs the tablet powered and its Tailscale client active.
- **K3s cluster still down:** `192.168.0.21:6443` and `192.168.0.236:6443` both closed; the 24 `tag:k8s` service peers are still offline. So "everything is up" is true for the Windows/desktop hosts, not for the cluster.
- 16:47: user asked "Sorry what's wrong?" — explained in plain words (working daemon fine; the duplicate user agent fails and spams the log; `brew services` reports the dead copy as started; 38 MB old version left over). No new action taken; cleanup still waits for the user's OK.
- Next: if approved, `launchctl bootout gui/$(id -u)/homebrew.mxcl.tailscale`, remove `~/Library/LaunchAgents/homebrew.mxcl.tailscale.plist`, then `: > /usr/local/var/log/tailscaled.log` and `brew cleanup tailscale` (drops 1.96.4).

### Question: "Are u in remote?" (16:29)

- Answered from live checks on this machine. Agent tools run **on the user's own Mac** (`MacBook-Pro-von-medneo.local`, user `macbookpro`, tailnet `100.98.66.97`), working in `/Users/macbookpro/Documents/The-Kubernetes-Bible-Second-Edition`. No remote shell, no cloud sandbox.
- `tailscale status`: only this Mac is online. All cluster hosts still `offline, last seen 16d ago` (argocd-1, audiobookshelf, beszel, calibre-web, chaptarr); `dehepcn6gzl` offline 288d, `dehepcn6gzl-1` offline 210d. So no remote host is reachable to work on.
- K3s API probe `192.168.0.21:6443` did not return open within the 30 s window (the `nc` call hung), so the cluster is treated as **down/unknown**, consistent with the 2026-12-06 note.
- Nothing changed in the repo except this entry. No task in flight.
- Next: if the user wants work done on a remote host, first bring the homelab up (`WindowsLab/Start-K3sHomelab.ps1 -DryRun`, then `Test-K3sClusterHealth.ps1`); HP-1 still needs the console-only Tailscale restart from the ADCS handoff.

### The Rest Is History book list vs VÖBB audiobooks (read-only check)

- User gave the Waterstones Goalhanger page `https://www.waterstones.com/goalhanger-recommends-rest-is-history` and asked which of the books are still available as VÖBB audiobooks.
- Waterstones returns HTTP 403 to curl/headless Chrome (JS captcha). The page was read through `https://r.jina.ai/<url>` instead. The page has 9 picks in 4 categories plus an "All of Tom's & Dominic's Recommendations" grid (8 of the 9; Right Ho, Jeeves is only in its category block).
- Searched VÖBB OverDrive/Libby (`thunder.api.overdrive.com/v2/libraries/voebb/media`) and VÖBB Onleihe (POST `search,0-…html`) by title, title+author, surname and variant titles. Positive controls (Wolf Hall, Station Eleven, The Stand) returned their known records, so a negative result is trustworthy.
- **Result: 0 of 9 available as English audiobooks.** None of the 9 exists as an English eAudio in OverDrive or Onleihe.
- Available in another form today: Gibbon *Decline and Fall* and Boswell *Life of Samuel Johnson* — English public-domain eBooks (OverDrive, unlimited). Tom Holland *Rubicon* — German eBook "Rubikon" (Onleihe) only. Sandbrook *Adventures in Time: WW1* — German editions ("Weg in die Dunkelheit") as eBook and audiobook. Asterix *The Legionary* — German audiobooks in the series ("Asterix als Legionär", 0/3 copies) and French eBooks; no English audio.
- Follow-up: user asked about *The Radetzky March* (Joseph Roth). It is **not** on the Waterstones page (no mention of Radetzky/Roth/Habsburg). VÖBB holds it in German only: Onleihe eAudio "Radetzkymarsch" (Der Audio Verlag / WDR, Gert Westphal, Klausjürgen Wussow, ISBN 9783898138949) — 1 copy, 0 free, 0 holds, expected back 14.12.2026; OverDrive German eBook (id 2609675) — 0 of 1 free, 3 holds, ~56 days. No English translation ("The Radetzky March") in either service.
- User cannot use German audio. So the Onleihe item is no use: it is a German radio-play (Hörspiel) version, 262 min, read by Klausjürgen Wussow / Gert Westphal. The English audiobook exists (Tantor, unabridged 14h27, read by James Anderson Foster, ISBN 9781618035721, e.g. in NYPL's OverDrive), but it is **not** in VÖBB OverDrive or Onleihe. VÖBB has no English audio for this title.
- Not checked: the aDISWeb main catalogue (direct POST gave "noaccess"; the browse CLI needs the user's own browser), so no English print copy was confirmed.
- The user saved "Learn German to B2" as a personal goal (their own tracker, not in this repo — no Goals tab exists here). Noted only as context: German listening material will be usable later, but the English audiobook of *The Radetzky March* stays unavailable at VÖBB. Open offer: check the print catalogue for an English copy.
- No files in this repo changed for the check except this entry. Working notes only in `/tmp/rih`.
- Next: if the user wants the CD/print route, run the aDISWeb catalogue pass from `voebb-audiobook-check/` (method in `voebb-audiobook-check/evidence.md`).

## 2026-12-08

### Remote repo name (question, no change)

- User asked the name of the remote repo. Answer: remote `origin` = `git@github.com:SuryenduB/The-Kubernetes-Bible-Second-Edition.git` (GitHub, SSH); branch `main` tracks `origin/main`.
- No files changed on disk for this question.

### Which file explains the homelab (question, no code change)

- User asked which single file a new person should read to understand the homelab.
- Checked: root `README.md` is only the Packt book blurb — it says nothing about the homelab. `PROJECT.md` is the OpenLingo debug project, not the homelab. `AGENTS.md` is agent rules. `kubernetes-manifests/README.md` covers apps/manifests only. `WindowsLab/README.md` is the AD/IAM lab plus HP-1 tunnel/PKI.
- Answer given: `docs/homelab/K3s_Homelab_Template.md` (~579 lines) is the entry point — cluster overview, node/control-plane table, app URLs, storage, governance, troubleshooting, and links to the runbooks in `docs/homelab/` and `docs/operations/`.
- Noted risk: that file holds a plaintext NetBox API token (`nbt_3w…`) inline in the application table. It is committed. Only the token's prefix is repeated here.
- Next step offered, not done: a short pointer section in root `README.md` that sends a reader to the homelab doc (the root README has no such link today).

### Commit and push pending work

- User asked to push everything in git. Committed the three modified files plus this `progress.md` (previously untracked) and pushed to `origin/main`.
- Contents of the commit: the per-turn bookkeeping policy in `AGENTS.md`; `WindowsLab/README.md` §10 "Check it" (tunnel checker table) and §11 "Two-tier PKI (ADCS) on HP-1"; a `skills-lock.json` regeneration (`version: 2`, `computedHash` added per skill).
- Secret scan of the diff found only prose (e.g. a redacted `-Password …` in a `Register-ScheduledTask` example). Nothing sensitive staged.
- `.gitignore` still excludes `skills/`, `*.env`, keys and logs — those stayed out.
- Current state: working tree clean, in sync with `origin/main`.
- Next steps: none from this turn. The HP-1 PKI item from 2026-12-07 (reboot test + publish-root-to-AD) is still open.

## 2026-12-07

### Monid free social API setup (Reddit / TikTok / YouTube)

- User asked to set up the "Free Social API" from freeapi.so. It is **Monid** (monid.ai) — an OpenRouter-style hub of data endpoints behind one key; the free tier covers Reddit/TikTok/YouTube search, profiles, transcripts, comments (50 calls/hour, 200/day).
- Installed `@monid-ai/cli` **0.2.0** globally via npm (package verified: repo `github.com/monid-ai/cli`, homepage monid.ai).
- Ran `monid setup --client opencode` (no output, exit 0).
- Wrote the CLI-shipped skill to `skills/monid/SKILL.md` via `monid skill get -o …` (per upstream instructions; do not hand-edit).
- **Blocked on the API key:** `monid whoami` / `monid balance` → "No active API key". Opened `https://app.monid.ai/?onboarding=1` in the user's browser for sign-in. No key is stored anywhere yet.
- Next: user supplies the key (better: runs `monid keys add -k <key> -l free` themselves so it never passes through chat), then smoke-test e.g. `monid discover "tiktok video search"`.

### Two-tier ADCS PKI on HP-1 (mission: `ORIGINAL_REQUEST.md`)

Goal: two-tier PKI (offline root + issuing CA) inside the **existing** `mim.com` forest on HP-1, surviving reboots and documented.

- **Built:** `MIM Root CA` (standalone, CAType 3) and `MIM Issuing CA` (standalone subordinate, CAType 4, domain-joined `mim.com`) as Hyper-V guests on HP-1's `Lab0`. Standalone subordinate instead of Enterprise because this forest's PKI schema rejects CA-object writes (`ERROR_DS_RANGE_CONSTRAINT`).
- **Certs:** root `28027A1FC9226F7A88CDE7E2E5A79844E203EFE0` (2026-12-06 → 2046-12-06); issuing `434B9EE08B0973D0A656BE2894AC7B58205E599A` (expires **2027-12-06**). `certsvc` Running/Automatic on both.
- **Proven:** chain `MIM Issuing CA -> MIM Root CA`; end-to-end issuance of `CN=test.mim.com` → `certutil -verify` `dwErrorStatus = 0`.
- **CRL/AIA** over HTTP from CA-ISSUING's IIS (`http://CA-ISSUING.mim.com/CertEnroll/...`, 200s), not SMB UNC — the SMB detour was abandoned.
- **Guest-level reboot test passed:** `Restart-VM -Force` on all four `Lab0` VMs (DC1, Router1, CA-ROOT, CA-ISSUING) → all `Running`, heartbeat within 25 s, both CAs auto-started, CDP/AIA still 200.
- **Host-level tunnel hardening:** SYSTEM at-startup reverse tunnel built and proven before the host reboot — key `C:\ProgramData\hp1bridge\system\id_ed25519`, retry-loop wrapper `system\tunnel-boot.cmd`, task `HP1-ReverseTunnel-Boot` (SYSTEM, AtStartup, 45 s delay); cutover verified on pid 5184.
- **Docs:** `WindowsLab/README.md` §11 "Two-tier PKI (ADCS) on HP-1" appended (lines 546–750). **Uncommitted**; still missing the reboot-test result and a "publish root to AD" step.

**Current state (verified this turn, not assumed):**

- HP-1 is **unreachable**: `127.0.0.1:2222` closed (`ssh hp-1` → connection refused), ping to `192.168.0.120` 100% loss, Tailscale `desktop-32drfm7` shows relay `fra` but `offline, last seen 7h ago`. Earlier today the host still answered ARP/NDP on Wi-Fi `.120` with every inbound TCP port filtered by the **policy-managed host firewall** (Entra-joined — `netsh advfirewall` and `Set-NetFirewallProfile -PolicyStore ActiveStore` both refuse), so there is no LAN fallback either. The tunnel targets the tailnet IP, so it cannot dial while tailscaled is down.
- DELL-1 `192.168.0.123` powered off (no ping); 6 magic packets to MAC `5c:f9:dd:6b:7b:cf` (UDP 9/7) did nothing; `lab.local` down.
- Gateway `192.168.0.1` (Vodafone CGA4233DE) inspected **read-only**: UPnP forwards only to NAS `.128`, WAN is DS-Lite (`ExternalIP 0.0.0.0`, Disconnected), no VPN/DMZ, firewall page is toggle-only. No inbound path to HP-1.
- Validated 40-port TCP sweep on `.120`/`.130`/`.123`: **none open** (method sanity-checked against `.1` and `.128`). IPv6/NDP: HP-1 MAC `f0:d5:bf:26:11:be` was Reachable, but ping6 and all v6 ports closed.
- Only this Mac is online on the tailnet (everything else `offline, last seen 14d`), so no host exists to re-key Tailscale; Chrome Remote Desktop has **no** registered machines.
- **No command output from HP-1 or DELL-1 this turn** — VM inventory, host autostart and AD publication are all still unverified.

**Staged, unrun:** `capture-state.ps1` (→ `C:\Temp\hlab\state.json`) and `verify-after-reboot.ps1` (both parse-checked, the latter already on HP-1); `publish-root-to-ad.ps1` (`certutil -dspublish -f … RootCA`, fallback `certutil -addstore -f -enterprise Root`, LDAP verify; parse OK, **never executed**). The state-capture watcher (pid 20565) is gone and never fired; scripts live in `/tmp/hlab/`, which the OS may clear.

**Next steps (one user-only action unblocks everything):**

1. At HP-1's console (or Intune "Run script") sign in `\.\Administrator`, then: `Start-Service Tailscale` → `tailscale status` (if "Logged out": `tailscale up`, approve the URL once) → `Start-ScheduledTask -TaskName HP1-ReverseTunnel-Boot`.
2. Once `nc -z 127.0.0.1 2222` passes: `ssh hp-1 "hostname"`, `/tmp/hlab/runf.sh hp-1 capture-state.ps1`, `/tmp/hlab/runf.sh hp-1 verify-after-reboot.ps1` (confirms whether Hyper-V auto-starts the four VMs at **host** boot), then `/tmp/hlab/runf.sh hp-1 publish-root-to-ad.ps1`.
3. Delete leftover one-shot task `HP1-CutoverOnce`; append reboot-test + AD-publication results to `WindowsLab/README.md` §11, and fix the now-stale "Status 2026-12-06: working" tunnel line in `AGENTS.md`. No commit unless asked.

### Earlier today

- Read back `progress.md` on request (12:42): the newest entry is the two-tier ADCS PKI mission on HP-1 (above), written by another session; it reports HP-1 currently unreachable (tailnet offline, tunnel down) and the next step is a user-only console action at HP-1.
- Installed the Matt Pocock `handoff` skill globally: `npx skills add mattpocock/skills -g -s handoff -a '*'` → `~/.agents/skills/handoff` (matches upstream main), symlinked into `~/.claude/skills/handoff`; security audit Safe / 0 alerts / Low Risk. Note: `--dry-run` was passed but the CLI installed anyway.
- Updated the Matt Pocock `handoff` skill to upstream main: `npx skills update handoff -p -y`; `skills-lock.json` now pins commit `b2fb4415` and `skills/handoff/SKILL.md` matches upstream. Side notes from the run: pre-existing YAML parse warning in `.agents/skills/start-hyperv-vms/SKILL.md`; upstream reports `resolving-merge-conflicts` deleted and 3 new skills available (`chief-of-staff`, `perfect-docs`, `software-factory`) — none acted on.
- Adopted the per-turn bookkeeping policy (user request): every turn updates this file and writes a handoff via the `handoff` skill to the OS temp directory.
- Added the policy section to `AGENTS.md`.
- Created this `progress.md`.
- Wrote the session handoff to the temp directory.
- Current state: no task in flight. Next steps: none pending.

## 2026-12-06

- Installed the Freehand desktop app on this Mac: v0.1.3 Intel DMG from `microsoft/FreeHand` releases, SHA-256 verified, copied to `/Applications/Freehand.app`, quarantine cleared, launched OK. The app bundles the `freehand` CLI.
- Answered the NVIDIA model question: no built-in NVIDIA preset; NVIDIA endpoints work as a custom OpenAI-compatible connection (`openai-chat`, `api_base` `https://integrate.api.nvidia.com/v1`, `api_key_env` `NVIDIA_API_KEY`) either in Settings → Models or `~/.freehand/config.json`.
- Shut down all listed Windows machines except HP-1 (user request): HP-2 `.122`, Lenovo `.170` (its `k3s-master-2` VM stopped gracefully first), Fujitsu `.75`. DELL-1 `.123` was already unreachable/off. HP-1 verified still up via `ssh hp-1`.
- Note: the K3s API (`192.168.0.21:6443`) was already unreachable before the Windows shutdown, so the cluster was down at that point.

## 2026-12-09
- **Done:** Greeted the user at session start.
- **Changed:** None.
- **Current state:** Idle, awaiting user request.
- **Next steps:** Assist with the user's next request.

## 2026-12-09 — NIM API address question

- **Asked:** "What is the address for model access using NVIDIA NIM API?"
- **Answered:** Base URL is `https://integrate.api.nvidia.com/v1` (NVIDIA-hosted NIM, OpenAI-compatible). Endpoints: `/v1/models`, `/v1/chat/completions`, `/v1/embeddings`. Auth: `Authorization: Bearer $NVIDIA_API_KEY` (keys from https://build.nvidia.com). Self-hosted NIM containers/Helm expose the same `/v1` surface, typically `http://<host>:8000/v1`.
- **Repo evidence:** `openlingo-debug` already points at it — `LLM_PROXY_URL=https://integrate.api.nvidia.com/v1` + `LLM_PROXY_API_KEY` in `openlingo-debug/example.env.local`; the global fetch interceptor in `openlingo-debug/lib/nvidia-fix.ts` rewrites to `https://integrate.api.nvidia.com/v1/chat/completions`. No self-hosted NIM in `kubernetes-manifests/`.
- **Changed:** this file + temp-dir handoff only. No code/manifests touched.
- **Current state:** idle, no task in flight.
- **Next steps:** none pending.

## 2026-12-09 — NIM API address question

- **Asked:** "What is the address for model access using NVIDIA NIM API?"
- **Answered:** Base URL is `https://integrate.api.nvidia.com/v1` (NVIDIA-hosted NIM, OpenAI-compatible). Endpoints: `/v1/models`, `/v1/chat/completions`, `/v1/embeddings`. Auth: `Authorization: Bearer $NVIDIA_API_KEY` (keys from https://build.nvidia.com). Self-hosted NIM containers/Helm expose the same `/v1` surface, typically `http://<host>:8000/v1`.
- **Repo evidence:** `openlingo-debug` already points at it — `LLM_PROXY_URL` + `LLM_PROXY_API_KEY` in `openlingo-debug/example.env.local`; `openlingo-debug/lib/nvidia-fix.ts` rewrites fetches to `https://integrate.api.nvidia.com/v1/chat/completions`. No self-hosted NIM in `kubernetes-manifests/`.
- **Changed:** this file + temp-dir handoff only. No code/manifests touched.
- **Current state:** idle, no task in flight.
- **Next steps:** none pending.

## 2026-12-09 — Cloudflare Worker as OpenAI-compatible endpoint for coding agents

- **Asked:** how to use a Cloudflare Worker API to get a free, OpenAI-compatible endpoint for a coding agent.
- **Researched live (not memory):** Cloudflare docs `workers-ai/configuration/open-ai-compatibility` → Workers AI serves `https://api.cloudflare.com/client/v4/accounts/{ACCOUNT_ID}/ai/v1` (chat/completions + embeddings; `/v1/responses` only for `@cf/openai/gpt-oss-*`, non-streaming). AI Gateway `/compat/chat/completions` is **deprecated** for single-model calls; new path is the REST API `/ai/v1/chat/completions`. Free tier = 10,000 Neurons/day.
- **Verified model IDs from the model pages:** `@cf/zai-org/glm-5.3`, `@cf/moonshotai/kimi-k2.6`, `@cf/openai/gpt-oss-120b`, `@cf/qwen/qwen2.5-coder-32b-instruct`, `@cf/deepseek-ai/deepseek-r1-distill-qwen-32b`.
- **Verified opencode config shape (V2)** from opencode.ai/docs/providers: `"providers"` (plural) + `"package": "@opencode/ai/providers/openai-compatible"` + `"settings.baseURL"` + `"env": [...]`; older V1 used `"provider"` / `"npm"` / `"options"`.
- **Delivered:** Path A (direct Workers AI OpenAI endpoint) and Path B (streaming-safe Worker proxy with bearer auth, model aliasing, single-var upstream swap to NVIDIA NIM) + wrangler config, deploy commands, and wiring for opencode / Cline / Roo / Continue / Aider, plus free-tier caveats (Neurons quota, tool-calling requirement, streaming to avoid 524, no prompt caching).
- **Repo state:** no files created — answer was inline. Nothing in `kubernetes-manifests/` relates. `openlingo-debug/refactor_cloudflare/backend` is an app backend (wrangler.jsonc, no AI proxy route), not reusable for this.
- **Environment:** node v24.20.0 present; no `~/.wrangler` auth on this Mac yet; no CF account id discoverable in the repo.
- **Changed:** this file + temp-dir handoff.
- **Current state:** idle; offered to scaffold/deploy the Worker.
- **Next steps:** if user says go — create `cf-ai-proxy/` (wrangler.jsonc + src/index.js), `npx wrangler login`, set `PROXY_TOKEN`/`UPSTREAM_KEY` secrets, deploy, then smoke-test streaming with `curl -N`.

## 2026-12-09 — Workers AI: paid-only model error 5035 diagnosed + free-plan model matrix

- **Trigger:** user pasted a curl to `/ai/run/@cf/deepseek-ai/deepseek-v4.1-flash-1017` returning `code 5035` "not available on the Workers Free plan".
- **Cause:** model exists but is paid-plan gated. Credentials were valid (a bad token gives 401/10000).
- **Docs (live):** `workers-ai/platform/pricing` lists 9 paid-only models — kimi-k2.6, kimi-k2.7-code, glm-5.2, glm-5.3, glm-5.3-flash, deepseek-v4-flash-0731, deepseek-v4.1-flash-1017, deepseek-v4-pro-0813, inkling-2-small. Free = 10,000 Neurons/day; paid = $0.011/1k; alternative payment = AI Gateway prepaid credits (unified billing).
- **Empirically tested on the user's account (read-only token, not persisted):** free + working with native tool_calls → `@cf/meta/llama-4-scout-17b-16e-instruct` (319ms), `@cf/openai/gpt-oss-20b` (446ms), `@cf/openai/gpt-oss-120b` (748ms), `@cf/zai-org/glm-4.7-flash` (966ms), `@cf/qwen/qwen3.8-27b` (1.6s), `@cf/ibm-granite/granite-4.0-h-micro` (1.4s). **Broken for agents:** `@cf/qwen/qwen2.5-coder-32b-instruct` returns tool calls as literal `<tools>` text, not structured.
- **API quirk found:** `GET /ai/v1/models` returns `405, code 7001` — a proxy Worker must serve a static model list.
- **Streaming verified:** `text/event-stream`, first delta 144 ms, per-chunk `neurons` usage field.
- **Correction issued:** earlier recommendation of `glm-5.3` / `kimi-k2.6` was wrong for a Free-plan account — both are paid-only.
- **Security:** user pasted a live `cfut_...` API token in chat; advised rotation. Token deliberately NOT written to this file or the handoff.
- **Changed:** this file + temp-dir handoff. No repo code touched.
- **Current state:** idle; free-plan-safe model set established.
- **Next steps:** if asked, apply the two Worker patches (static `/v1/models`, corrected `MODEL_MAP`) or scaffold `cf-ai-proxy/`.

## 2026-12-09 — Model bake-off on Workers AI free plan (story + code + tools)

- **Task:** user asked to run the llama/orange-cloud prompt on the free tier and pick the best model for them.
- **Story round (700 max_tokens):** gpt-oss-120b best prose (15.5s, 51 neurons); gpt-oss-20b solid (5.7s, 21 neurons); llama-4-scout generic/clichéd (12.7s, 41 neurons); glm-4.7-flash returned **empty content** (25.7 neurons wasted); qwen3.8-27b exceeded the harness timeout.
- **Code round (TypeScript `chunk<T>` + 3 vitest cases, 900 tokens):** gpt-oss-120b correct code+tests 5.2s/47 neurons; gpt-oss-20b correct 4.0s/21 neurons; glm-4.7-flash **content empty, 3089 chars of reasoning, finish=length**; qwen3.8-27b truncated at 21.9s for 267 neurons.
- **Key insight:** gpt-oss-* and glm-4.7-flash are reasoning models that emit `reasoning_content` separately; a low `max_tokens` burns the whole budget on reasoning and returns `content: ""` with `finish_reason: "length"`. This silently breaks thin agent clients.
- **Winner:** `@cf/openai/gpt-oss-20b` with `reasoning_effort: "low"` — 2.5s, 14 neurons, complete code + tests, and it added a "does not mutate" assertion. Tool call probe with effort=low: 391 ms, 3 neurons, correct `run_tests` args.
- **Escalation pick:** `@cf/openai/gpt-oss-120b` + effort low — 526 ms tool call, 5.2s code, 47 neurons (≈3.4x cost of 20b).
- **Rejected:** glm-4.7-flash (unusable output), qwen3.8-27b (20x cost, slow, truncates), qwen2.5-coder-32b (no native tool_calls).
- **Verified:** `reasoning_effort` is accepted and passed through the OpenAI-compatible endpoint on both gpt-oss models.
- **Changed:** this file + temp-dir handoff. No repo code touched.
- **Current state:** idle; recommendation delivered with config snippets.
- **Next steps:** optionally bake `reasoning_effort: "low"` injection + static `/v1/models` into the proxy Worker if the user asks to scaffold it. Reminder: user still intends to rotate the `cfut_` token.

## 2026-12-09 — Answered: exact Cloudflare OpenAI-compatible chat completions URL

- **Asked:** "what will be the API V1 Chat Completion API for Cloudflare?"
- **Answered:** `POST https://api.cloudflare.com/client/v4/accounts/{ACCOUNT_ID}/ai/v1/chat/completions`; OpenAI SDK base URL `https://api.cloudflare.com/client/v4/accounts/{ACCOUNT_ID}/ai/v1`. Auth = bearer Cloudflare API token with Workers AI permission. Model goes in the JSON body (`@cf/openai/gpt-oss-20b`), NOT in the path — unlike the native `/ai/run/@cf/...` endpoint.
- **Endpoint matrix stated:** chat/completions ✅ (streaming, tools, reasoning_effort), embeddings ✅, responses ⚠️ GPT-OSS only + non-streaming, models ❌ 405.
- **Clarified pitfall:** the `/client/v4/accounts/{id}/ai` prefix is mandatory; `/v1` only exists nested inside it.
- **Changed:** this file + temp-dir handoff. No code.
- **Current state:** idle.
- **Next steps:** offer still open to scaffold the Worker proxy for a clean `/v1/chat/completions` surface.

## 2026-12-09 — Answered: exact Cloudflare model ID format

- **Asked:** "what would be the model id?"
- **Answered:** `@cf/openai/gpt-oss-20b` (default) / `@cf/openai/gpt-oss-120b` (escalation) for `/ai/v1/chat/completions`. Exact string, `@cf/` prefix mandatory, no `-instruct` suffix; goes in the JSON body, not the path.
- **Live-verified error map on the user's account:**
  - `@cf/openai/gpt-oss-20b` → 200 OK
  - `openai/gpt-oss-20b` (no `@cf/`) → **402 code 2021** "Insufficient unified billing credits" (treated as AI Gateway passthrough, not a model error)
  - `@cf/gpt-oss-20b`, `gpt-oss-20b`, `@cf/openai/gpt-oss-20b-instruct` → 400 code 5007 "No such model"
- **Discovery method given:** `GET /client/v4/accounts/{id}/ai/models/search?per_page=100` + jq filter `.task.name=="Text Generation"` (because `/ai/v1/models` is 405).
- **Error cheat sheet:** 5007 = bad ID, 5035 = paid-only model, 2021 = missing `@cf/` prefix, 7001 = wrong method on path.
- **Changed:** this file + temp-dir handoff. No code.
- **Current state:** idle. Proxy scaffold offer still open.
- **Next steps:** none pending; user may still rotate the `cfut_` token.

## 2026-12-09 — Answered: tracking Workers AI usage (neurons)

- **Asked:** how to track Workers AI usage.
- **Verified GraphQL schema via introspection:** dataset `aiInferenceAdaptiveGroups`; group fields = `count`, `dimensions`, `sum`, `confidence`; sum field is **`totalNeurons`** (querying `sum { neurons }` fails: "unknown field"). Usable dimensions: `date`, `datetimeHour`, `datetimeFifteenMinutes`, `modelId`, `errorCode`, `requestSource`, `tag`, `neurons`, `inferenceTimeMs`, `requestBytesIn/Out`.
- **Blocker found live:** the user's `cfut_` token returns `not authorized for that account` (`code: authz`) on `aiInferenceAdaptiveGroups` — it lacks **Account Analytics: Read**. Same query should work with that permission added.
- **No REST usage endpoint:** `GET /accounts/{id}/ai/usage` and `/ai/neurons` both 404 (`code 10404`). Dashboard or GraphQL only.
- **Per-request usage confirmed:** chat completions return `usage.neurons` (1.78 neurons for a 68-in/20-out call), including in each SSE chunk.
- **Recommended metering:** `usage.neurons` → Analytics Engine data point + KV daily counter (expirationTtl 172800) → 429 gate above ~9,000 neurons; Cron Trigger alerts at 50/80/95%. 10k resets 00:00 UTC; no platform hard cap exists.
- **Cost spread highlighted:** 14 neurons (gpt-oss-20b low) vs 47 (120b) vs 267 (qwen3.8-27b) per comparable task.
- **Changed:** this file + temp-dir handoff. No repo code.
- **Current state:** idle; offer open to build metering into the proxy scaffold.

## 2026-12-09 — Is @cf/qwen/qwen3.8-27b free? (answer: yes, but costly)

- **Asked:** whether `@cf/qwen/qwen3.8-27b` is a free "powerful" model.
- **Verified:** HTTP 200 on the user's free-plan account; not on Cloudflare's paid-only list. Short answer (200 max_tokens) in **1.39 s**.
- **Cost profile:** 0.45/M input, 3.2/M output vs gpt-oss-20b's 0.2/0.3 → ~10.7x output price. Measured on the same TS `chunk<T>` task: **267 neurons vs 14** for gpt-oss-20b (19x). ~37 requests/day on a 10k neuron budget.
- **Quality/speed reality:** at 900 max_tokens it hit `finish_reason: length` after 21.9 s with only 97 chars of code; at 2000 max_tokens it exceeded 2 minutes (slow long-form decode, not broken). gpt-oss-120b did the same task correctly in 5.2 s / 47 neurons.
- **Recommendation:** keep gpt-oss-20b (+ `reasoning_effort: "low"`) as the agent default, gpt-oss-120b for hard turns; use qwen3.8-27b only for short one-shot prompts.
- **Reusable trick documented:** 1-token probe → 200 = usable on plan, 402/5035 = paid-only.
- **Tooling note:** this runtime has no `AbortController`/timers, so long-running HTTP probes must go through `curl --max-time` in the shell tool.
- **Changed:** this file + temp-dir handoff. No repo code.
- **Current state:** idle.
## 2026-12-11 — LAN sweep: which physical machines are up after the restart

- **Asked:** after restarting all machines, check which *physical* machines (not VMs) are up.
- **Method:** full `192.168.0.0/24` ICMP sweep from this Mac (`192.168.0.9`) → `arp -an` for hosts that answer ARP but not ICMP → TCP/22 + SSH banner on every known host → K3s cross-check `kubectl get nodes -o wide` → DMI `sys_vendor`/`product_name` on each Linux node.
- **Up — 5 physical Windows:** HP-1 `.103` (`DESKTOP-32DRFM7`, HP EliteBook 840 G3, reached over the `hp-1` reverse tunnel; no ICMP by design), DELL-1 `.123` (OpenSSH_for_Windows_7.7), HP-2 `.122` and Lenovo `.170` and Fujitsu `.75` (all OpenSSH_for_Windows_9.5; `.75` blocks ICMP but answers 22).
- **Up — 8 physical Linux:** nuc `.21`, kubernetes1 `.19`, kubernetes2 `.20`, kubernetes3 `.22`, kubernetes4 `.23`, kubernetes5 `.24`, kubernetes6 `.25`, kubernetes8-debian `.27`. All `Ready` in K3s; DMI confirmed real hardware (FUJITSU Q520, Pentino, GIGABYTE BSi3, Dell OptiPlex 9020, Acer XC-605, …).
- **Up — NAS** `.128` (QNAP) and **switch** `.99` (Netgear GUI on 80).
- **`.28` is not a second machine:** same ed25519 host key as `.27` → `kubernetes8-debian` is dual-homed. `diagrams/homelab_architecture.drawio` still labels it `.28`; `homelab-nodes.json` says `.27`.
- **Down / absent:** `server-236` `.236` (VM on HP-1) — no ICMP, ARP incomplete, `NotReady` in K3s. HP-1 itself is up, so the guest, not the host, is the problem. `kubernetes7` stays decommissioned.
- **Phones/IoT seen:** `.97` Redmi (Xiaomi OUI), `.213` iPhone (62078 open), `.234`/`.222` handsets, `.111` stale ARP (no answer).
- **Also noticed:** kubernetes1–6 and kubernetes8 are `Ready,SchedulingDisabled` (still cordoned from the shutdown run); only nuc and server-252 are schedulable.
- **Changed:** this file + temp-dir handoff. No repo code.
- **Next steps:** if server-236 should be back, start the Hyper-V guest on HP-1, then follow `server-236-k3s-repair/SKILL.md` only if it returns with an etcd cluster-ID mismatch.
## 2026-12-11 — K3s cluster back to all-Ready after the restart

- **Asked:** work until the whole k3s cluster is ready.
- **Uncordoned** kubernetes1–6 and kubernetes8-debian (still cordoned from the shutdown run). All went `Ready` at once. The large Pending queue then drained by itself: Longhorn instance-managers rescheduled and volume attaches completed.
- **server-236 was off, not broken.** It is the Hyper-V guest `Ubuntu` on HP-1 — its adapter MAC `00155D00782E` matches `00:15:5D:00:78:2E` in `homelab-nodes.json`. No ICMP, ARP incomplete, port 22 closed.
- **Power-on first failed:** `Start-VM` → "Not enough memory ... 8192 megabytes". HP-1 has 15.9 GB total, 7.5 GB free with the CAP lab VMs running, and the guest had 8 GB **static** memory.
- **Fix:** `Set-VMMemory -VMName Ubuntu -DynamicMemoryEnabled $true -StartupBytes 4GB -MinimumBytes 2GB -MaximumBytes 8GB`, then `Start-VM`. Guest booted to SSH in ~5 s.
- **No etcd fork this time:** `/etc/systemd/system/k3s.service.env` was 83 bytes with `K3S_URL=https://192.168.0.21:6443` and `K3S_TOKEN_FILE`; zero "cluster ID mismatch" lines in the journal. `etcdctl member list` on nuc already showed a **new** member `server-236-1c3526e1` with `nuc-1e55bd21` and `server-252-ce9cd7df`. So `server-236-k3s-repair` (archive-and-rejoin) was **not** needed — only power-on plus warm-up.
- **Longhorn:** `longhorn-csi-plugin-2rs25` on kubernetes8-debian crashlooped ("Still connecting" to `/csi/csi.sock`) until its `instance-manager` returned, then went 3/3 on its own. Volume `pvc-3784f169` stayed `degraded`: its third replica on kubernetes6 was `stopped`. Deleting that replica CR made Longhorn build a fresh replica on kubernetes8-debian; volume `healthy` in ~60 s.
- **Verified:** 10/10 nodes `Ready`; `/readyz` = `ok`; etcd endpoints .21/.236/.252 all `true`; 153 Running + 2 Completed pods, **zero** Pending/CrashLoop; all 4 attached Longhorn volumes `healthy`; registry `http://192.168.0.236:5000/v2/` returns `{}`.
- **Expected, not faults:** Longhorn node `server-236`/`server-252` show `READY=False (ManagerPodMissing)` — the longhorn-manager DaemonSet has no toleration for `node-role.kubernetes.io/master:NoSchedule`, so only 7 nodes are desired; those two also miss `cryptsetup`/`dm_crypt`. Minimal-mode workloads (ai, iiqstack, netbox, immich-server, uptime-kuma, …) stay `0/0` by design. `argocd/bgd-app` is `OutOfSync/Missing`.
- **Changed:** HP-1 VM `Ubuntu` memory config (dynamic 2–8 GB, start 4 GB), this file, temp-dir handoff. No repo code.
- **Next steps:** if the guest must be 8 GB static again, free memory on HP-1 first; delete or resync the orphan `bgd-app` Application; run `Start-K3sHomelab.ps1 -Minimal` to scale the minimal-mode apps back up.
## 2026-12-11 — Guest power-on built into Start-K3sHomelab.ps1

- **Asked:** add the server-236 memory handling to `Start-K3sHomelab.ps1`, so it sets dynamic memory on the HP-1 guest before it starts it, so the next reboot does not leave server-236 off.
- **Registry:** `WindowsLab/homelab-nodes.json` — `server-236` gained a `hypervisor` block (`sshHost: hp-1`, `vmName: Ubuntu`, 4096 MB startup, 2048–8192 MB dynamic, 30 s auto-start delay). No node, VM name or memory value is written into a script.
- **Module:** `WindowsLab/HomelabNodes.psm1` — new `Get-HypervisorGuestNode` (exported) returns registered guests plus their host/VM/memory data.
- **Script:** `WindowsLab/Start-K3sHomelab.ps1` — new preflight before the etcd check. It runs `Invoke-HypervisorGuestStart` over `ssh hp-1`: if the node is already Ready it does nothing; otherwise it checks the VM state, sets dynamic memory **only while the VM is off**, sets `AutomaticStartAction Start` so the guest comes back with HP-1, runs `Start-VM`, then waits up to 300 s (`-GuestReadyTimeoutSeconds`) for the node to be Ready. New opt-out `-SkipGuestPowerOn`. The remote script travels as `-EncodedCommand` (base64) because inline `-Command` quoting breaks over this ssh setup. Run plan line and `.NOTES` safety text updated (the script now powers on this one guest, never off).
- **Doc:** `docs/homelab/how-to-manage-homelab-power.md` step 2 and the flag table now describe the guest preflight and its two flags.
- **Checked:** parse OK for both PowerShell files; `homelab-nodes.json` parses; `Get-HypervisorGuestNode` returns the expected 8 fields; PSScriptAnalyzer shows only the three pre-existing warnings (lines 2310/2523/2540). The real function ran over `ssh hp-1` against the running guest: `state=Running dynamic=True memory=2048-8192 MB startup=4096 MB automaticStart=Start`. Full `Start-K3sHomelab.ps1 -DryRun` exited 0 and printed `Guest power-on - 1 registered Hyper-V guest(s)` / `server-236 is already Ready ... left untouched`.
- **Not checked:** the memory-set branch itself (VM off). It needs a stopped guest, and stopping a live control-plane member was not an option. The same `Set-VMMemory` command was verified by hand earlier today when it brought server-236 back.
- **Changed:** `WindowsLab/homelab-nodes.json`, `WindowsLab/HomelabNodes.psm1`, `WindowsLab/Start-K3sHomelab.ps1`, `docs/homelab/how-to-manage-homelab-power.md`, this file + temp-dir handoff. Nothing committed.
- **Current state:** 10/10 nodes Ready; guest `Ubuntu` on HP-1 keeps its dynamic memory and now has `AutomaticStartAction Start`.
## 2026-12-11 — Committed the guest power-on work

- **Asked:** commit all changes.
- **Committed** `df8bf16 feat(homelab): start the server-236 guest with dynamic memory first`. It holds the guest power-on preflight (`Start-K3sHomelab.ps1`, `HomelabNodes.psm1`, `hypervisor` block in `homelab-nodes.json`), the power-runbook doc update, and the work that was already in the tree: the HP-1 tunnel checker (boot supervisor + watchdog tasks), the AD lab 2026-12-09 notes, the imported `voebbradar` TUI sources, `progress.md`, and the `.gitignore` rules for `voebbradar/venv/` and `voebb_config.json`. 12 files, +1881/-26. No push.
- **Checked:** `git log --oneline -3` shows the commit on `main`; `git status --short` was empty right after the commit. `voebbradar/venv` (158 MB) stayed out of the commit.
- **Current state:** clean tree apart from this new entry. Cluster unchanged: 10/10 nodes Ready.
