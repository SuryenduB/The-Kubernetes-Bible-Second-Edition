# AGENTS.md

This repo is two things: Packt "Kubernetes Bible 2e" chapter examples (`Chapter01/`–`Chapter21/`) plus a live 9–11-node K3s homelab (`kubernetes-manifests/`, `WindowsLab/`, `terraform/`, `docs/`). Chapters are standalone examples — don't treat the repo as one buildable app. There is no root build/test/lint; root `package-lock.json` is empty.

## Per-turn bookkeeping (every response)

- **progress.md:** every turn, update `progress.md` at the repo root (create it if missing) with a dated entry: what was done, what changed, current state, next steps. It is the durable trail across sessions.
- **handoff:** every response, write a handoff for a fresh agent using the `handoff` skill (`skills/handoff/SKILL.md`): save it to the OS temp directory (never the workspace), include a "Suggested skills" section, reference existing artifacts by path instead of duplicating them, and redact secrets (no passwords, keys or PII).

## Manifests: `kubernetes-manifests/`

- Deploy: `kubectl apply -k ./kubernetes-manifests` (top-level `kustomization.yaml` aggregates all apps). Per-app: `kubectl apply -f <file>` or `kubectl apply -k ./kubernetes-manifests/media|monitoring|longhorn-backup`.
- Full app/namespace map lives in `kubernetes-manifests/README.md` — read it before adding workloads.
- Tailscale exposure goes on the **Service**, never Ingress (see `k3s-tailscale-proxy/SKILL.md`): `tailscale.com/expose: "true"`, `tailscale.com/proxy-class: "tailscale-proxy"`, `tailscale.com/hostname: "<name>"`.
- Storage: Longhorn default; `longhorn-r1` single-replica class for rebuildable data; NFS `nfs-nas` on Synology `192.168.0.128` for media/Ollama models. Static NFS PVs use explicit `claimRef` — don't remove it.
- Disk-pressure reclaim (Longhorn orphans, image prune, journald caps, registry-recoverability proof, additive-vs-not measurement rules): `k3s-storage-cleanup/SKILL.md`.
- Secrets with plaintext creds are intentionally checked in (homelab scope). Replace `REPLACE_ME` before applying; never "fix" this by deleting secrets.

## Homelab power: `WindowsLab/`

`WindowsLab/` holds **two unrelated projects** — K3s power tooling and an AD/IAM lab. See `WindowsLab/README.md`.

- `WindowsLab/homelab-nodes.json` is the single source of truth for nodes/SSH users/safety flags. Never hardcode node lists.
- `kubernetes7` was decommissioned on 2026-10-17 (broken power switch — a power-off was unrecoverable; owner decision) and is removed from `homelab-nodes.json`; it no longer participates in the cluster or in any startup/shutdown target list. `nuc`/`server-236`/`server-252` are `neverCordon` (control plane/etcd + local registry host).
- SSH usernames are case-sensitive: `suryendub` on Ubuntu workers/`nuc`/`server-252` (lowercase verified live 2026-10-17), `SuryenduB` (capital S) only on `server-236`.
- Bring-up: `pwsh -File WindowsLab/Start-K3sHomelab.ps1 -DryRun` first, then `-RepairStorage`; watch `kubectl get nodes -w` then `kubectl get pods -A`. Shutdown must run detached: `pwsh -File WindowsLab/shutdown_homelab.ps1 -Force > shutdown.log 2>&1 < /dev/null &`. Rehearse with `-DryRun`, check creds with `-VerifyCredentials -Force`.
- Embedded etcd: after the 2026-10-17 post-shutdown recovery, all three members (nuc leader, server-236, server-252) sit in ONE lineage after stale forks were archived + rejoined via `K3S_URL` (procedure in the power runbook; `etcdctl` on nuc). Never leave one etcd member running while the other two reboot — that forks the lineage and a node shows as permanently `NotReady` until the archive-and-rejoin surgery is repeated.
- `server-236` stuck `activating`/NotReady with etcd "cluster ID mismatch" or an empty `k3s.service.env`: use `server-236-k3s-repair/SKILL.md` (archive-and-rejoin; treat as lineage, never as networking).
- Health check: `Test-K3sClusterHealth.ps1` at repo root. Runbooks: `docs/homelab/how-to-manage-homelab-power.md`, `docs/operations/`.

## AD/IAM lab: `WindowsLab/AutomatedLabAD.ps1` + `WindowsLab/README.md`

Two **independent** AutomatedLab/Hyper-V environments — do not merge them. `IAMLab` (`lab.local`) on DELL-1 `.123`; `Lab0` (`mim.com`) on HP-1 `.103`. Full topology, verification evidence and caveats: `WindowsLab/README.md`.

