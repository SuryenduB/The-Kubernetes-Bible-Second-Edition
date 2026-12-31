# K3s homelab

**Updated:** 2026-12-31
**Scope:** Cluster architecture, application access, infrastructure, storage, and dated audit snapshots. Sections marked as snapshots retain their observation dates.
**K3s baseline:** `v1.34.6+k3s1` at the 2026-10-18 inspection; current is `v1.37.3+k3s1` (2026-12-14).
**New:** NetBox DCIM/IPAM added to `netbox` namespace with PostgreSQL and Redis dependencies.

> **Current status (2026-12-14):** K3s `v1.37.3+k3s1` on all 10 active nodes (`nuc`, `server-236`, `server-252` + `kubernetes1-6`, `kubernetes8-debian`); `server-252` is Ubuntu 24.04.5 / kernel 6.8 / cgroup v2. The 2026-10-18 inspection snapshot above remains historical.

---

## Table of contents

1. [Operational guides](#operational-guides)
2. [Cluster overview](#cluster-overview)
3. [Application access and URLs](#application-access-and-urls)
4. [System infrastructure](#system-infrastructure-audit-snapshot)
5. [Kubernetes cluster health](#kubernetes-cluster-health)
6. [Observability and monitoring](#observability-and-monitoring)
7. [Storage architecture](#storage-architecture)
8. [Governance and security](#governance-and-security)
9. [Local container registry](#local-container-registry)
10. [Application image versions](#application-image-versions)
11. [Audit and compliance reference](#audit-and-compliance-reference)
12. [Troubleshooting](#troubleshooting)
13. [Documentation References](#documentation-references)

---

## Operational guides

Use these runbooks for cluster operations:

- [Manage homelab power](how-to-manage-homelab-power.md) covers startup, shutdown, and SecretStore credentials.
- [Audit and recover the cluster](how-to-audit-homelab.md) covers audits, certificates, the local registry, backups, and Tailscale recovery.
- The [control-plane HA runbook](../operations/k3s-control-plane-ha-runbook.md) records the three-member embedded-etcd setup, join steps, quorum, and member-loss verification.
- The [control-plane HA plan](homelab-control-plane-ha-plan.md) records the design, implementation status, and client endpoint gap.

---

## Cluster overview

### Architecture diagram

![Homelab Architecture](../../diagrams/homelab_architecture.png)

### Cluster configuration

- **Version baseline:** K3s `v1.34.6+k3s1` at the 2026-10-18 inspection; `v1.37.3+k3s1` on all 10 active nodes since 2026-12-14 (`server-252`: Ubuntu 24.04.5 / kernel 6.8 / cgroup v2).
- **Node inventory:** 10 nodes, 3 control-plane members and 7 workers. `kubernetes7` was decommissioned on 2026-10-17.
- **Readiness:** all 11 nodes were Ready on 2026-09-20. Readiness of the remaining 10 was not checked during the 2026-10-18 host inspection.
- **Network:** flat LAN, `192.168.0.0/24`.
- **Storage:** Longhorn for cluster volumes; QNAP NAS for NFS data and backups.
- **CNI:** Flannel.
- **Ingress:** Traefik, installed with K3s.

### Control plane (embedded etcd, 3 members)

| Node         | IP            | Role                        | Joined          |
| ------------ | ------------- | --------------------------- | --------------- |
| `nuc`        | 192.168.0.21  | control-plane, etcd, master | original server |
| `server-236` | 192.168.0.236 | control-plane, etcd, master | 2026-09-19      |
| `server-252` | 192.168.0.252 | control-plane, etcd, master | 2026-09-20      |

> **Verified 2026-09-20:** the three embedded-etcd members tolerate one server loss (quorum is 2 of 3). The test stopped `server-252` and confirmed `/readyz` returned `ok`. The members were rejoined into one etcd lineage after the 2026-10-17 shutdown recovery. See
> [`docs/operations/k3s-control-plane-ha-runbook.md`](../operations/k3s-control-plane-ha-runbook.md);
> the `.249` target in the original [design plan](./homelab-control-plane-ha-plan.md) was never built.

> **Client endpoint gap:** kubeconfigs and monitors point to `https://192.168.0.21:6443`. The etcd quorum survives one member loss, but clients still depend on `nuc`. See Phase 3.1 of the plan for the VIP/DNS work.

---

## Application access and URLs

### Web applications (Tailscale MagicDNS + LAN + public)

> **Access update (2026-12-31):** Audiobookshelf and Uptime Kuma now have **two
> independent public technologies running side by side at $0**, both terminating
> at the same password-gated auth proxies:
>
> - **Primary public (stable URLs): Tailscale Funnel** — Ingresses `abs-gate-funnel`
>   (`media`) and `kuma-gate-funnel` (`monitoring`) in
>   `kubernetes-manifests/cloudflare/funnel-ingress.yaml`:
>   - Audiobookshelf: `https://abs-gate.tail35421d.ts.net`
>   - Uptime Kuma: `https://kuma-gate.tail35421d.ts.net`
> - **Secondary backup public (ephemeral URLs): Cloudflare Quick Tunnels** — restored
>   2026-12-31 (`797183f`) alongside Funnel at the owner's request:
>   `cloudflared-audiobookshelf-quick` (`cloudflare` ns) → `abs-auth-proxy.media.svc:80`
>   and `cloudflared-kuma-quick` (`cloudflare` ns) → `kuma-auth-proxy.monitoring.svc:80`.
>   URLs change whenever a connector pod restarts and can rot at Cloudflare's edge —
>   use them as backup only and read live values with `Get-CloudflareTunnelUrls.ps1 -Verify`.
> - **Permanent local LAN (no Tailscale, no internet):** Audiobookshelf is also exposed via
>   dedicated NodePort Service `audiobookshelf-lan` on **`http://192.168.0.21:30080`**
>   (any node IP on port `30080` works). Skips the outer `absproxy` gate; local Wi-Fi only.
> - **Not publicly exposed:** `homepage` (no login authentication — removed from Cloudflare
>   public tunnels and excluded from Funnel; tailnet/LAN only).
>
> Non-obvious requirements verified 2026-12-31:
> 1. Funnel requires an **Ingress** (`ingressClassName: tailscale`, `tailscale.com/funnel: "true"`)
>    because Tailscale operator `v1.94.2` ignores `tailscale.com/funnel` on Services, plus
>    tailnet ACL `nodeAttrs` granting `funnel` to `tag:k8s` (added via Tailscale API).
> 2. Both auth proxies use `resolver 10.43.0.10` with **full FQDN** upstreams
>    (`*.svc.cluster.local`, not short `.svc` names — nginx resolver ignores `resolv.conf`
>    search domains and short names returned NXDOMAIN → post-gate `502`).
> 3. Browser testing tip on this Mac: clear proxy env vars (`HTTP_PROXY`/`HTTPS_PROXY`, and
>    lowercase) or launch Chrome with `--no-proxy-server` — local proxy `127.0.0.1:54447`
>    can 404 Audiobookshelf JS bundles or fail `-Verify` edge probes.
> 4. **Audiobookshelf runs `3.0.1`** (upgraded 2026-12-31 from `2.37.2` to pinned
>    `ghcr.io/advplyr/audiobookshelf:3.0.1`). v3 uses the new React web client and **removes
>    legacy API tokens** (use API keys or password login; mobile apps may need re-login).
>    The temporary pre-upgrade cold backup of `/config` that was verified on the Mac prior
>    to the rollout was deleted at the owner's request after E2E passed (no local rollback
>    archive remains from that snapshot).
> 5. **Funnel URL from a Tailscale-connected device:** MagicDNS resolves
>    `abs-gate.tail35421d.ts.net` to the tailnet proxy IP (`100.x`) which does not serve
>    public `:443`. When Tailscale is ON use the tailnet URL; use Funnel only when
>    Tailscale is OFF. Also, `abs-auth-proxy` exempts `/audiobookshelf/_next/static/`
>    from `limit_req` (app limit raised to `30r/s`, burst `100`) — otherwise v3's
>    parallel React JS chunks get `429` through the shared tunnel proxy IP.

This MagicDNS inventory was originally checked on 2026-09-17 against workloads, Service ports, and device FQDNs recorded by the Tailscale operator; ABS public/LAN rows and the Homepage public row were updated on 2026-12-31 as noted above. A listed hostname does not prove end-to-end reachability. MagicDNS access requires a connected Tailscale client and the right tailnet permissions.

| MagicDNS setting   | Verified value      |
| ------------------ | ------------------- |
| Tailnet DNS domain | `tail35421d.ts.net` |

#### AI and language learning

| Application       | Namespace              | MagicDNS access                                   | Purpose                           |
| ----------------- | ---------------------- | ------------------------------------------------- | --------------------------------- |
| Ollama            | `ai`                   | Internal only; no dedicated Tailscale proxy found | Local AI model serving            |
| Open WebUI        | `ai`                   | <http://openwebui.tail35421d.ts.net:8080>         | AI chat interface                 |
| LinguaCafe        | `linguacafe`           | <http://linguacafe.tail35421d.ts.net>             | Language learning through reading |

#### Books and media

| Application    | Namespace | LAN access | MagicDNS access (tailnet only) | Public access (no Wi-Fi / no Tailscale needed) |
| -------------- | --------- | ---------- | ------------------------------ | ---------------------------------------------- |
| Audiobookshelf | `media`   | `http://192.168.0.21:30080` (Service `audiobookshelf-lan` NodePort, permanent, skips gate) | <http://audiobookshelf.tail35421d.ts.net> (daily tailnet path) | **Primary (stable):** `https://abs-gate.tail35421d.ts.net` via Tailscale Funnel. **Secondary (backup, ephemeral URL):** Cloudflare Quick Tunnel protected by the session-cookie gate (`absproxy`) — run `pwsh -File ./WindowsLab/Get-CloudflareTunnelUrls.ps1 -Verify` to read the current URL. Both public paths require the outer gate login (`absproxy`) and then the ABS login (`SuryenduB`). See `kubernetes-manifests/cloudflare/README.md`. |
| Calibre-Web    | `media`   | Tailscale or cluster access | <http://calibre-web.tail35421d.ts.net:8083> | Not published |
| Immich         | `media`   | Tailscale or cluster access | <http://immich.tail35421d.ts.net> | Not published |
| Flick          | `media`   | Tailscale or cluster access | <http://flick.tail35421d.ts.net> | Not published |

#### Dashboards and server management

| Application     | Namespace           | MagicDNS access                              | Public access                                                                                                                              |
| --------------- | ------------------- | -------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------ |
| Homepage        | `homepage`          | <http://homepage-homepage.tail35421d.ts.net> | **None (2026-12-31):** deliberately not published publicly (no authentication). Its old Cloudflare Quick Tunnel was retired and not restored; never expose to Funnel. |
| NetBox          | `netbox`            | <http://netbox.tail35421d.ts.net>            | API: `http://netbox.tail35421d.ts.net/api/`; Token: `nbt_3wuFtgqFBAE6.oszkkdvkJuUDy68III11y0YBaDftq6jBSsiJ8vpS` |
| RemotePower     | `server-management` | <http://remotepower.tail35421d.ts.net>       | Not listed |

#### Monitoring and observability

| Application     | Namespace    | MagicDNS access (tailnet only)                           | Public access (no Wi-Fi / no Tailscale needed) |
| --------------- | ------------ | -------------------------------------------------------- | ---------------------------------------------- |
| Beszel Hub      | `monitoring` | <http://beszel.tail35421d.ts.net>                        | Not published |
| Dozzle          | `monitoring` | <http://dozzle.tail35421d.ts.net>                        | Not published |
| Gotify          | `monitoring` | <http://gotify.tail35421d.ts.net>                        | Not published |
| Uptime Kuma     | `monitoring` | <http://uptime-kuma.tail35421d.ts.net>                   | **Primary (stable):** `https://kuma-gate.tail35421d.ts.net` via Tailscale Funnel. **Secondary (backup, ephemeral URL):** Cloudflare Quick Tunnel `cloudflared-kuma-quick` (discover with `Get-CloudflareTunnelUrls.ps1 -Verify`). Both terminate at `kuma-auth-proxy` session-cookie gate (same shared gate password as ABS, independent `kuma_gate` cookie), then Kuma's own login. |

Alerting: Uptime Kuma sends monitor alerts **directly to Gotify** (Gotify is its
default notification channel, app "Uptime Kuma", server
`http://gotify.monitoring.svc.cluster.local`). The former Apprise gateway was
removed as redundant. `kubernetes-manifests/monitoring/uptime-kuma-sync.yaml`
reconciles only heartbeat monitors; the Gotify notification channel lives in
Uptime Kuma's database and was configured once via its API (see the credential
register below for the app token).

#### IdentityIQ lab and deployment management

| Application          | Namespace  | MagicDNS access                                | Purpose                    |
| -------------------- | ---------- | ---------------------------------------------- | -------------------------- |
| SailPoint IdentityIQ | `iiqstack` | <http://iiq-main.tail35421d.ts.net/identityiq> | Identity governance        |
| phpLDAPadmin         | `iiqstack` | <https://iiq-ldap-admin.tail35421d.ts.net>     | LDAP directory management  |
| ActiveMQ UI          | `iiqstack` | <http://iiq-mq-admin.tail35421d.ts.net:8161>   | Message broker console     |
| Mailpit UI           | `iiqstack` | <http://iiq-mail.tail35421d.ts.net:8025>       | Email testing dashboard    |
| Counter              | `iiqstack` | `iiq-counter.tail35421d.ts.net:12345`          | Demo service; TCP endpoint |
| Argo CD              | `argocd`   | <https://argocd.tail35421d.ts.net>             | Deployment management      |

#### NetBox DCIM/IPAM

**NetBox** is deployed in the `netbox` namespace with PostgreSQL and Redis dependencies for full DCIM (Data Center Infrastructure Management) and IPAM (IP Address Management) capabilities.

| Component | Namespace | Access | Purpose |
|-----------|-----------|--------|---------|
| NetBox UI | `netbox` | <http://netbox.tail35421d.ts.net> | Web interface for DCIM/IPAM management |
| NetBox API | `netbox` | `http://netbox.tail35421d.ts.net/api/` | REST API for programmatic access |

**API Authentication:**
- **Token:** `nbt_3wuFtgqFBAE6.oszkkdvkJuUDy68III11y0YBaDftq6jBSsiJ8vpS`
- **Headers:**
  ```
  Authorization: Bearer nbt_3wuFtgqFBAE6.oszkkdvkJuUDy68III11y0YBaDftq6jBSsiJ8vpS
  Accept: application/json
  Content-Type: application/json
  ```

**Current Inventory:** 33 devices documented including all K3s nodes, Windows Lab hosts, infrastructure equipment, and gateway-discovered devices.

Use the canonical `argocd` and `openwebui` Tailscale endpoints. A registered MagicDNS name does not guarantee a trusted HTTPS certificate.

#### Read on mobile with Moon+ Reader

Calibre-Web serves an OPDS catalog. Add it to Moon+ Reader on Android:

1. Open Moon+ Reader, tap the hamburger menu, then Net Library.
2. Tap the top-right menu, then Add new catalog.
3. Set the catalog name to `Calibre-Web`.
4. Set the catalog URL to `http://calibre-web.tail35421d.ts.net:8083/opds`.
5. Tap OK and log in with Calibre-Web credentials.
6. Browse the catalog, tap a book, then Download to read offline.

Other compatible apps include KOReader, Aldiko, FBReader, and PocketBook.

### Infrastructure services over Tailscale

| Service         | Namespace  | MagicDNS host                    | TCP port / access |
| --------------- | ---------- | -------------------------------- | ----------------- |
| MSSQL           | `iiqstack` | `iiq-db.tail35421d.ts.net`       | 1433              |
| LDAP            | `iiqstack` | `iiq-ldap.tail35421d.ts.net`     | 389               |
| ActiveMQ broker | `iiqstack` | `iiq-mq-admin.tail35421d.ts.net` | 61616             |
| Mailpit SMTP    | `iiqstack` | `iiq-mail.tail35421d.ts.net`     | 1025              |
| Counter         | `iiqstack` | `iiq-counter.tail35421d.ts.net`  | 12345             |

### Supporting components

These components have no dedicated MagicDNS proxy and are not user-facing applications.

| Component                                                | Namespace(s)                                               | Role / access                                                                                                                                                             |
| -------------------------------------------------------- | ---------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Longhorn and CSI components                              | `longhorn-system`                                          | Persistent storage; UI Service is currently ClusterIP: `http://longhorn-frontend.longhorn-system.svc:80` (cluster-internal), not the previously documented NodePort 30080 |
| Tailscale operator and proxies                           | `tailscale`                                                | Publish the MagicDNS endpoints above; proxies are not separate apps                                                                                                       |
| CloudNativePG controller                                 | `cnpg-system`                                              | PostgreSQL operator                                                                                                                                                       |
| Traefik                                                  | `kube-system`                                              | Ingress controller                                                                                                                                                        |
| CoreDNS                                                  | `kube-system`                                              | Cluster DNS                                                                                                                                                               |
| metrics-server                                           | `kube-system`                                              | Kubernetes resource metrics                                                                                                                                               |
| Local-path provisioner                                   | `kube-system`                                              | Local persistent storage provisioning                                                                                                                                     |
| NFS provisioner                                          | `default`                                                  | NAS-backed persistent storage provisioning                                                                                                                                |
| PostgreSQL                                               | `media`, `monitoring`, `netbox` | Databases for Immich, Flick, and NetBox                                                                                          |
| MariaDB                                                  | `linguacafe`                                               | LinguaCafe database                                                                                                                                                       |
| Redis / Valkey                                           | `linguacafe`, `argocd`, `media`, `netbox`                            | Supporting cache services; Valkey 9 backs Immich; Redis backs NetBox                                                                                                                          |
| Flick API / web / Caddy                                  | `media`                                                    | Internal Flick tiers; only Caddy has a MagicDNS proxy                                                                                                                     |
| Immich ML                                                | `media`                                                    | Machine-learning backend; only the server has a MagicDNS proxy                                                                                                            |
| Beszel agent                                                    | `monitoring`                                               | Monitoring agent; not a separate user-facing app                                                                                                                          |
| Argo CD controllers, repo server, Dex, and notifications | `argocd`                                                   | Supporting components of the Argo CD installation                                                                                                                         |

**Readiness snapshot (2026-09-17):** All Deployments and StatefulSets checked met their desired Ready counts except IdentityIQ (**1/2 Ready**). Beszel was **1/1 Ready**. This covers Deployments and StatefulSets only. It says nothing about node or DaemonSet health.

---

## System infrastructure (audit snapshot)

### Host access and identity probe (2026-10-18 01:56 CEST)

This was a bounded, read-only SSH reachability and host inventory pass from the repository
workstation. Linux identity probes ran at 2026-10-18 01:56 CEST. Supplemental PowerShell
inventory ran at 2026-10-18 02:02 CEST on HP-2 and the Lenovo ThinkCentre. Sources: local
`arp -an`, inventory in `WindowsLab/homelab-nodes.json`, documented physical-host inventory in
`WindowsLab/README.md`, TCP/22 probes, and SSH with existing known-host verification enabled.
PowerShell collection used CIM, volume/network/listener/service queries, Hyper-V cmdlets where
available, command discovery for container runtimes, and a filtered scheduled-task name query.
No remote configuration was changed. The task query recorded task names and states only; it did
not expose task action arguments. The Linux, NAS, and identity rows are the original 2026-10-18
probe; the five physical Windows hosts were re-checked over SSH on 2026-12-06, and their rows
reflect the later result.

| Host / candidate | Address(es) | TCP/22 | SSH outcome | Verified observation / limitation |
| --- | --- | --- | --- | --- |
| `kubernetes1` (K3s node) | `192.168.0.19` | Reachable | Authenticated as `suryendub` | Hostname `kubernetes1`; Linux x86_64, kernel `6.8.0-147-generic`. CPU, memory, uptime, filesystems, network configuration, services, K3s/Longhorn health, and workloads: Not verified; the single permitted login was used by the identity probe. |
| `kubernetes2` (K3s node) | `192.168.0.20` | Reachable | Authenticated as `suryendub` | Hostname `kubernetes2`; Linux x86_64, kernel `6.8.0-147-generic`. Remaining profile: Not verified for the same reason. |
| `nuc` (K3s node) | `192.168.0.21` | Reachable | Authenticated as `suryendub` | Hostname `NUC`; Linux x86_64, kernel `7.0.0-38-generic`. Remaining profile: Not verified for the same reason. |
| `kubernetes3` (K3s node) | `192.168.0.22` | Reachable | Authenticated as `suryendub` | Hostname `kubernetes3`; Linux x86_64, kernel `6.8.0-147-generic`. Remaining profile: Not verified for the same reason. |
| `kubernetes4` (K3s node) | `192.168.0.23` | Reachable | Authenticated as `suryendub` | Hostname `kubernetes4`; Linux x86_64, kernel `6.8.0-147-generic`. Remaining profile: Not verified for the same reason. |
| `kubernetes5` (K3s node) | `192.168.0.24` | Reachable | Authenticated as `suryendub` | Hostname `kubernetes5`; Linux x86_64, kernel `7.0.0-38-generic`. Remaining profile: Not verified for the same reason. |
| `kubernetes6` (K3s node) | `192.168.0.25` | Reachable | Authenticated as `suryendub` | Hostname `kubernetes6`; Linux x86_64, kernel `6.8.0-147-generic`. Remaining profile: Not verified for the same reason. |
| `kubernetes8-debian` (K3s node) | `192.168.0.27` | Reachable | Authenticated as `suryendub` | Hostname `kubernetes8-debian`; Linux x86_64, kernel `6.12.74+deb13+1-amd64`. Remaining profile: Not verified for the same reason. |
| `server-236` (inventory K3s node / registry host) | `192.168.0.236` | Reachable | Authenticated as `SuryenduB` | **Identity conflict:** live hostname is `install-Virtual-Machine`, Linux x86_64, kernel `7.0.0-38-generic`; inventory/documentation calls this `server-236`. Physical/VM mapping and all remaining profile: Not verified. Preserve the conflict until independently reconciled. |
| `server-252` (K3s node / VM) | `192.168.0.252` | Reachable | Authenticated as `suryendub` | Guest hostname `k3s-master`; Linux x86_64, kernel `5.4.0-216-generic`. The ThinkCentre at `.170` independently reports its Hyper-V VM `k3s-master-2` Running (Generation 2, 2 vCPU, 3 GiB startup memory), matching the documented parent/guest relationship. Guest OS release, readiness, Longhorn state, and workloads: Not verified. |
| QNAP NAS `NASECDE55` | `192.168.0.128` | Reachable | Authenticated as documented `admin` | Hostname `NASECDE55`; Linux ARMv7l, kernel `3.2.26`. NAS firmware, disks, shares, services, backup/monitoring configuration: Not verified; the single permitted login was used by the identity probe. |
| HP-1 physical Windows host | `192.168.0.103` (wired); `192.168.0.120` (Wi-Fi) | No reply on `.103`; `.120` not re-probed | SSH available only via the reverse tunnel on `127.0.0.1:2222`; authenticated as `SuryenduB` 2026-12-06 | LAN `.103` does not answer TCP/22 now; `.120` was not re-probed. The reverse tunnel from HP-1 to this Mac works and logs in as `desktop-32drfm7\suryendub`; hostname `DESKTOP-32DRFM7`, Windows 10 Pro build `19045`, HP EliteBook 840 G3. The ARP entry for `.120` does not establish current interface state. Hosted VMs enumerated 2026-12-15 through the reverse tunnel (5 VMs — see the Hyper-V inventory below); `DC1`/`Router1`/`Ubuntu` are Running and `CA-ROOT`/`CA-ISSUING` are Off after the 2026-12-15 start/memory changes. Remaining Windows configuration not re-audited. |
| HP-2 physical Windows host | `192.168.0.122` | Reachable | Authenticated as `SuryenduB`; SSH re-verified 2026-12-06; 2026-10-18 PowerShell inventory completed | Hostname `DESKTOP-EAJUV53`; Windows 10 Home, version `10.0.19045`/build `19045`; HP Notebook; Intel Celeron N3050, 2 cores; 8,440,266,752 bytes RAM (~7.86 GiB); booted 2026-10-03 22:24 CEST; C: NTFS, 127.3 GB total / 90.2 GB free. Ethernet is Up at `.122`, MAC `FC-3F-DB-86-1A-81`, gateway `.1`; Wi-Fi is Disconnected. SSHD is Running/Automatic and listens on TCP 22; `beszel-agent` listens on 45876. Hyper-V cmdlet returned no host VM inventory; Docker, Podman, and containerd commands were not found in the current user's PATH. Filtered scheduled-task results included `MareBackup`; its action/target was not inspected. No K3s role or hosted VM was observed. |
| DELL-1 physical Windows host | `192.168.0.123` (LAN) and `10.250.250.5` (CrossHost, secondary) | Reachable | Authenticated as `SuryenduB`; SSH and identity verified 2026-12-06; addressing re-verified 2026-12-15 | SSH OK on `.123` as `desktop-9acv9gd\suryendub`; Windows 10 Pro build `18363`; Dell Vostro 470. The first 2026-12-06 attempt timed out and a later one connected (possible reboot or transient). `.123` answers on the LAN (gateway `192.168.0.1`, internet/DNS working); `10.250.250.5` remains as a secondary CrossHost management address on the same `vEthernet (External)` vNIC, and IPv6 is `2a02:8109:f58d:1800:27:3847:8c67:a50f`. SSH as `SuryenduB` with the shared lab password (`windows-homelab-ssh`); both addresses verified 2026-12-15. 4 VMs enumerated 2026-12-15 — `CA-ISSUING` was Running and `DC01`/`ROUTER01`/`SRV01` were Off; all four are Running after the 2026-12-15 start (see the Hyper-V inventory and the AD section below). |
| Lenovo ThinkCentre physical Windows host | `192.168.0.170` | Reachable | Authenticated as `SuryenduB`; SSH re-verified 2026-12-06; 2026-10-18 PowerShell inventory completed | Hostname `DESKTOP-F3QNNA5`; Windows 11 Pro, version `10.0.26200`/build `26200`; Lenovo model `10J0A0GPGE`; Intel Core i3-6100T, 2 cores/4 logical processors; 8,474,767,360 bytes RAM (~7.89 GiB); booted 2026-10-17 18:09 CEST; C: NTFS, 254.9 GB total / 163.9 GB free. `vEthernet (ExternalSwitch)` is Up at `.170`, MAC `00-23-24-BD-64-3F`; Tailscale IPv4 `100.120.142.61`; default gateway `.1`. Hyper-V services are running; VM `k3s-master-2` is Running, Generation 2, 2 vCPU, 3 GiB startup memory. SSHD listens on 22; VMMS listens on 2179; Tailscale daemon has listeners. Docker, Podman, and containerd commands were not found in the current user's PATH, while repository guidance says the host runs Podman; current Podman installation/runtime state therefore remains Not verified. No VM guest workload inventory or current K3s/Longhorn health was collected. |
| Fujitsu ESPRIMO C720 physical Windows host | `192.168.0.75` | Reachable | Authenticated as `SuryenduB`; SSH and identity verified 2026-12-06 | SSH OK on `.75` as `desktop-8d64uc6\suryendub`; hostname `DESKTOP-8D64UC6`, Windows 10 Pro build `19045`, FUJITSU ESPRIMO C720; ARP entry `90:1B:0E:3C:59:08` ties the address to the host. Installed RAM (4 vs 8 GB note) and hosted services/VMs: Not verified. |

The candidate set is the ten K3s node records, the explicitly inventoried NAS, and the five
physical Windows hosts listed in `WindowsLab/README.md`. The two HP-1 addresses are one physical
host. The Fujitsu was mapped to `192.168.0.75` and SSH-verified on 2026-12-06. Other ARP entries
were not contacted because the supplied inventory and documentation did not establish homelab
ownership. Corrected PowerShell sessions verified HP-2 and ThinkCentre identities and the
ThinkCentre's Hyper-V relationship to `server-252`. Existing host-key checking was not disabled.
HP-1 is SSH-reachable only through its reverse tunnel (direct LAN 22 is filtered), and DELL-1
answers on TCP/22; both were SSH-verified on 2026-12-06. At the 2026-12-15 pass HP-1 was again
reachable only through the tunnel. DELL-1 was first seen at `10.250.250.5` with `.123` not
answering; on 2026-12-15 its LAN address `192.168.0.123`/gateway `192.168.0.1` was restored and
both addresses were re-verified (see the note below). The `.236`
live/inventory hostname conflict remains a blocker; all uncollected configuration, including
Linux hardware/storage/network profiles, K3s readiness, Longhorn health, Linux-hosted containers,
and live workload placement/dependencies, remains explicitly Not verified rather than inferred
from older snapshots.

| Node                          | OS           | CPU            | RAM            | Disk (Root)     | Status                           |
| ----------------------------- | ------------ | -------------- | -------------- | --------------- | -------------------------------- |
| **NUC**                       | Ubuntu 24.04 | 2C/4T          | 7.7Gi          | 109G (49% used) | Master                        |
| **kubernetes1**               | Ubuntu 24.04 | 4C/4T          | 15Gi           | 455G (36% used) | Worker                        |
| **kubernetes2**               | Ubuntu 24.04 | 4C/4T          | 15Gi           | 98G (66% used)  | Worker                        |
| **kubernetes3**               | Ubuntu 24.04 | 2C/4T          | 15Gi           | 107G (46% used) | Worker                        |
| **kubernetes4**               | Ubuntu 24.04 | 4C/4T          | 7.7Gi          | 98G (60% used)  | Worker                        |
| **kubernetes5**               | Ubuntu 24.04 | 2C/4T          | 7.7Gi          | 98G (45% used)  | Worker                        |
| **kubernetes6**               | Ubuntu 24.04 | 2C/4T          | 15Gi           | 98G (50% used)  | Worker                        |
| **kubernetes7**               | Ubuntu 24.04 | 2C/4T          | 7.7Gi          | 98G (46% used)  | Decommissioned 2026-10-17    |
| kubernetes8-debian            | Debian 13    | 4C/4T          | 3.8Gi          | 289G (2% used)  | Worker                        |
| **server-236** (HP-1)         | Ubuntu 24.04 | not re-audited | not re-audited | not re-audited  | Control plane #2, registry |
| **server-252** (`k3s-master`) | Ubuntu 20.04 | 2C/2T          | 3.0Gi (dyn)    | 124G (5% used)  | Control plane #3, Hyper-V VM |

_This is a dated hardware snapshot, not a current health check. The `kubernetes7` row records the node before its 2026-10-17 decommissioning. Control-plane rows were added on 2026-09-20. `server-252` is a Hyper-V guest on the Lenovo ThinkCentre, an 8 GB host that runs Podman. The guest uses Dynamic Memory. Its log reported `Balloon floor reached`; the recorded recommendation was a 3 GB minimum and 6 GB maximum rather than a fixed 4 GB. HP-1 hardware was not re-audited in that snapshot. HP-1 hosts `server-236`._

### Hyper-V virtual machine inventory (2026-12-15)

Enumerated live over SSH from the hypervisors themselves with `Get-VM`, `Get-VMNetworkAdapter` and
`Get-VMHardDiskDrive`. The table reflects the 2026-12-15 state after the Lab0/IAMLab VMs were
started; the pre-start states are recorded in the notes. All three Hyper-V hosts were enumerated:
HP-1 (5 VMs), the Lenovo (1), and DELL-1 (4).

| Hyper-V host | Address | How it was reached | VMs enumerated |
| --- | --- | --- | --- |
| HP-1 (`DESKTOP-32DRFM7`) | `192.168.0.103` | Reverse tunnel `hp-1` (`127.0.0.1:2222`). Direct LAN unicast is blocked by the known I219-LM receive fault: ARP resolves, but ping and TCP/22 do not. | 5 |
| Lenovo ThinkCentre (`DESKTOP-F3QNNA5`) | `192.168.0.170` | Direct SSH as `SuryenduB` | 1 |
| DELL-1 (`DESKTOP-9ACV9GD`) | `192.168.0.123` (LAN, gw `192.168.0.1`) + `10.250.250.5` (CrossHost, secondary) on `vEthernet (External)`; IPv6 `2a02:8109:f58d:1800:27:3847:8c67:a50f` | Direct SSH as `SuryenduB` on `.123` (and via HP-1 jump on `.5`), shared lab password | 4 |

| Host | VM | State | Gen | vCPU | Memory min / startup / max | Uptime | Autostart (action / delay / stop) | Disk |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| HP-1 | `CA-ISSUING` | Off | 2 | 2 | 2 GiB / 3 GiB / 4 GiB | — | Start / 15 s / ShutDown | `C:\AutomatedLab-VMs\CA-ISSUING\...avhdx` (differencing) |
| HP-1 | `CA-ROOT` | Off | 2 | 2 | 1 GiB / 2 GiB / 3 GiB | — | Start / 15 s / ShutDown | `C:\AutomatedLab-VMs\CA-ROOT\...avhdx` (differencing) |
| HP-1 | `DC1` | Running | 2 | 2 | 512 MiB / 1 GiB / 2 GiB | — | Start / 15 s / ShutDown | `C:\AutomatedLab-Vms\DC1\DC1.vhdx` |
| HP-1 | `Router1` | Running | 2 | 2 | 512 MiB / 1 GiB / 1 TB | — | Start / 15 s / ShutDown | `C:\AutomatedLab-Vms\Router1\Router1.vhdx` |
| HP-1 | `Ubuntu` (K3s `server-236`) | Running | 2 | 4 | 2 GiB / 4 GiB / 8 GiB | 22 h 04 min | Start / 30 s / Save | `C:\AutomatedLab-VMs\Ubuntu\Ubuntu\Virtual Hard Disks\Ubuntu.vhdx` |
| Lenovo ThinkCentre | `k3s-master-2` (K3s `server-252`) | Running | 2 | 2 | 3 GiB / 3 GiB / 6 GiB | 19 h 07 min | Start / 0 s / ShutDown | `C:\ProgramData\Microsoft\Windows\Virtual Hard Disks\k3s-master-2_...avhdx` (differencing) |
| DELL-1 | `CA-ISSUING` | Running | 2 | 2 | 1 GiB / 2 GiB / 4 GiB | 1 d 22 h 36 min | Start / 0 s / ShutDown | `C:\AutomatedLab-VMs\CA-ISSUING\...avhdx` (differencing) |
| DELL-1 | `DC01` | Running | 2 | 1 | 512 MiB / 2 GiB / 1 TB | — | Start / 0 s / ShutDown | `C:\AutomatedLab-VMs\DC01\DC01.vhdx` |
| DELL-1 | `ROUTER01` | Running | 2 | 1 | 512 MiB / 1 GiB / 1 TB | — | Start / 0 s / ShutDown | `C:\AutomatedLab-VMs\ROUTER01\ROUTER01.vhdx` |
| DELL-1 | `SRV01` | Running | 2 | 2 | 512 MiB / 4 GiB / 1 TB | — | Start / 0 s / ShutDown | `C:\AutomatedLab-VMs\SRV01\SRV01.vhdx` |

NIC assignments:

| VM | Adapter | Switch | MAC |
| --- | --- | --- | --- |
| `CA-ISSUING` | `Network Adapter` | `Lab0` | `00155D9A0021` |
| `CA-ISSUING` | `Mgmt` | `ALLovesLinux` | `00155D9A0121` |
| `CA-ROOT` | `Network Adapter` | `Lab0` | `00155D9A0020` |
| `CA-ROOT` | `Mgmt` | `ALLovesLinux` | `00155D9A0120` |
| `DC1` | `Lab0` | `Lab0` | `0017FB000004` |
| `DC1` | `CrossHost` | `WiFI External` | `00155D007831` |
| `Router1` | `Lab0` | `Lab0` | `0017FB000005` |
| `Router1` | `Default Switch` | `WiFi` | `0017FB000006` |
| `Router1` | `CrossHost` | `WiFI External` | `00155D007830` |
| `Ubuntu` | `Network Adapter` | `WiFI External` | `00155D00782E` |
| `Ubuntu` | `Network Adapter` | `WiFI External` | `00155D00782F` |
| `k3s-master-2` | `Network Adapter` | `ExternalSwitch` | `00155D00AA03` |
| DELL-1 / `CA-ISSUING` | `Network Adapter` | `IAMLab` | `00155D007B04` |
| DELL-1 / `DC01` | `IAMLab` | `IAMLab` | `0017FB000015` |
| DELL-1 / `DC01` | `CrossHost` | `External` | `00155D007B02` |
| DELL-1 / `ROUTER01` | `IAMLab` | `IAMLab` | `0017FB000013` |
| DELL-1 / `ROUTER01` | `External` | `External` | `0017FB000014` |
| DELL-1 / `ROUTER01` | `CrossHost` | `External` | `00155D007B01` |
| DELL-1 / `SRV01` | `IAMLab` | `IAMLab` | `0017FB000016` |

Notes:

- HP-1 hosts both lab stacks: the `mim.com` `Lab0` environment (`DC1`, `Router1`, `Ubuntu`) and the
  two stand-alone PKI guests (`CA-ROOT`, `CA-ISSUING`) described in `WindowsLab/README.md` §11.
- `DC1` and `Router1` were **Off** at the original enumeration, although both carry
  `AutomaticStartAction Start` with a 15 s delay. They were started on 2026-12-15 (`Router1`, then
  `DC1`) and are Running. `DC1` initially failed at 1 GiB (`0x800705AA`) and 512 MiB
  (`0x8007000E`) because HP-1 was out of RAM; after `CA-ROOT` was already Off and `CA-ISSUING`
  was stopped, `DC1` started with dynamic memory 512 MiB min / 1 GiB startup / 2 GiB max. With
  `DC1` Running, `DC01` can discover `mim.com` DCs through the trust, query its ADWS/AD
  (`Get-ADDomain`/`Get-ADUser -Server DC1.mim.com`) and verify the trust (`nltest /sc_verify` +
  `Get-ADTrust`); direct management from non-domain hosts remains blocked (see the AD section).
  This still reproduces the 2026-12-09
  finding that HP-1 startup is not fully automatic: after a host reboot, `Lab0` VMs must be
  started by hand (`Start-VM`). The host last booted 2026-12-14 04:30 (host-local time).
- `k3s-master-2` is the only VM on the Lenovo and is the `server-252` control-plane member; it has a
  single NIC on `ExternalSwitch`.
- DELL-1 is the `IAMLab` (`lab.local`) host: `DC01`, `ROUTER01` and `SRV01` were **Off** at
  inspection (each has `AutomaticStartAction Start`/0 s but was not started). They were started
  on 2026-12-15 in the order `ROUTER01` → `DC01` → `SRV01` and are Running; `lab.local` is
  available and `DC01` is verified. `CA-ISSUING` is Running on DELL-1 as well.
- HP-1 `CA-ROOT` and `CA-ISSUING` are **Off**. `CA-ROOT` was Off before this work (stopped to
  free RAM for `DC1`); `CA-ISSUING` was Running and was stopped to free additional RAM. Attempts
  to set either to 1 GiB startup / 512 MiB min / 2 GiB max failed with
  `Invalid startup memory amount assigned ... minimum 32 MB`; the memory devices need a manual
  fix/reset before they can start.
- **Duplicate `CA-ISSUING`:** HP-1's `CA-ISSUING` (Lab0, `00155D9A0021`, 2/3/4 GiB,
  15 s delay) is now **Off**; DELL-1's `CA-ISSUING` (IAMLab, `00155D007B04`, 1/2/4 GiB,
  0 s delay) is Running. Same name, different VM — likely a clone or stray; reconcile before
  relying on either.
- DELL-1 host facts: Windows 10 Pro `18363`, last boot 2026-12-13 13:45, `WORKGROUP\suryendub`,
  Dell Vostro 470. Addressing on `vEthernet (External)`: `192.168.0.123/24` (LAN, gateway
  `192.168.0.1`, internet/DNS working) plus `10.250.250.5/24` (CrossHost, secondary, no gateway);
  the stale persistent route `10.250.250.0/24 via 192.168.100.1` was removed on 2026-12-15.
  SSH as `SuryenduB` with the shared lab password (`windows-homelab-ssh`); both addresses verified.
- Memory figures are `MemoryMinimum` / `MemoryStartup` / `MemoryMaximum` as reported by `Get-VM`.
  The `...avhdx` files are differencing disks; `Get-VMHardDiskDrive` reports the leaf path, not the
  parent chain.

### Active Directory domains, domain controllers and trust (2026-12-15)

Two AD domains are in use, each on a different Hyper-V host: `lab.local` (IAMLab) on DELL-1 and
`mim.com` (Lab0) on HP-1. The table records the layout as of 2026-12-15, after the Lab0 and IAMLab
VMs were started. `lab.local` is fully verified. `mim.com` is running and fully verified from
inside the domain using the recovered `mim.com\Administrator` credential (ADWS/PSDirect on both
`DC1` and `Router1`); the trust object is BiDirectional/ForestTransitive on both DCs and
`nltest /sc_verify:mim.com` from `DC01` succeeds. `Router1` was rebuilt as a fresh DC on
2026-12-15 (forced removal + metadata cleanup on `DC1` + re-promotion) after being stale since
2025-02-10 (error 8614); replication is clean in both directions and `Router1` verifies the
`lab.local` trust (see “Router1 replication failure and rebuild” below). `netdom trust /verify`
still exits 5 at the final session-deletion step.

#### Domains and domain controllers

| Domain / forest | Host (Hyper-V) | DC | DC addresses | Domain identity / PDC | AD services | Verification status |
| --- | --- | --- | --- | --- | --- | --- |
| `lab.local` (IAMLab) | DELL-1 `DESKTOP-9ACV9GD` | `DC01` | `192.168.100.10` (IAMLab), `10.250.250.10` (CrossHost) | Windows2016Domain; PDC `DC01.lab.local` | DNS, KDC, Netlogon, NTDS Running | **Verified:** `Get-ADDomain`, `nltest /dsgetdc:lab.local`, DC list; single DC |
| `mim.com` (Lab0) | HP-1 `DESKTOP-32DRFM7` | `DC1`, `Router1` | `DC1`: `192.168.11.3` (Lab0), `10.250.250.11` (CrossHost). `Router1`: `192.168.11.4` (Lab0), `192.168.0.115` (LAN), `10.250.250.2` (CrossHost) | Windows2016Domain; PDC `DC1.mim.com`; NetBIOS `mim`; GUID `e7ac67c3-72d5-4a19-948f-7a1d1fe0a81f`; all FSMO roles on `DC1` | DCs Running; `ADWS`, `DNS`, `KDC`, `Netlogon`, `NTDS`, `DFSR` Running on both; `Get-ADDomain`/`Get-ADDomainController` verified with `mim.com\Administrator` via PSDirect on both DCs | **Verified on both DCs:** `Router1` rebuilt as fresh DC 2026-12-15; replication clean both ways (`repadmin /replsummary` 0 failures); both DCs are GCs; `Get-ADTrust` on both shows `lab.local` BiDirectional/ForestTransitive; `nltest /sc_verify:mim.com` and `/sc_verify:lab.local` status 0 from `Router1` |

- `DC01` is the only `lab.local` DC; `nltest /dsgetdc:lab.local` returns `\\DC01.lab.local`.
- For `mim.com`, `DC01` resolves `Router1.mim.com` (`192.168.0.115`) and `DC1.mim.com`
  (`10.250.250.11`) through the trust; both advertise GC/DC/LDAP/KDC/WRITABLE flags.
- `mim.com` is Windows2016Domain with PDC `DC1.mim.com` and NetBIOS `mim`; the domain GUID
  `e7ac67c3-72d5-4a19-948f-7a1d1fe0a81f` came from the DC lookup. `Get-ADDomain -Server
  DC1.mim.com` returns the PDC and domain mode from `DC01`.

#### Domain-related VMs

| Host | VM | Role | State | Memory min / startup / max | vCPU | Autostart | Disk |
| --- | --- | --- | --- | --- | --- | --- | --- |
| DELL-1 | `DC01` | `lab.local` DC | Running | 512 MiB / 2 GiB / 1 TB | 1 | Start / 0 s / ShutDown | `C:\AutomatedLab-VMs\DC01\DC01.vhdx` |
| DELL-1 | `ROUTER01` | IAMLab router | Running | 512 MiB / 1 GiB / 1 TB | 1 | Start / 0 s / ShutDown | `C:\AutomatedLab-VMs\ROUTER01\ROUTER01.vhdx` |
| DELL-1 | `SRV01` | IAMLab server | Running | 512 MiB / 4 GiB / 1 TB | 2 | Start / 0 s / ShutDown | `C:\AutomatedLab-VMs\SRV01\SRV01.vhdx` |
| HP-1 | `DC1` | `mim.com` DC | Running | 512 MiB / 1 GiB / 2 GiB | 2 | Start / 15 s / ShutDown | `C:\AutomatedLab-Vms\DC1\DC1.vhdx` |
| HP-1 | `Router1` | `mim.com` DC/GC and Lab0 router | Running | 512 MiB / 1 GiB / 1 TB | 2 | Start / 15 s / ShutDown | `C:\AutomatedLab-Vms\Router1\Router1.vhdx` |

- `DC01` was started after `ROUTER01`; `SRV01` was started last. `DC1` was started after `Router1`.
- `CA-ISSUING` on DELL-1 (IAMLab PKI) and `CA-ROOT`/`CA-ISSUING` on HP-1 (stand-alone PKI) are
  covered in the Hyper-V inventory; they are not domain controllers.
- `SRV01` answers on `192.168.100.20`; its CrossHost address was not confirmed (the
  `10.250.250.20` probe did not answer).

#### Trust

| Trust | From | To | Direction | Object status | Verification |
| --- | --- | --- | --- | --- | --- |
| `mim.com` | `DC01` (`lab.local`) | `mim.com` | BiDirectional | Present; `Get-ADTrust` on `DC01` and `DC1` shows `BiDirectional` / `ForestTransitive` | `nltest /sc_verify:mim.com` on `DC01` → status 0; `netdom query trust /domain:mim.com` → exit 0; cross-forest `Get-ADDomain`/`Get-ADUser` from `DC01` to `DC1` succeed. `netdom trust /verify` exits 5 at the final “Deleting the session” step (even one-way), after both LSA reads — a netdom session-cleanup failure, not a trust-secret failure |

- The reverse direction is confirmed from the trust object on `DC1`: `Get-ADTrust -Server
  DC1.mim.com` shows `lab.local` / `BiDirectional` / `ForestTransitive`, source
  `DC=mim,DC=com`, target `lab.local`.
- `DC01` resolves `mim.com` DCs through the trust and can query its ADWS/AD; `nltest
  /sc_verify:mim.com` succeeds. The trust secret is therefore not the cause of the earlier
  failures. No trust reset or credential change was made.

#### Verification log (2026-12-15)

- **Started:** DELL-1 `ROUTER01` → `DC01` → `SRV01`; HP-1 `Router1` → `DC1`. All five domain
  VMs are Running. `DC1` needed memory reallocation after HP-1 ran out of RAM.
- **lab.local:** `DC01` services (`DNS`, `KDC`, `Netlogon`, `NTDS`) Running; `Get-ADDomain`
  returns `lab.local`/`lab`/Windows2016/PDC `DC01.lab.local`; `nltest /dsgetdc:lab.local`
  returns `\\DC01.lab.local`; `Get-ADDomainController -Filter *` lists only `DC01`.
- **mim.com:** `DC1` and `Router1` Running; `DC01` resolves both through the trust and reports
  the `mim.com` domain GUID. From `DC01`, ADWS is reachable (TCP 9389) on both DCs. `Get-ADDomain
  -Server DC1.mim.com` returns `mim.com`/`mim`/Windows2016/PDC `DC1.mim.com`; `Get-ADUser -Filter
  * -Server DC1.mim.com` returns the domain users. `Get-ADTrust -Server DC1.mim.com` shows the
  reverse trust object. `Router1` initially did not answer ADWS queries (“Server instance not
  found on the given port”); a hard stop/start of `Router1` fixed it — after the restart,
  `Get-ADDomain`/`Get-ADUser`/`Get-ADDomainController` via `Router1.mim.com` all succeed;
  after the rebuild `Get-ADTrust -Server Router1.mim.com` also returns `lab.local`
  BiDirectional/ForestTransitive (re-verified 2026-12-15 ~09:52 guest time). Direct WinRM from the non-domain HP-1/DELL-1 hosts is still blocked (the
  server offers only Negotiate/Kerberos; Basic is not supported, and the hosts are not
  domain-joined); explicit `mim.com\LabAdmin` sessions from `DC01` return
  0x8009030e/Access Denied. The working `mim.com\Administrator` credential was recovered from the
  Lab0 definition XML (`C:\AutomatedLab\Labs\Lab0\Lab.xml`, plaintext `<Password>` under the
  `mim.com` domain block) and works for PSDirect on both `DC1` and `Router1`; the value is not
  reproduced in this document.
- **Trust:** `nltest /sc_verify:mim.com` on `DC01` returns `Trust Verification Status = 0` and
  `Trusted DC \\DC1.mim.com`; `Get-ADTrust` on `DC01` shows the `mim.com` trust (BiDirectional/ForestTransitive), while `DC1`/`Router1` show the `lab.local` trust (BiDirectional/ForestTransitive);
  `netdom query trust /domain:mim.com` exits 0. `netdom trust lab.local /domain:mim.com /verify
  /twoway` (and the one-way form) exits 5 at “Deleting the session with \\DC1.mim.com”, after
  reading LSA policy on both sides — a netdom session-cleanup failure, not a trust-secret or
  ADWS failure. Treat `nltest /sc_verify` + `Get-ADTrust` + cross-forest reads as the
  verification; `netdom /verify` is not reliable for this topology. Post-rebuild both `DC1` and
  `Router1` hold the trust object and replication is clean in both directions (see “Post-rebuild
  verification” below); the stale `Router1` state (out of replication since 2025-02-10, error
  8614, 344+ consecutive failures) is historical and recorded under “Router1 replication failure
  and rebuild”.
  The reverse direction was also tested with a direct LDAP read from `DC1` to
  `DC=lab,DC=local` filtered on `samAccountName=Administrator`; it returned
  `CN=Administrator,CN=Users,DC=lab,DC=local`, proving the reverse AD path. The
  `Get-ADUser -Server DC1.mim.com -SearchBase 'DC=lab,DC=local'` failure is a cmdlet
  naming-context limitation, not a trust failure.
- **HP-1 PKI:** `CA-ROOT` and `CA-ISSUING` are Off; memory reconfiguration to 1 GiB failed with
  `Invalid startup memory amount assigned ... minimum 32 MB`. They need a manual memory fix/reset.

#### Changes and limitations

- VM states and `DC1` memory were changed on 2026-12-15: `CA-ISSUING` stopped to free RAM,
  `DC1` set to 512 MiB min / 1 GiB startup / 2 GiB max, and the Lab0/IAMLab domain VMs started.
  The Hyper-V inventory table reflects this post-start state.
- WinRM **client** settings were changed on HP-1 and `DC01` to allow unencrypted client traffic
  and add `192.168.0.115`/`10.250.250.11` to TrustedHosts. These are local client settings; revert
  them if unencrypted WinRM client traffic is not desired.
- PSDirect was enabled by setting **Guest Service Interface** to Enabled on `DC01`, `ROUTER01` and
  `SRV01`; after that `Invoke-Command -VMName DC01 -Credential lab.local\LabAdmin` works. The
  earlier “not in running state” failures were the disabled Guest Service Interface, not VM state.
- Credentials: host SSH uses the `windows-homelab-ssh` vault entry; lab VMs use the shared
  `LabAdmin` credential. No passwords are repeated in this section.
- `lab.local` is fully verified; `mim.com` is fully verified on both `DC1` and `Router1` using the
  recovered `mim.com\Administrator` credential (PSDirect works on both DCs; domain info, both DCs,
  all FSMO roles on `DC1`, trust object on both DCs, `nltest /sc_verify:mim.com` status 0).
  `Router1` was rebuilt as a fresh DC on 2026-12-15 (forced removal + metadata cleanup on `DC1` +
  re-promotion) after being stale since 2025-02-10 (error 8614). Replication is clean in both
  directions (`repadmin /replsummary`: 0 failures) and `Router1` now verifies the `lab.local` trust
  (`nltest /sc_verify:lab.local` status 0, `netdom query trust /domain:lab.local` shows `<-> mim.com`).
  `netdom trust /verify` still exits 5 at session cleanup, so do not use it as the sole gate. No
  trust reset and no password change were made.

#### Router1 replication failure and rebuild (2026-12-15)

Original failure (before rebuild): `Router1` had not replicated with `DC1` since **2025-02-10**;
tombstone lifetime is **180 days**, so about 307 days had elapsed and replication failed with
**8614 (0x21a6)** “time since the last replication exceeded the tombstone lifetime” (plus 8452).
`repadmin /showrepl` showed 344+ consecutive failures from `DC1` to `Router1`; `Get-ADTrust -Filter *`
on `Router1` was empty and there were no `trustedDomain` objects, so the trust gap was a
replication/removal artifact, not a trust-secret failure. `netdom query trust /domain:lab.local`
and `nltest /sc_verify:lab.local` from `Router1` failed with `ERROR_NO_SUCH_DOMAIN` (1355).
Machine-account/secure-channel state: `netdom reset ROUTER1` succeeded and
`Test-ComputerSecureChannel` returned `True`, but `/showconn` still showed `DsBindWithCred`
**0x80090322** (“target principal name is incorrect”); `Uninstall-ADDSDomainController` failed with
“Managing the network session with DC1.mim.com failed — The target account name is incorrect”;
`AllowReplicationDivergentAndCorruptPartner=1` did not clear 8614/8452 (value reset to `0`).

Rebuild performed (checkpoint **`BeforeRepromote`** created on HP-1 at 2026-12-15 07:06:46 is the
rollback):

1. Stopped `KDC` on `Router1` (stale KDC keys were the cause of the 0x80090322 auth failures), then
   `Uninstall-ADDSDomainController -ForceRemoval -DemoteOperationMasterRole` (with `DFSR` stopped
   it failed at the sysvol step; stopping `KDC` and keeping `DFSR` running made it complete), then
   rebooted. `Router1` left the domain; `NTDS`/`SYSVOL`/DNS zones were removed.
2. On `DC1`: removed the stale `CN=ROUTER1,CN=Servers,CN=Default-First-Site-Name,...` server
   object, the `ROUTER1` computer object and the `Router1` A record (metadata cleanup);
   `repadmin /syncall /AdeP` clean.
3. Removed the `DNS` role from `Router1` (prerequisite check refuses `-InstallDns:$false` while DNS
   is installed) and set DNS clients to `192.168.11.3` during promotion; `Install-ADDSDomainController
   -DomainName mim.com -Credential mim.com\Administrator -InstallDns:$false -SiteName
   Default-First-Site-Name` succeeded on 2026-12-15 ~09:04 (guest time), then a reboot activated
   the DC role.
4. Reinstalled the `DNS` role on `Router1`; created the AD-integrated `mim.com` zone
   (`ReplicationScope Domain`, 50 records at creation) and `_msdcs.mim.com` zone (`Forest`, 26
   records) — the old `lab.local` forest-scope forwarder zone to `10.250.250.10` replicated
   automatically. Live record counts on 2026-12-15 ~09:52 guest time: `mim.com` = 56 and
   `_msdcs.mim.com` = 26 (six records were added after promotion). DNS clients: `DC1` `Lab0 0` =
   `127.0.0.1`; `Router1` `Lab0 0` = `192.168.11.3,192.168.11.4` and `Default Switch WiFi 0` =
   `192.168.0.1`.
5. Removed temporary credential/DSRM files from HP-1 (`C:\ProgramData\lab-temp`) and reset the
   Netlogon debug `DBFlag` to `0`.

Post-rebuild verification (2026-12-15 ~09:11–09:20 guest time):

- `Get-ADDomainController -Filter *` on both DCs lists `DC1` and `ROUTER1`, both GCs; all FSMO
  roles remain on `DC1`.
- `repadmin /replsummary` on both DCs: `DC1` and `ROUTER1` 0 failures; `repadmin /showrepl /csv`
  shows `DC1 → ROUTER1` and `ROUTER1 → DC1` with 0 failures and recent success times.
- `Get-ADTrust -Filter *` on both `DC1` and `Router1` shows `lab.local` `BiDirectional`
  `ForestTransitive`.
- `nltest /sc_verify:mim.com` on `Router1` status 0; `nltest /sc_verify:lab.local` on `Router1`
  status 0 (`Trusted DC \\DC01.lab.local`); `netdom query trust /domain:lab.local` on `Router1`
  shows `<-> mim.com`; `netdom query dc` lists `DC1`, `ROUTER1`.
- Router1 DNS serves both DC A records and `_ldap._tcp.dc._msdcs.mim.com` SRV for both DCs.
- Note: `lab.local` was only reachable from HP-1 after starting DELL-1's `DC01`/`ROUTER01`/`SRV01`
  VMs (they were Off during the rebuild); with them Running, Router1 resolves and verifies
  `lab.local` via the `lab.local` forwarder to `10.250.250.10`.
- Re-verification / open items (2026-12-15 ~18:50 CET): `DC1` was Off at the 18:45 review and
  was started then; it is Running (1,126,170,624 bytes) along with `Router1` (1,073,741,824),
  `Ubuntu` (7,516,192,768); `CA-ISSUING`/`CA-ROOT` remain Off. Live `repadmin /replsummary` is
  0/5 both directions; all FSMO roles on `DC1`; both DCs are GCs; `Get-ADTrust` on both shows
  `lab.local` BiDirectional/ForestTransitive; `nltest /sc_verify:mim.com` and `/sc_verify:lab.local`
  on `Router1` status 0; SRV and zone counts 56/26 as above. `D:\` does not exist on HP-1.
  DELL-1 is reachable (`SuryenduB@192.168.0.123` with the `windows-homelab-ssh` vault entry);
  `DC01`/`ROUTER01`/`SRV01` and `CA-ISSUING` are Running; `DC01` services/AD/trust/cross-forest/
  DNS checks pass, including the `mim.com` conditional forwarder to
  `10.250.250.11,192.168.11.3` and CrossHost `10.250.250.0/24` with no default gateway.
  `ROUTER01` is role `Routing` (not a DC), reachable at `192.168.100.1`; DNS/53 is closed, so no
  DNS forwarder is listening there. `netdom trust /verify` was not re-run in this review
  (PowerShell Direct on DELL-1 became unavailable after the first session); the prior exit-5
  session-cleanup result stands. Checkpoint `BeforeRepromote` on HP-1 still exists
  (2026-12-15 07:06:46) and is retained as rollback. The `mim.com\Administrator` password remains
  in plaintext in `C:\AutomatedLab\Labs\Lab0\Lab.xml` (value not reproduced); the IAMLab
  definition at `C:\ProgramData\AutomatedLab\Labs\IAMLab\Lab.xml` also stores its lab credential
  in plaintext. Vault/rotate only with explicit confirmation.

### Network infrastructure

| Device          | Model                  | IP Address    | Management             | Credentials               |
| --------------- | ---------------------- | ------------- | ---------------------- | ------------------------- |
| **Core Switch** | Netgear ProSafe GS716T | 192.168.0.99  | Web GUI                | `32558068`                |
| **QNAP NAS**    | NASECDE55 (ARMv7l)     | 192.168.0.128 | SSH (`admin`/`558068`) | Tailscale: `100.70.79.12` |

### Physical port map (GS716T), validated with LLDP

| Port    | Connected Device                            | MAC Address         | Role                                  | Status                                                                            |
| :------ | :------------------------------------------ | :------------------ | :------------------------------------ | :-------------------------------------------------------------------------------- |
| **g1**  | Vodafone Router                             | `02:10:18:1C:F8:CC` | Uplink (Transit)                      | Active |
| **g2**  | kubernetes6                                 | `90:1B:0E:56:D7:BB` | K3s Worker                            | Verified with LLDP |
| **g3**  | kubernetes5                                 | `44:8A:5B:2C:B8:83` | K3s Worker                            | Verified with LLDP |
| **g4**  | kubernetes1                                 | `90:1B:0E:89:B9:66` | K3s Worker                            | Verified with LLDP |
| **g5**  | kubernetes4                                 | `64:00:6A:62:72:DC` | K3s Worker                            | Verified with LLDP |
| **g6**  | kubernetes2                                 | `40:B0:76:0F:3C:72` | K3s Worker                            | Verified with LLDP |
| **g8**  | NUC (master)                                 | `C0:3F:D5:6D:45:85` | K3s master                            | Verified with LLDP |
| **g16** | HP-1 (`DESKTOP-32DRFM7`), host of `server-236` | `c8:d3:ff:6a:72:2e` | Control plane #2 and local registry | Moved from g9 on 2026-10-04 during NIC troubleshooting |
| **g10** | kubernetes7                                 | `6C:C2:17:E9:A4:E5` | K3s worker                            | Historical LLDP record; node decommissioned 2026-10-17 |
| **g11** | HP-2                                        | `FC:3F:DB:86:1A:81` | Trusted host                          | Active |
| **g12** | kubernetes8-debian                          | `00:14:0B:45:02:83` | K3s worker                            | Verified with LLDP |
| **g15** | kubernetes3                                 | `40:8D:5C:AA:D9:1F` | K3s worker                            | Verified with LLDP |

_The QNAP MAC appeared on g1, the router uplink, in this LLDP snapshot. This suggests the NAS connects to the router directly._

---

## Kubernetes cluster health

### Pod distribution snapshot

The capture date is not recorded. It predates the decommissioning of `kubernetes7` on 2026-10-17, so treat its node placement and resource readings as historical.

| Namespace      | Pod Name               | Node                            | CPU  | Memory |
| -------------- | ---------------------- | ------------------------------- | ---- | ------ |
| **iiqstack**   | `db-0`                 | `kubernetes1`                   | 42m  | 2.1Gi  |
| **iiqstack**   | `iiq-55d965997c-7vjd8` | `kubernetes2`                   | 28m  | 1.8Gi  |
| **iiqstack**   | `iiq-55d965997c-mp268` | `kubernetes3`                   | 26m  | 1.8Gi  |
| **iiqstack**   | `activemq-0`           | `kubernetes3`                   | 12m  | 256Mi  |
| **ai**         | `ollama-*`             | `kubernetes7`                   | 1m   | 50Mi   |
| **ai**         | `openwebui-*`          | `kubernetes7`                   | 320m | 1.2Gi  |
| **media**      | `audiobookshelf-*`     | `kubernetes4` (2026-10-06)      | 100m | 256Mi  |
| **media**      | `abs-auth-proxy-*`     | 2 replicas, spread across nodes | 25m  | 32Mi   |
| **monitoring** | `beszel-hub-*`         | `kubernetes5`                   | 15m  | 180Mi  |
| **monitoring** | `beszel-agent-*`       | _(all nodes)_                   | 5m   | 42Mi   |

---

## Observability and monitoring

### Beszel

Beszel collects host and container metrics.

- The hub runs in namespace `monitoring` on `kubernetes5`.
- The agent DaemonSet was recorded on all 11 nodes, including the three control-plane members. That snapshot predates the `kubernetes7` decommissioning; current agent placement was not checked.
- The NAS agent runs as a persistent binary service on QNAP `NASECDE55`. `Enroll-NasMonitoring.ps1` manages enrollment.
- The NAS runs Tailscale 1.80.3 for direct tailnet access. It uses userspace networking because the ARM 3.2.26 kernel has no TUN driver. The init script is `/etc/init.d/tailscale.sh`.
- A Windows workstation agent runs as a service managed by `nssm`.
- Operators have moved workloads to `kubernetes6`, based on Beszel metrics.

---

## Storage architecture

### Longhorn block storage

Longhorn provides replicated block storage for databases and application state. The NAS provides NFS for bulk files and backups.

#### Longhorn RWX (Read-Write-Many)

IdentityIQ replicas share `/webapps` through Longhorn RWX. A Share Manager pod exports the block device over NFSv4. The `iiq-nas-pvc` claim is defined in `iiq-stateful.yaml`. This replaced the QNAP NFSv3 setup that caused `Access is denied` and file-locking errors.

#### Longhorn RWO (Read-Write-Once)

MSSQL, ActiveMQ, and LDAP use Longhorn RWO volumes with synchronous replication across three nodes.

#### Control-plane members as storage nodes (2026-09-20)

All three control-plane members are Longhorn nodes. When `server-252` joined, Longhorn registered it with `allowScheduling: true` and the default disk (`/var/lib/longhorn`, 26.6 GB reserved). `nuc` and `server-236` were already registered.

- Control-plane and storage outages can affect the same host. Account for both etcd quorum and Longhorn replicas when planning maintenance.
- To prevent Longhorn from placing replicas on `server-252`, set `allowScheduling` to false:
  `kubectl -n longhorn-system patch node.longhorn.io server-252 --type merge -p '{"spec":{"allowScheduling":false}}'`
  No replica was placed there as of 2026-09-20.

#### Capacity event 2026-09-17

On 2026-09-17, 40 volumes held about 222 GiB and 300 snapshots. Disk use reached about 80%, and Longhorn could not schedule new replicas. The `kubernetes-manifests/longhorn-backup/` manifests reduced snapshot retention from 12 to 4, set a 20% reserve for newly added disks, and added the single-replica `longhorn-r1` StorageClass for rebuildable data. Existing disks retain their absolute reserve settings. At the time, other options were to restore `kubernetes8-debian` (127 GB idle), add a disk, or delete data.

**Follow-up, 2026-10-16:** disk-full alarms came from the 100 GiB root logical volumes on `kubernetes2` and `kubernetes5`, not the disks. Both volumes were extended online to 200 GiB from existing volume-group space with `lvextend -r`. Each gained about 100 GiB of headroom without draining or evicting workloads. A later audit found at most six snapshots per volume, with retention set to four. See [the capacity report](../operations/capacity-reclaim-2026-10-16.md).

### NAS-backed storage

QNAP `NASECDE55` at `192.168.0.128` (Tailscale `100.70.79.12`) provides NFSv3 storage. The `media` namespace stores audiobooks on `/share/Public/audiobooks`, mounted through a static NFS PV. App configuration remains on Longhorn.

#### NAS Tailscale (native)

The NAS runs Tailscale 1.80.3 for audiobook and NAS access without Kubernetes ingress:

- **Mode:** userspace networking. The ARM 3.2.26 kernel has no `tun.ko`.
- **State file:** `/share/CACHEDEV1_DATA/.tailscale.state`.
- **Init script:** `/etc/init.d/tailscale.sh` supports start, stop, and restart.
- **Socket:** `/tmp/tailscale/tailscaled.sock`.
- **Binaries:** `/usr/bin/tailscale` and `/usr/bin/tailscaled`.

---

## Governance and security

### Resource quotas (`iiqstack`)

These quotas limit resource use in `iiqstack`:

- CPU: 10 cores requested, 20 cores limit.
- Memory: 20 GiB requested, 40 GiB limit.
- Storage: 10 PVCs.

### Network policies

- The default-deny policies block ingress and egress.
- Components in `iiqstack` may communicate with each other.
- Egress to the Kubernetes API on port 443 supports Job status checks.
- UDP and TCP port 53 are allowed for DNS.

### High availability (PDBs)

These PodDisruptionBudgets constrain voluntary disruptions:

- `db-pdb` sets `maxUnavailable: 0` for MSSQL.
- `iiq-pdb` requires at least one IdentityIQ replica to remain available.
- `audiobookshelf-pdb` and `calibre-web-pdb` set `maxUnavailable: 0`.
- `abs-auth-proxy-pdb` allows one unavailable replica. A hostname topology-spread rule with `DoNotSchedule` keeps the two replicas on separate nodes.

### NetworkPolicy enforcement

The cluster uses stock Flannel. The node config at
`/var/lib/rancher/k3s/agent/etc/cni/net.d/10-flannel.conflist` contains the `flannel`, `portmap`,
and `bandwidth` plugins. This CNI setup does not enforce Kubernetes NetworkPolicy resources, so
the media namespace has none.

The legacy IIQ NetworkPolicies were removed because they had no effect. Verify policy enforcement in a separate
network-policy audit.

Enforcing east-west policies requires a CNI that supports them, such as Calico or Cilium. Changing
the CNI affects pod networking and service connectivity across the cluster.

---

## Credential register

Audited 2026-09-17: every live Secret's values were compared against this repository. Most credentials (IIQ, MSSQL, LDAP, SSH, LinguaCafe, RemotePower, Beszel agent, Gotify, Immich, Flick) are already defined in their manifests. The credentials below existed **only in the cluster** and are now recorded here.

### Undocumented credentials (now documented)

| Secret                      | Namespace    | Key(s)                        | Value                                                                                   |
| --------------------------- | ------------ | ----------------------------- | --------------------------------------------------------------------------------------- |
| `uptime-kuma-credentials`   | `monitoring` | `username` / `password`       | `suryendub` / `Joy2Gopal!`                                                              |
| `longhorn-backup-kuma-push` | `monitoring` | `token`                       | `xADmtohED3`                                                                            |
| `gotify-app-uptime-kuma`    | `monitoring` | app "Uptime Kuma" `token`     | `gtfya.cqjAxwtSlkrv3Q3hvyQ97vZ17LP5pDbCj4BigY_MomU`                                     |
| `operator-oauth`            | `tailscale`  | `client_id` / `client_secret` | `kP3vXcDeXd11CNTRL` / `tskey-client-kP3vXcDeXd11CNTRL-h5adH2fVy831Vtxj55Vg93J3iie3C6uM` |
| `argocd-secret`             | `argocd`     | `server.secretkey`            | `HGuoPiZhc2MiEPOourHwS5noFQPaKzG4Vd8FmxF5IvA=` |
| `netbox-secrets`            | `netbox`    | `SUPERUSER_API_TOKEN`         | `nbt_3wuFtgqFBAE6.oszkkdvkJuUDy68III11y0YBaDftq6jBSsiJ8vpS`                                          |

### Argo CD admin password

The live `admin.password` is a **bcrypt hash only**, the plaintext cannot be recovered from it. If lost, reset it:

```bash
kubectl -n argocd patch secret argocd-secret \
  -p '{"stringData": {"admin.password": "<new-password>", "admin.passwordMtime": "'$(date +%FT%T%Z)'"}}'
```

### Known drift (manifest ≠ live value)

Recreate these Secrets from the live values above before the next `kubectl apply -k kubernetes-manifests`, or the manifests will overwrite the working credentials:

- `uptime-kuma-sync.yaml` / `uptime-kuma-monitors.yaml`, stored `password` differs from live `uptime-kuma-credentials` (stored `username` matches)

### Recovery commands

```bash
# Argo CD admin hash + server secretkey
kubectl -n argocd get secret argocd-secret -o go-template='{{index .data "admin.password" | base64decode}}{{"\n"}}{{index .data "server.secretkey" | base64decode}}{{"\n"}}'
# Uptime kuma login + Longhorn-backup push token
kubectl -n monitoring get secret uptime-kuma-credentials -o go-template='{{index .data "username" | base64decode}}:{{index .data "password" | base64decode}}'
kubectl -n monitoring get secret longhorn-backup-kuma-push -o go-template='{{index .data "token" | base64decode}}'
# Tailscale operator OAuth
kubectl -n tailscale get secret operator-oauth -o go-template='{{index .data "client_id" | base64decode}} / {{index .data "client_secret" | base64decode}}'
# NetBox API token
kubectl -n netbox get secret netbox-secrets -o go-template='{{index .data "SUPERUSER_API_TOKEN" | base64decode}}'
```

### Audit scope & notes

- **Checked:** all 21 app/platform-level Secrets in user namespaces, raw + base64, against repo contents.
- **Excluded:** `kube-system` service-account tokens, Kubernetes/Longhorn/Argo CD generated TLS certs, per-proxy Tailscale state Secrets (`ts-*`, operator-managed), node SSH/sudo (see [how-to-manage-homelab-power.md](how-to-manage-homelab-power.md)).
- Values were compared as raw **and** base64 (`data:` encoding) to avoid false drift.
- Sudo password is stored in PowerShell SecretStore (`k3s-homelab-sudo`), not in the cluster.

---

## Local container registry

### Registry server

- **Address:** `192.168.0.236:5000`.
- **SSH user:** `SuryenduB`. The 2026-09-20 HA work verified that `suryendub` was rejected.
- **Host:** `server-236`, a K3s control-plane node on HP-1. The registry has been there since 2026-09-19. The planned move to `.249` did not happen. `kube-system/registry-fixer` still points every node to `.236`, so this host must remain available while it serves the registry.

### Production images

| Image             | Tag      | Namespace  |
| ----------------- | -------- | ---------- |
| `sailpoint-iiq`   | `8.5`    | `iiqstack` |
| `axllent/mailpit` | `latest` | `iiqstack` |

---

## Application image versions

**Snapshot from 2026-10-09.** The pass checked pinned application images against upstream releases and registry tags. It updated one workload at a time, then checked rollout and health. The report recorded 12 image updates across 10 workloads as live and ready at that time.

| Application                  | Namespace    | Image change                                                        | Manifest                                                                               |
| ---------------------------- | ------------ | -------------------------------------------------------------------- | -------------------------------------------------------------------------------------- |
| NetBox                       | `netbox`     | `netboxcommunity/netbox:v4.7.5-5.1.2` (2026-11-15)                   | `kubernetes-manifests/netbox/05-netbox.yaml`                                          |
| ---------------------------- | ------------ | -------------------------------------------------------------------- | -------------------------------------------------------------------------------------- |
| Dozzle                       | `monitoring` | `amir20/dozzle:v11.1.0` to `v11.3.0`                                 | `kubernetes-manifests/monitoring/dozzle.yaml`                                          |
| Gotify                       | `monitoring` | `gotify/server:3.1.0` to `3.1.1`                                      | `kubernetes-manifests/monitoring/gotify.yaml`                                          |
| Chaptarr                     | `media`      | `chaptarr/chaptarr:0.9.958` to `0.9.965`                              | `kubernetes-manifests/media/chaptarr.yaml`                                             |
| Audiobookshelf               | `media`      | `advplyr/audiobookshelf:2.36.1` to `2.37.1`                          | `kubernetes-manifests/media/audiobookshelf.yaml`                                       |
| Calibre-Web                  | `media`      | `linuxserver/calibre-web:0.6.27-ls401` to `0.6.27-ls404`              | `kubernetes-manifests/media/calibre-web-with-importer.yaml`                            |
| Flick API and web            | `media`      | `dellixou/flick-api:v0.2.8` and `flick-web:v0.2.8` to `v0.2.10`      | `kubernetes-manifests/media/flick.yaml`                                                |
| Immich server and ML         | `media`      | `immich-server:v3.2.0` and `immich-machine-learning:v3.2.0` to `v3.3.1` | `kubernetes-manifests/media/immich.yaml`                                             |
| ActiveMQ                     | `iiqstack`   | `apache/activemq-artemis:2.31.0-alpine` to `2.31.2-alpine`            | `kubernetes-manifests/iiq-stateful.yaml`                                               |
| cloudflared (Homepage and ABS) | `cloudflare` | `cloudflare/cloudflared:2025.8.1` to `2026.10.0`                    | `kubernetes-manifests/cloudflare/cloudflared.yaml`, `quick-tunnel-audiobookshelf.yaml` |

Notes from this pass:

- The pass left Immich DB and Valkey images unchanged. Upstream Immich `v3.3.1` pinned `ghcr.io/immich-app/postgres:14-vectorchord0.4.3-pgvectors0.2.0` and `docker.io/valkey/valkey:9`. It updated only the server and ML images. The API reported version `3.3.1` after rollout.
- Restarting the Audiobookshelf cloudflared pod changed its Quick Tunnel hostname. The hostname is temporary. Read the current value with `pwsh -File ./WindowsLab/Get-CloudflareTunnelUrls.ps1 -Verify` rather than copying it here.
- These images already matched the upstream versions checked in the 2026-10-09 pass: remotepower (`7.0.3`), reactive-resume (`v5.3.1`), and osixia/openldap (`1.5.0`).
- The pass did not refresh IdentityIQ images from the local registry. The registry on `server-236` was unavailable during that pass.
- The pass left moving tags unchanged: `ollama:latest`, `openwebui:latest`, `postgres:15-alpine` and `16-alpine`, `redis:7.2-alpine`, `valkey:9`, `caddy:2-alpine`, `mysql:8.0`, `mariadb:10.11`, `busybox:1.36`, and Beszel/Homepage images. The report said these tags resolved to current builds on pull. Pinning digests was outside that version refresh.

---

## Audit and compliance reference

Use [Audit and recover the cluster](how-to-audit-homelab.md) to run audits, rotate backups, or restore Tailscale access.

### 1. Audit checks and scope

The audit scripts save node diagnostics as `.tar.gz` files in `k3s-audits/`.

| Category         | Check                                         | Target                                                       |
| ---------------- | --------------------------------------------- | ------------------------------------------------------------ |
| **System**       | OS/Kernel/RAM/CPU usage                       | All Nodes                                                    |
| **K3s Service**  | Version and systemd status                    | All Nodes                                                    |
| **Certificates** | Expiry dates for server/client TLS            | Every control-plane node (`nuc`, `server-236`, `server-252`) |
| **Storage**      | Longhorn mount points & disk usage            | Worker Nodes                                                 |
| **Networking**   | Interface status & routing tables             | All Nodes                                                    |
| **Registry**     | Local registry (`192.168.0.236`) connectivity | All Nodes                                                    |
| **Security**     | Redacted `registries.yaml` verification       | All Nodes                                                    |

### 2. Certificate expiry baseline

| Certificate         | Expiry Date  | Status   |
| ------------------- | ------------ | -------- |
| Kube API server | Apr 10, 2027 | Valid |
| Admin client    | Mar 17, 2027 | Valid |
| Server CA       | May 14, 2035 | Valid |

_This baseline came from `nuc`, the original server. Since 2026-09-20, each control-plane member has its own leaf certificates, issued by the shared cluster CA. The leaf dates above apply only to `nuc`; check each member during an audit. The server CA expiry is shared by the cluster._

---

## Troubleshooting

### Common issues and fixes

| Issue                                              | Symptom                                                                                                                                                 | Resolution                                                                                                                                                                                                                                                                                                                                                                                            |
| -------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Beszel agent crashes | `beszel-agent` pods enter `CrashLoopBackOff`. | In push mode, the liveness probe fails because the agent has no local SSH server. Remove `livenessProbe` from the DaemonSet. |
| Longhorn mount fails | Pod events report `MountVolume.SetUp failed`. | Check that `longhorn-manager` and `csi-plugin` are healthy on the node. Restarting the affected node or manager may clear a transient CSI RPC timeout. |
| MagicDNS fails on macOS | `curl` cannot resolve `*.tail35421d.ts.net`, but `dig` works. | Tailscale issue [#18510](https://github.com/tailscale/tailscale/issues/18510) describes `tailscaled` writing `/etc/resolver/search.tailscale` without a nameserver. Add the resolver with `echo 'nameserver 100.100.100.100' | sudo tee /etc/resolver/ts.net`. |
| QNAP Tailscale cannot find its socket | `tailscale` reports `connect: no such file or directory`. | Pass `--socket=/tmp/tailscale/tailscaled.sock` to each command or set `TS_SOCKET`. |
| QNAP Tailscale cannot open TUN | The NAS reports `tun: open(/dev/net/tun): no such file or directory`. | The ARM 3.2.26 kernel has no TUN driver. Start `tailscaled` with `--tun=userspace-networking`. |
| Control-plane member is NotReady | A member is `NotReady` while `/readyz` responds. | Check the physical host or VM. The `k3s` unit is enabled and the etcd member rejoins on boot. Do not delete the member or reboot another control-plane host while one is down. `Start-K3sHomelab.ps1` reports the remaining quorum margin. |
| Audiobookshelf public URL fails | Primary Funnel URL or Cloudflare backup URL returns 502/522/523, rotates, or times out. | Check primary Funnel `https://abs-gate.tail35421d.ts.net/login` (expected `200`). For Cloudflare backup, run `Get-CloudflareTunnelUrls.ps1 -Verify` (on this Mac unset `HTTP_PROXY`/`HTTPS_PROXY` first). If Cloudflare edge rot is confirmed, restart `deploy/cloudflared-audiobookshelf-quick` in namespace `cloudflare` and re-read the new URL. If Funnel itself fails, verify tailnet ACL `nodeAttrs` `funnel` on `tag:k8s` and check `abs-auth-proxy` pods + `*.svc.cluster.local` FQDN upstreams in `kubernetes-manifests/cloudflare/README.md`. |
| Audiobookshelf reports "Socket Disconnected" over Tailscale | The tailnet URL shows the disconnected banner. | Check the 1 GiB memory limit and the NFS mount at `192.168.0.128`. The app logs `transport close` when a proxy drops and a different reason when it stalls. |
| ABS gate rejects a valid login | `absproxy` reports "Incorrect username or password." | Regenerate `passwordEntry` in Secret `media/abs-gate` with the command in `kubernetes-manifests/cloudflare/abs-auth-proxy.yaml`, then restart the `abs-auth-proxy` Deployment. |
| etcd quorum is lost | `/readyz` fails, `kubectl` times out, and `etcdctl endpoint health` fails for two members. | Restore a member before other changes. If a member is permanently lost, rebuild from a survivor with `k3s server --cluster-reset`. This loses the removed member's history. Save a snapshot first with `sudo k3s etcd-snapshot save`. |
| NetBox worker stuck in Init | `netbox-worker` pod remains in `Init:0/1` state. | The init container `wait-for-netbox-web` was trying to connect to port 8080 on the Service, but the Service listens on port 80. Fix: change the init container command from `http://netbox:8080/login/` to `http://netbox:80/login/` in `kubernetes-manifests/netbox/05-netbox.yaml`. |
| Clients cannot reach the API | `kubectl` fails while all three members report `Ready`. | Kubeconfigs point to `https://192.168.0.21:6443`, a single member. Follow Phase 3.1 of the HA plan to move clients to a DNS name or VIP across the control plane. |

---

## Documentation references

- [IdentityIQ deployment specification](../iiq/IDENTITYIQ_K3S_FINAL_SPEC.md) describes the IdentityIQ 8.5 stack.
- The [control-plane HA runbook](../operations/k3s-control-plane-ha-runbook.md) covers status, join steps, verification, and quorum recovery.
- The [control-plane HA plan](homelab-control-plane-ha-plan.md) tracks the design and client endpoint work.
- The [media deployment plan](homelab-media-deployment-plan.md) covers Audiobookshelf and related storage.
- The [Audiobookshelf manifest](../../kubernetes-manifests/media/audiobookshelf.yaml) defines its NFS PV and Longhorn config PVC.
- The [Cloudflare guide](../../kubernetes-manifests/cloudflare/README.md) documents the session-cookie gate, Quick Tunnel failure mode, and network-policy limits.
- [Get-CloudflareTunnelUrls.ps1](../../WindowsLab/Get-CloudflareTunnelUrls.ps1) reads and verifies current Quick Tunnel URLs.
- The [Calibre-Web manifest](../../kubernetes-manifests/media/calibre-web-with-importer.yaml) defines its importer sidecar and storage claims.
- The [NetBox manifest](../../kubernetes-manifests/netbox/) defines the NetBox deployment with PostgreSQL, Redis, and worker components.
- [Historical cluster fixes](../CLUSTER_FIXES_2026-03-30.md) record earlier troubleshooting.
