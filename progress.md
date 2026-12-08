# Progress

Durable per-turn trail for this workspace. Newest entry first. Policy: AGENTS.md → "Per-turn bookkeeping".

## 2026-12-08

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
