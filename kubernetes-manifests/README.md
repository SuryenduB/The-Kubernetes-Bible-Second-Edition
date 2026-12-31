# Kubernetes Manifests for Multi-Node K3s Cluster

This directory contains Kubernetes manifests for a 9–11-node K3s homelab cluster (control-plane `nuc` + workers; see `../WindowsLab/homelab-nodes.json` for the node source of truth). All manifests are organized per application/namespace and aggregated via `kustomization.yaml`.

## Directory Structure

```
kubernetes-manifests/
├── kustomization.yaml              # Top-level Kustomization — aggregates all apps
├── iiq-stateful.yaml               # iiqstack ns (IIQ, LDAP, ActiveMQ, MSSQL, Mailpit, etc.)
├── iiq-serviceaccount.yaml         # iiqstack ServiceAccount
├── iiq misc/                       # iiqstack extras: init job, iiq Deployment/Service, HA ref, recovery README
├── base/
│   └── ollama-deployment.yaml      # ai ns (Ollama, Open WebUI, PVCs, ingress)
├── linguacafe/                     # linguacafe ns (webapp, MariaDB, Redis, netpols)
├── media/                          # media ns (books, photos, file sharing, DB explorer)
│   ├── kustomization.yaml
│   ├── audiobookshelf.yaml
│   ├── calibre-web-with-importer.yaml
│   ├── chaptarr.yaml                 # Audiobook/eBook manager (Readarr fork)
│   ├── immich.yaml                 # Photos: server, ML, Valkey, pgvector Postgres
│   ├── immich-pdb.yaml
│   ├── immich-db-backup.yaml       # nightly pg_dump to NAS + restore check
│   ├── flick.yaml                  # File sharing: Go API, web, Caddy, Postgres
├── homepage/
│   └── homepage.yaml               # homepage ns (gethomepage dashboard + ConfigMap + Tailscale svc)
├── cloudflare/                     # cloudflare ns + gates (public access via Tailscale Funnel, standalone apply)
│   ├── README.md                   # public-exposure guide: gate, Funnel setup, historical Cloudflare post-mortems
│   ├── cloudflared.yaml            # shared ns + ServiceAccount + empty RBAC Role
│   ├── quick-tunnel-audiobookshelf.yaml # secondary/backup Cloudflare Quick Tunnel -> ABS gate (ephemeral URL)
│   ├── quick-tunnel-kuma.yaml      # secondary/backup Cloudflare Quick Tunnel -> Kuma gate (ephemeral URL)
│   ├── funnel-ingress.yaml         # LIVE: Tailscale Funnel Ingresses -> ABS + Kuma auth proxies (public, gated)
│   ├── abs-gate.py                 # gate source: login form + HMAC session cookies
│   ├── render-abs-auth-proxy.py    # renders the manifest from source; --check fails if stale (CI)
│   ├── abs-auth-proxy.tmpl         # manifest skeleton with a gate-code placeholder
│   ├── abs-auth-proxy.yaml         # LIVE: GENERATED from the two files above - do not hand-edit
│   ├── kuma-gate.py                # Kuma gate source (mirror of abs-gate.py; shared password, own session domain)
│   ├── render-kuma-auth-proxy.py   # renders kuma-auth-proxy.yaml from source; --check fails if stale (CI)
│   ├── kuma-auth-proxy.tmpl        # manifest skeleton with a gate-code placeholder
│   ├── kuma-auth-proxy.yaml        # LIVE: GENERATED, applies to monitoring ns - do not hand-edit
│   └── permanent-tunnel-homepage.yaml  # standby: named tunnel, needs token + a domain
├── monitoring/                     # monitoring ns (observability + notifications)
│   ├── kustomization.yaml
│   ├── beszel-hub.yaml
│   ├── beszel-agent.yaml
│   ├── uptime-kuma.yaml (+ monitors, sync)
│   ├── dozzle.yaml
│   └── gotify.yaml                      # push notifications
├── server-management/              # server-management ns (RemotePower)
├── longhorn-backup/                # longhorn-system platform config
│   ├── kustomization.yaml
│   ├── 01-backup-target-settings.yaml
│   ├── 02-recurring-jobs.yaml      # snapshot-frequent (retain 4) + backup-daily
│   ├── 03-filesystem-trim-optional.yaml
│   ├── 04-node-failure-resilience.yaml
│   ├── 05-storage-reserve.yaml     # disk reserve 20%
│   └── 06-storageclass-r1.yaml     # single-replica class for lightweight data
├── tailscale-proxyclass.yaml       # Platform: Tailscale ProxyClass CRD
├── registry-fixer.yaml              # Platform: DaemonSet that fixes /etc/containers/registries.conf
├── mssql-fixer.yaml                # Operational: MSSQL permission fixer Job
├── mssql-wipe.yaml                 # Operational: MSSQL data wipe Job
├── keycloak.yaml                   # Future: Keycloak deployment (not yet deployed)
├── keycloak-ingress.yaml           # Future: Keycloak ingress
├── namespace-keycloak.yaml         # Future: Keycloak namespace
└── docker-compose.yaml             # Reference: original docker-compose for IIQ stack
```

## Applications (Live on Cluster)