- **HP-1 is `.103`** (wired, DHCP); it also has `.120` on Wi-Fi, currently disconnected. **`.236` is NOT HP-1** — it's the K3s node `server-236`, a Hyper-V guest on HP-1, so it drops off the LAN whenever HP-1 is off. `HP-2` is `.122`, `DELL-1` is `.123`.
- **`10.250.250.0/24` CrossHost is the only working inter-host path.** Routing `192.168.100.0/24` ↔ `192.168.11.0/24` via RRAS/static routes was tried and abandoned. CrossHost NICs on the DCs have **no default gateway** on purpose — don't add one.
- `10.250.250.0/24` is a *logical* subnet over the physical `192.168.0.0/24` LAN, not isolated (VLAN is the long-term fix).
- `AutomatedLabAD.ps1` covers only the original DELL-1 build and is **stale on purpose** — the CrossHost NICs were added after `Install-Lab` and cannot be expressed in AL definitions. Don't "fix" the script to match the README.
- **Reach HP-1 with `ssh hp-1`, never with a direct TCP dial.** HP-1's inbound TCP is filtered at the host and the filtering firewall profile is policy-managed (Entra-joined: `netsh advfirewall` and `Set-NetFirewallProfile -PolicyStore ActiveStore` both refuse to change it), so port 22/3389/5985/445 are unreachable even though the host is up and pings over the tailnet. Outbound works, so the design is HP-1 dialing this Mac and holding a reverse tunnel bound on `127.0.0.1:2222`, mapped to `hp-1` in `~/.ssh/config`. **Status 2026-12-06: working.** `ssh -o BatchMode=yes hp-1 "hostname"` returns `DESKTOP-32DRFM7` (~verify with `nc -z 127.0.0.1 2222`). HP-1's key sits in this Mac's `~/.ssh/authorized_keys` restricted to `permitlisten="2222"`, and HP-1's `HP1-ReverseTunnel` AtLogOn task plus a 15-second keepalive loop re-establish the tunnel — verified by `taskkill /F /IM ssh.exe` on HP-1: port closed, reopened, `ssh hp-1` worked again. To rebuild HP-1: `WindowsLab/install-hp1-bootstrap.sh` here, then paste `irm 100.98.66.97:8080/|iex` in HP-1's elevated PowerShell (drive that console with the CRD tab in the foreground — it drops keystrokes otherwise); manual fallback `WindowsLab/hp1-register-key.sh`. Full design, status table and gotchas: `WindowsLab/README.md` §10.
- **Never infer host state from a TCP timeout on this LAN** — a powered-off host times out identically. Check ARP, or the gateway's device list at `http://192.168.0.1` (Vodafone Station, Technicolor `CGA4233DE`).

## Building images without local Docker

Mac has no local `docker`; build in-cluster via `k3s-build <src-dir> <registry/image:tag>` (see `k3s-build.sh`, `k3s-dind-build/SKILL.md`). Private registry is insecure `192.168.0.236:5000` (co-hosted on `server-236`, pinned by `registry-fixer.yaml`).

## Sub-app: `openlingo-debug/`

Separate Next.js 16 / Bun app (Postgres + Drizzle). Commands run there, not at root: `bun install`, `bun run db:up && bun run db:migrate && bun run db:seed`, `bun run dev`. Per-session rules (agent-browser tool, test login `testing@openlingo.dev` / `0P3NL1NG0`) live in `openlingo-debug/AGENTS.md`.

## Links for the owner: Tailscale Serve only

Any link handed over for something running on this computer (preview server, review page, dashboard) must be a **Tailscale** URL — never `localhost`, `127.0.0.1` or a bare `:PORT`. He works across several computers and his phone, so a loopback link is useless to him.

- Publish with `tailscale serve` (e.g. `tailscale serve --bg <port>`), then open the resulting link yourself and confirm it actually loads before sending it.
- **Serve only — never `tailscale funnel` on your own initiative**, even if the link appears not to open. Serve is reachable only within the tailnet; Funnel exposes the service to the entire public internet. "Visible on my phone" and "visible to everyone" are different needs: fix the real cause or ask, and never widen exposure just to make a link work.
- Docs: `tailscale serve` command (https://tailscale.com/kb/1242/tailscale-serve), Tailscale Serve overview (https://tailscale.com/kb/1312/serve).

## Do not commit

`.gitignore` excludes `skills/`, `.gdrive-sync/`, `*-service-account.json` / `*-sa-key.json`, `**/gcloud/**`, `uptime-kuma-credentials.env`, `cred.xml`, tfstate/backups, and logs. Keep homelab creds out of new files outside the existing manifest pattern.
