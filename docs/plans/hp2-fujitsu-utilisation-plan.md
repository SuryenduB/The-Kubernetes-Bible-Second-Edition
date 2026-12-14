# HP-2 and Fujitsu: better-use plan (for review)

Status: **assessment only — no changes made on either machine.**
Date: 2026-12-12
Live inventory: `WindowsLab/logs/inventory-hp2-20261212.txt` and `inventory-fujitsu-20261212.txt`

## 1. What these machines actually are

| | **HP-2** (`192.168.0.122`, `DESKTOP-EAJUV53`) | **Fujitsu ESPRIMO C720** (`192.168.0.75`, `DESKTOP-8D64UC6`) |
|---|---|---|
| OS | Windows 10 Home 19045 | Windows 10 Pro 19045 |
| CPU | Celeron N3050, 2C/2T, 1.6 GHz | Core i3-4150, 2C/4T, 3.5 GHz |
| RAM | 7.86 GiB (one 8 GiB stick @ 1600) | 3.89 GiB (one 4 GiB stick @ 1600) |
| Free RAM at check | ~5.05 GiB | ~2.60 GiB |
| Disk | 127.3 GB C:, 89.6 GB free, SSD | 499.4 GB C:, 454.6 GB free, 500 GB HDD |
| Network | 100 Mbps Ethernet, static `.122`; Wi-Fi disconnected | 1 Gbps Ethernet, DHCP `.75` |
| Hyper-V | Windows Home: not available; firmware virtualization disabled | Windows 10 Pro: supported (firmware on), Hyper-V feature currently **disabled** |
| Containers | No Docker/Podman/WSL | No Docker/Podman/WSL |
| Tailscale | Not installed | Not installed |
| RDP | Disabled (`fDenyTSConnections=1`) | Disabled |
| Firewall | **All profiles disabled** | All profiles enabled |
| Other | Beszel agent on 45876; SMB/RPC listening; 101 services | SMB/RPC listening; 76 services |
| License | Windows 10 Core, activated | Windows 10 Pro, activated |
| Current state | Idle lab client; not a K3s/Tailscale node | Idle lab client; not a K3s/Tailscale node |

Both are Windows 10, which reached end of support on **2025-10-14**. Neither is officially Windows 11 hardware (N3050 and i3-4150 are below the requirements), so this is an EOL constraint, not a temporary one. That shapes the whole plan: treat them as isolated lab machines, not internet-facing or data-critical servers.

At the inventory check both were nearly idle (CPU load ~2%). They are not actively running workloads, but they are also not K3s nodes, Tailscale nodes, or Hyper-V hosts today.

## 2. What the numbers mean

- **HP-2:** 8 GB is enough for a light Windows client and admin work, but the Celeron N3050 (2C/2T), 100 Mbps link, Windows Home/no Hyper-V, and disabled firewall make it unsuitable for servers, backup targets, container hosts, or CI with real builds. It is a good *lab client/jump box*.
- **Fujitsu:** 4 GB is too little to run the host plus a VM (only ~2.6 GB free), so it cannot be a Hyper-V lab host without an upgrade. With 8 GB and an SSD, the i3-4150, 1 Gbps link, and Pro edition make it a credible *small isolated lab host*. Without upgrades, it is a client only.
- **K3s:** do **not** add either to the main Linux/Longhorn cluster as Windows workers. Windows nodes are possible in K3s, but they do not use Longhorn volumes well and add HNS/CNI complexity; the hardware is too weak to add meaningful capacity. If more cluster capacity is the goal, add a proper Linux worker (8+ GB, SSD, 1 Gbps) or a separate lab cluster.

## 3. Options

| Option | HP-2 | Fujitsu | Effort/risk | Best for |
|---|---|---|---|---|
| **A. Lab clients/workstations** | Yes, strong fit | Yes, strong fit | Low | AD/Entra join, GPO, IIS/.NET, PowerShell, RDP client, kubectl/helm, Windows chapter labs |
| **B. Fujitsu isolated Hyper-V lab host** | No (Home/no Hyper-V) | Yes, **only after 8 GB + SSD** | Medium | 1–2 small VMs (Linux, Windows Server eval, Kali) on an internal-only switch |
| **C. Lightweight CI/container host** | Not recommended | Conditional after upgrade | Medium-high | Small trusted builds/containers with resource limits; not K3s/Longhorn |
| **D. Monitoring/backup/log node** | Yes, as agent | Yes, as agent; possible secondary backup target | Low | Beszel/Uptime Kuma monitoring; small backup rotation; not the primary NAS |
| **E. K3s Windows worker** | Not recommended | Not recommended | High | Only a separate Windows-only cluster, not this cluster |
| **F. Retire/power off** | Optional | Optional | Zero | If no lab need after review |

## 4. Recommended path

1. **Keep both as lab clients now; no hardware changes.** Use HP-2 for light client/admin work, Fujitsu for slightly heavier client work. Establish a “lab only” policy: no sensitive data, no internet-facing services, no credentials from real accounts.
2. **Security baseline first (approval required):**
   - Turn HP-2’s firewall back on; keep RDP off; restrict SMB/RPC to the LAN; remove/disable unused services; use a dedicated lab admin account; enable Defender/antivirus; check BitLocker if available.
   - Fujitsu’s firewall is already on; keep RDP/SMB restricted. Both are Windows 10 EOL: decide whether ESU is worth it or plan replacement; do not expose them to the internet.
   - Back up any data that will live on them; test a restore. Snapshots/VM templates are not backups.
   - Add a monitoring agent (Beszel/Uptime Kuma) and alerts. HP-2 already runs Beszel on 45876.