| # | Namespace | App | Manifest |
|---|-----------|-----|----------|
| 1 | `ai` | Ollama + Open WebUI | `base/ollama-deployment.yaml` |
| 2 | `linguacafe` | LinguaCafe (reading app + MariaDB + Redis) | `linguacafe/` |
| 3 | `iiqstack` | SailPoint IdentityIQ + LDAP + ActiveMQ + MSSQL + Mailpit | `iiq-stateful.yaml` (+ `iiq misc/` for init job & recovery docs) |
| 4 | `media` | AudioBookshelf (LAN `http://192.168.0.21:30080`, Tailscale `http://audiobookshelf.tail35421d.ts.net`, public via Funnel + Cloudflare backup gates), Calibre-Web, Chaptarr, Immich, Flick | `media/` + `cloudflare/abs-auth-proxy.yaml` + `cloudflare/funnel-ingress.yaml` |
| 5 | `homepage` | gethomepage dashboard (tailnet only; ungated so never Funnel-published) | `homepage/homepage.yaml` |
| 6 | `monitoring` | Beszel, Uptime Kuma (also public via Funnel + Cloudflare backup gates), Dozzle, Gotify | `monitoring/` + `cloudflare/kuma-auth-proxy.yaml` + `cloudflare/funnel-ingress.yaml` |
| 7 | `server-management` | RemotePower | `server-management/` |
| 8 | `netbox` | NetBox (DCIM/IPAM + PostgreSQL + Redis + Worker) | `netbox/` | `netbox.tail35421d.ts.net` |

## Deployment

```bash
# Apply everything at once
kubectl apply -k ./kubernetes-manifests

# Or apply individual apps
kubectl apply -f kubernetes-manifests/iiq-stateful.yaml
kubectl apply -k ./kubernetes-manifests/media
kubectl apply -f kubernetes-manifests/base/ollama-deployment.yaml
```

## Tailscale Access

Web services are exposed on the Tailnet via the Tailscale Kubernetes Operator. Each Service that should be reachable gets these annotations:

```yaml
annotations:
  tailscale.com/expose: "true"
  tailscale.com/proxy-class: "tailscale-proxy"
  tailscale.com/hostname: "my-app"
```

## Public Access (Dual-path: Tailscale Funnel primary + Cloudflare backup -> gates)

As of 2026-12-31 (19:15), two independent public technologies run side by side
at $0 into the same password-gated auth proxies: **Tailscale Funnel** is the
stable primary (`cloudflare/funnel-ingress.yaml`), and **Cloudflare Quick Tunnels**
(`quick-tunnel-audiobookshelf.yaml`, `quick-tunnel-kuma.yaml`, restored on owner
request) run alongside it as a secondary backup to the same ABS and Kuma gates.
Cloudflare backup URLs rotate on pod restart and can rot at the edge — check them
with `WindowsLab/Get-CloudflareTunnelUrls.ps1 -Verify` (unset proxy env vars on
this Mac first). Both Funnel endpoints and their gate proxies use stable names:

- `https://abs-gate.tail35421d.ts.net` → `abs-auth-proxy` (`media`)
- `https://kuma-gate.tail35421d.ts.net` → `kuma-auth-proxy` (`monitoring`)

`homepage` is **never** published to Funnel (it has no authentication). Public
Funnel requires the tailnet ACL policy to grant `nodeAttrs` `funnel` to `tag:k8s`
(`autogroup:member` alone excludes tagged devices); added to the tailnet policy on
2026-12-31. Auth proxy nginx configs resolve their upstream per request via
`resolver 10.43.0.10` so a CoreDNS outage causes a 502, not an nginx crashloop.

```bash
# Deploy gates and Funnel ingresses (from kubernetes-manifests/)
kubectl apply -f cloudflare/abs-auth-proxy.yaml               # ABS gate (generated; see below)
kubectl apply -f cloudflare/kuma-auth-proxy.yaml              # Kuma gate (generated; monitoring ns)
kubectl apply -f cloudflare/funnel-ingress.yaml               # Primary: public Funnel -> password-gated proxies

# Optional secondary backup path (Cloudflare Quick Tunnels, gated origins only)
kubectl apply -f cloudflare/cloudflared.yaml
kubectl apply -f cloudflare/quick-tunnel-audiobookshelf.yaml -f cloudflare/quick-tunnel-kuma.yaml

# Regenerate a gate manifest after editing its source (.py or .tmpl)
cd cloudflare && python3 render-abs-auth-proxy.py && kubectl apply -f abs-auth-proxy.yaml
cd cloudflare && python3 render-kuma-auth-proxy.py && kubectl apply -f kuma-auth-proxy.yaml

# Permanent named Cloudflare tunnel (needs token AND a domain you own; standby manifest)
kubectl apply -f cloudflare/permanent-tunnel-homepage.yaml
```

`abs-auth-proxy.yaml` and `kuma-auth-proxy.yaml` are **generated**. The `.py` files
are the gate source and the `.tmpl` files the skeleton; run the matching
`python3 render-*.py` after editing either. `--check` exits non-zero when the
committed manifest is stale, which is the CI hook. The rendered Deployment
carries a `gate-sha256` pod annotation so a code change actually rolls the pods —
ConfigMap updates alone do not.

The `cloudflare/` manifests are intentionally NOT part of the top-level `kustomization.yaml`.

## Storage

- **Longhorn** — default dynamic provisioning for stateful workloads (Postgres, MariaDB, MSSQL, etc.)
- **Longhorn `longhorn-r1`** — single-replica class for lightweight, rebuildable data (see `longhorn-backup/06-storageclass-r1.yaml`); default disks reserve 20% (`05-storage-reserve.yaml`)
- **NFS** (`storageClassName: nfs-nas`) — Synology NAS at `192.168.0.128` for large media libraries (audiobooks, e-books, Ollama models)
- **Static PVs** — NFS-backed PersistentVolumes with explicit `claimRef` bindings for Audiobookshelf and Calibre

## Configuration

- Secrets containing plaintext credentials are checked into the repo (homelab context).
- Replace `REPLACE_ME` placeholders with real values before deploying.
- Ensure PersistentVolumeClaims are properly configured for stateful services.