3. **Optional remote access:** if you need to reach them outside the LAN, use Tailscale/ZeroTier (tailnet-only), not port forwarding. Neither has Tailscale today. Install only after the firewall/security review.
4. **Fujitsu lab-host pilot (optional, only if you approve the upgrade):**
   - Add a 4 GB DDR3L-1600 stick to reach 8 GB (check the C720 has a free DIMM slot), and replace the 500 GB HDD with a 2.5" SATA SSD if the bay allows; keep the HDD for storage if practical.
   - Enable Hyper-V, create an **internal-only** virtual switch (no gateway/bridging to the LAN), and run one or two small VMs: a Linux container/Lab VM (1–2 GB) and/or a Windows Server eval (2–4 GB). Use dynamic memory, small fixed disks, snapshots, and auto-stop.
   - No Longhorn, no production workloads, no K3s worker role. Isolate if a separate VLAN/switch is available.
   - Rollback: system restore/VM template and backup before starting; remove the lab VM/network if it is not useful.
5. **CI runner (optional):** only after the security baseline, and preferably on Fujitsu if upgraded. Use a dedicated self-hosted runner with ephemeral jobs, labels, resource limits, and no secrets in the runner; pilot one trusted repo. HP-2 is better used for tiny jobs only, or not at all.
6. **Review after 2–4 weeks:** measure CPU/RAM/disk, power, noise, latency, and whether the lab/CI tasks actually run. Keep what earns its place; retire/power off the rest. Do not add either to the main K3s/Longhorn cluster.

## 5. Per-machine plan

### HP-2 — Windows lab client / admin / light CI (optional)
- **Use for:** AD/Entra lab client, GPO testing, IIS/.NET, PowerShell/RDP client, kubectl/helm, Git, small trusted CI jobs if a runner is needed.
- **Do:** enable firewall; keep RDP off; restrict SMB/RPC; update/ESU decision; backup; monitoring; separate lab account; disable unused services.
- **Don’t:** enable Hyper-V/containers (Home, firmware virtualization disabled, no WSL), use it as a server/backup target over 100 Mbps, add it to K3s/Longhorn, or run long-lived production services.
- **Upgrade:** not practical (8 GB is effectively the practical max; 100 Mbps is the link). Treat it as a client.
- **Success:** runs the chosen lab/CI tasks, firewall on, backup verified, no cluster impact.

### Fujitsu — Windows lab client; optional Hyper-V lab host after upgrade
- **Use for:** same lab-client work; optionally 1–2 small isolated VMs after 8 GB + SSD.
- **Do:** keep firewall on; keep RDP off; restrict SMB/RPC; backup; monitoring; if upgrading, add 4 GB DDR3L and a 2.5" SSD, enable Hyper-V, create an internal-only vSwitch, run small VMs with snapshots/auto-stop; no Longhorn/production/K3s.
- **Don’t:** run VMs on 4 GB (2.6 GB free), use it as a primary NAS, expose it to the internet, or make it a K3s worker.
- **Upgrade:** check DIMM slots and 2.5" bay; DDR3L-1600; BIOS virtualization already enabled. An SSD will help more than RAM for lab responsiveness.
- **Success:** chosen lab/CI tasks run; host stable; VM/network isolated; backups/restores tested; no cluster impact.

## 6. Risks and guardrails

- **Windows 10 EOL:** no normal security updates. Lab-only, isolated, no sensitive data, no internet exposure. ESU or replacement if the risk is unacceptable.
- **Hyper-V isolation:** internal switch only; do not bridge to the LAN; test with a throwaway VM; snapshot before changes; keep a backup/restore path. Do not enable Hyper-V on a machine with important data without a backup.
- **Resource limits:** Fujitsu 4 GB/2.6 GB free; HP-2 8 GB/5 GB free but 2C/2T and 100 Mbps. Do not expect server throughput. Use limits and avoid long-running services.
- **Security:** firewall on, RDP off, SMB/RPC restricted, strong local accounts, Defender, BitLocker if available, physical security. Windows 10 EOL raises the impact of any compromise.
- **Backup:** snapshots are not backups; back up data/VM disks and test restores. Fujitsu’s 1 Gbps and free space make it a plausible *secondary* target, but it must be backed up itself.
- **Network:** prefer a separate lab VLAN/switch if available; otherwise firewall rules and isolation. Use Tailscale/ZeroTier for remote access, not port forwarding. Watch DNS/hostname collisions.
- **Licensing:** Windows Server evaluation, Linux ISOs, and any CI licenses; check before installing.
- **Power/noise:** auto-off/schedule when idle; monitor power and temperature; avoid leaving old desktops powered 24/7 without a reason.

## 7. Decisions I need from you

1. What should these be used for: lab clients only, a Fujitsu lab host, a small CI runner, a backup target, or retire?
2. If a Fujitsu lab host: do you approve adding 4 GB RAM and a 2.5" SSD (8 GB total, SSD boot)? Or keep it a client?
3. Do you want a separate lab VLAN/switch, or keep them on the main LAN with firewall rules?
4. Do you need remote access outside the LAN? If yes, Tailscale/ZeroTier?
5. Is Windows 10 EOL acceptable for lab-only use, or do you want to plan replacement/ESU?
6. Do you want a CI runner at all, or just lab clients?

## 8. Next steps

- Read-only inventory is complete; logs are in `WindowsLab/logs/inventory-hp2-20261212.txt` and `inventory-fujitsu-20261212.txt`.
- **No changes have been made.** On approval: HP-2 firewall/security baseline, monitoring, and (if desired) the Fujitsu hardware check/upgrade and a small isolated Hyper-V pilot.
- If the goal is more K3s capacity, add a proper Linux worker instead; these two are better as lab clients or a separate lab host.