# Windows Lab

This directory holds **two unrelated things**. They share a folder and nothing else — no shared
config, no shared state, no dependency in either direction.

| Concern | What it is | Where it is documented |
|---|---|---|
| **K3s homelab power** | Power on/off, drain and repair for the 11-node K3s cluster whose hosts are physical Windows/Linux machines | [`docs/homelab/how-to-manage-homelab-power.md`](../docs/homelab/how-to-manage-homelab-power.md), [`docs/homelab/`](../docs/homelab/), [`docs/operations/`](../docs/operations/) |
| **AD / IAM lab** | Two independent AutomatedLab + Hyper-V environments holding a working two-forest Active Directory, joined by a shared cross-host network | **This file**, plus [`AutomatedLabAD.ps1`](./AutomatedLabAD.ps1) |

The rest of this document describes the **AD / IAM lab**. For K3s homelab power, follow the runbooks
linked above.

---

## 1. Physical inventory

Five physical Windows machines. **Two** of them act as Hyper-V hosts; the other three are ordinary
lab clients.

| Machine | Role | CPU / RAM | LAN IP | Notes |
|---|---|---|---|---|
| `DELL-1` (`DESKTOP-9ACV9GD`) | Hyper-V host | i7-2600, 16 GB | `192.168.0.123` (LAN, gw `.1`) + `10.250.250.5` (CrossHost, secondary on the same vNIC) | Static. Hosts `IAMLab`. |
| `HP-1` (`DESKTOP-32DRFM7`) | Hyper-V host | i7-6600U, 16 GB | `192.168.0.103` | DHCP on the wired I219-LM. Also has `192.168.0.120` on **Wi-Fi** (currently disconnected). Hosts `Lab0`. |
| `HP-2` | Physical lab client | Celeron N3050, 8 GB | `192.168.0.122` | Static. `OpenSSH_for_Windows_9.5`. |
| Lenovo ThinkCentre (`DESKTOP-F3QNNA5`, `10J0A0GPGE`) | Physical lab client | i3-6100T, 8 GB | `192.168.0.170` | DHCP. OpenSSH verified (`SuryenduB`). |
| Fujitsu ESPRIMO C720 (`DESKTOP-8D64UC6`) | Physical lab client | i3-4150; RAM unverified (older note says 4 GB; owner is unsure whether it is 4 or 8 GB) | `192.168.0.75` | DHCP. OpenSSH verified (`SuryenduB`, restored 2026-12-06). |

> [!IMPORTANT]
> **HP-1 has two interfaces, not two identities — and `.236` is NOT HP-1.**
>
> | Entry | Address | MAC | Interface | State |
> |---|---|---|---|---|
> | `DESKTOP-32DRFM7-1` | `192.168.0.103` | `c8:d3:ff:6a:72:2e` | Ethernet (I219-LM) | **active** — this is HP-1, use this one |
> | `DESKTOP-32DRFM7` | `192.168.0.120` | `f0:d5:bf:26:11:be` | Wi-Fi | inactive — disconnected during troubleshooting |
>
> `192.168.0.236` is the K3s homelab node **`server-236`**, a **Hyper-V guest running on HP-1**
> (MAC `00:15:5d:00:78:2e` — `00:15:5d` is the Hyper-V synthetic OUI). Because it is a guest, it
> disappears from the LAN whenever HP-1 is off, while HP-1 itself stays visible at `.103`. Do not
> read `.236` being absent as "HP-1 is down". `server-236` is recorded in
> [`homelab-nodes.json`](./homelab-nodes.json) and also runs the local Docker registry on `:5000`.

> [!NOTE]
> `AutomatedLabAD.ps1` describes the DELL-1 host as "Dell Vostro 470 | 16GB RAM | 4 Cores |
> Windows 11 Pro". That is the same physical machine as `DELL-1` / `DESKTOP-9ACV9GD` above — the
> OEM string is simply more precise about the model than the marketing name, and the i7-2600's
> 4 cores / 16 GB match the older note.

> [!WARNING]
> `docs/homelab/K3s_Homelab_Template.md` used to record MAC `f0:d5:bf:26:11:be` against
> "HP-1 → hosts `server-236`". That MAC is actually **HP-1's Wi-Fi adapter**, not the guest.
> **Corrected on 2026-10-04** to the wired MAC `c8:d3:ff:6a:72:2e` — it invited exactly the
> `.103`-vs-`.236` confusion above.

### Machine identities, as reported by the gateway

Verified against the Vodafone Station's host table (`192.168.0.1` → Overview → LAN devices):

| Hostname | IP | MAC | Active | Source |
|---|---|---|---|---|
| `DESKTOP-32DRFM7-1` (HP-1) | `192.168.0.103` | `c8:d3:ff:6a:72:2e` | yes | DHCP |
| `DESKTOP-32DRFM7` (HP-1 Wi-Fi) | `192.168.0.120` | `f0:d5:bf:26:11:be` | no | Static |
| `HP-2` | `192.168.0.122` | `fc:3f:db:86:1a:81` | yes | Static |
| `DELL-1` | `192.168.0.123` | `5c:f9:dd:6b:7b:cf` | yes | Static |
| `DESKTOP-F3QNNA5` (Lenovo ThinkCentre) | `192.168.0.170` | `00:23:24:bd:64:3f` | yes | DHCP |
| `DESKTOP-8D64UC6` (Fujitsu ESPRIMO C720) | `192.168.0.75` | `90:1b:0e:3c:59:08` | yes | DHCP |
| `NASECDE55` (NAS) | `192.168.0.128` | `00:08:9b:ec:de:55` | yes | Static |

> [!NOTE] DELL-1 also carries `10.250.250.5/24` on its Hyper-V `vEthernet (External)` management
> vNIC as a secondary CrossHost/management address. `192.168.0.123` is the LAN address with gateway
> `192.168.0.1`; both were verified on 2026-12-15.

The gateway is a Vodafone Station (Technicolor `CGA4233DE`, firmware `6.0.0L-R36`). To re-check
these yourself: log in at `http://192.168.0.1`, open **Overview**, expand the LAN list, and click a
device row to see its IP/MAC/state.

---

## 2. Two labs, deliberately not merged

The architecture is intentionally split into **two independent AutomatedLab environments** on two
separate physical hosts. They are **not** joined into a single lab definition, and must not be
merged — each has its own AD forest, its own subnet, and its own router VM.

### DELL-1 — AutomatedLab `IAMLab` (`lab.local`)

```text
DELL-1  192.168.0.123
├── Hyper-V
├── IAMLab (Internal) — 192.168.100.0/24
│   ├── DC01              192.168.100.10
│   ├── ROUTER01          192.168.100.1  (IAMLab / gateway)
│   │                     192.168.0.130  (External, static)
│   │                     10.250.250.1   (CrossHost)
│   └── SRV01             192.168.100.20
└── External switch → physical LAN 192.168.0.0/24
```

> [!NOTE] DELL-1's `vEthernet (External)` also carries `10.250.250.5/24` as a secondary
> CrossHost/management address. `192.168.0.123` remains the LAN address with gateway
> `192.168.0.1`.

### HP-1 — AutomatedLab `Lab0` (`mim.com`)

```text
HP-1  192.168.0.103
├── Hyper-V
├── Lab0 (Internal) — 192.168.11.0/24
│   ├── DC1               192.168.11.3
│   ├── Router1           192.168.11.4    (Lab0 / gateway)
│   │                     192.168.0.115   (External, static)
│   │                     10.250.250.2    (CrossHost)
│   └── Ubuntu
└── "WiFI External" switch → Intel(R) Ethernet Connection I219-LM @ 1 Gbps
                             → physical LAN 192.168.0.0/24
```

> [!WARNING]
> **HP-1's external switch is named `WiFI External`, but it is bound to wired Ethernet** — the
> `Intel(R) Ethernet Connection I219-LM` at 1 Gbps. The name is historical and actively misleading.
> The physical Wi-Fi adapter held `192.168.0.120` but was **disconnected** during troubleshooting.
> `192.168.0.103` is the address that matters for HP-1.

---

## 3. CrossHost — the shared network between the two hosts

Both hosts sit on the same physical LAN, so the two labs can reach each other without being merged.
Each host's external switch carries a **CrossHost NIC**, and those two NICs talk to each other
directly on `10.250.250.0/24`:

```text
                Physical LAN  192.168.0.0/24
                          │
              ┌───────────┴───────────┐
              │                       │
           DELL-1 .123             HP-1 .103
              │                       │
     Hyper-V External        "WiFI External"
              │                       │
      CrossHost NIC            CrossHost NIC
              │                       │
     10.250.250.1 ──────────── 10.250.250.2
              │                       │
          ROUTER01                 Router1
```

The domain controllers were then given CrossHost interfaces as well:

| Computer | Forest | CrossHost IP | Default gateway |
|---|---|---|---|
| `DC01.lab.local` | `lab.local` | `10.250.250.10` | **none** |
| `DC1.mim.com` | `mim.com` | `10.250.250.11` | **none** |

> [!IMPORTANT]
> The CrossHost interfaces on the DCs deliberately have **no default gateway**. They exist only for
> the inter-host lab network. Adding a gateway here would put ordinary LAN/Internet routing back on
> the path and reintroduce the failure described in §5.

### Verified connectivity

```text
Router1    10.250.250.2  → 10.250.250.1    ✓
ROUTER01   10.250.250.1  → 10.250.250.2    ✓
DC1        10.250.250.11 → 10.250.250.10   ✓
```

### DC Locator resolves across both forests

```powershell
nltest /dsgetdc:mim.com
  → DC1.mim.com
  → 10.250.250.11

nltest /dsgetdc:lab.local
  → DC01.lab.local
  → 10.250.250.10
```

---

## 4. Forest trust

```text
   lab.local   ⇄  Bidirectional Forest Trust ⇄   mim.com
```

```powershell
Get-ADTrust
  TrustType        : Uplevel
  Direction        : BiDirectional
  ForestTransitive : True
```

This is **not** a paper trust. A real cross-forest directory query from `DC01` against the other
forest succeeds:

```powershell
Get-ADUser -Filter * -Server "DC1.mim.com" -Credential $cred
```

returning `Administrator`, `Guest`, `krbtgt`, `a681990`, `a731098`.

So the lab is a functioning distributed, multi-forest Active Directory across two physical Hyper-V
hosts.

---

## 5. The abandoned approach: routing `192.168.100.0/24` ↔ `192.168.11.0/24`

> [!CAUTION]
> **Do not retry this.** It was attempted first and abandoned.

The original plan was to make the two lab networks talk by **routing** between them — RRAS, static
routes, IP forwarding. That did **not** produce reliable connectivity. The CrossHost design in §3
replaced it, and works. If you find yourself configuring RRAS static routes between the two lab
subnets, you are re-entering a dead end.

---

## 6. Known caveat: `10.250.250.0/24` is not isolated

`10.250.250.0/24` is a **logical** lab subnet riding over the shared physical
`192.168.0.0/24` Ethernet network. It is **not physically isolated** — anything else on the LAN can
reach it, and it can reach them.

A **VLAN** is the cleaner long-term implementation if true Layer-2 isolation is ever needed. Until
then, treat `10.250.250.0/24` as a trusted, lab-only range and do not put production or
untrusted-adjacent traffic on it.

---

## 7. Physical-host SSH (separate concern)

Configuring OpenSSH on the five physical Windows machines uses the common local account
**`SuryenduB`**. This work is **unrelated to the AD/CrossHost networking above** — do not conflate
the two, and do not treat an SSH problem as a lab-network problem.

The `SuryenduB` password is stored in the SecretStore vault `LocalStore` as **`windows-homelab-ssh`**
(stored 2026-12-12; it is *not* the Linux sudo password `k3s-homelab-sudo`). Claim it without
writing it to a file:

```powershell
$ss = Get-Secret -Name windows-homelab-ssh -Vault LocalStore
$env:SSHPASS = [System.Net.NetworkCredential]::new('', $ss).Password
sshpass -e ssh SuryenduB@192.168.0.122 "shutdown /s /f /t 10"
```

Notes from the 2026-12-12 power-down: `HP-2` `.122` and the Lenovo `.170` accept the command as
shown. `DELL-1` `.123` printed its shutdown reason-code table and stayed up when ` /c "<comment>"`
was appended; the plain form above worked. Give each host 60–90 s and confirm with
`nc -z <ip> 22` before moving on.

Confirmed working on HP-1:

```text
sshd      Running
Startup   Automatic
TCP 22    Listening
192.168.0.103:22   works locally
```

> [!WARNING]
> **HP-1's host cannot be reached from the LAN — confirmed NIC-level receive fault (2026-10-04).**
>
> **Symptom:** the host answers ARP but never answers ICMP or TCP, from *any* LAN client (Mac and
> DELL-1 both fail). The guest `server-236` (`.236`) on the same physical NIC is reachable the
> whole time. Broadcast works, unicast to the host does not.
>
> Ruled out **by test**, not by inference:
>
> | Hypothesis | Result |
> |---|---|
> | Firewall / `NetworkCategory` | ❌ all profiles `Enabled=False`; `vEthernet (WiFI External)` is `Private` |
> | WFP / Azure-VFP vSwitch extensions | ❌ both `Enabled=False`; only `Microsoft NDIS Capture` is on |
> | Port ACLs on the management-OS vNIC | ❌ `Get-VMNetworkAdapterAcl` returns nothing |
> | Checksum / LSO offloads | ❌ disabled on **both** `Ethernet` and `vEthernet (WiFI External)` — no change |
> | VMQ / SR-IOV | ❌ not present on this NIC (`Get-NetAdapterVmq` / `Get-NetAdapterSriov` return no objects) |
> | IP address / duplicate IP | ❌ fails on `.103` **and** `.105`; no duplicate-IP events; no duplicate MAC on the LAN |
> | Switch port | ❌ cable moved `g9` → `g16`, no change |
> | MAC address | ❌ Hyper-V locks the management-OS MAC to the physical NIC (`Set-VMNetworkAdapter -StaticMacAddress` → *"cannot be set for a management OS adapter"*; the `Network Address` advanced property is also rejected) |
> | Hyper-V / the vSwitch | ❌ fails identically with `Disable-NetAdapterBinding -ComponentID vms_pp` **and** a static IP on the bare `Ethernet` adapter |
> | The MAC itself | ❌ a brand-new MAC (`00-1b-21-3c-4d:5e`) is answered on ARP but still gets no unicast reply |
>
> **Confirmed cause:** the **Intel I219-LM does not receive inbound unicast addressed to its own
> MAC**, while continuing to accept broadcast. Because the new MAC also fails, it is the NIC/driver
> receive path — not a stale switch FDB entry and not a stale MAC filter.
>
> **Workaround:** bind the external vSwitch to a **USB Gigabit Ethernet adapter** instead of the
> onboard I219-LM:
> `New-VMSwitch -Name "WiFI External" -NetAdapterName "<USB NIC>" -AllowManagementOS $true`.
> Optionally try HP's OEM I219-LM driver first, but expect the USB adapter to be the reliable fix.
>
> Until then, reach HP-1 over **Chrome Remote Desktop** (outbound), which is unaffected.
>
> All of the above was collected with `WindowsLab/Get-HP1NetworkDiagnostics.ps1` (read-only).
>
> This is deliberately *not* part of the working AD/CrossHost architecture — do not treat it as a
> regression against §3.

### For contrast: SSH that does work

| Host | Address | Banner |
|---|---|---|
| `DELL-1` | `192.168.0.123` (+ `10.250.250.5`) | `SSH-2.0-OpenSSH_for_Windows_7.7` (stock Windows build) |
| `HP-2` | `192.168.0.122` | `SSH-2.0-OpenSSH_for_Windows_9.5` (manually installed) |

The version difference is the useful signal: `HP-2` has a manually installed OpenSSH, `DELL-1` only
the stock Windows one.

Note that the K3s homelab SSH usernames are **case-sensitive** and differ per machine
(`suryendub` on the Ubuntu workers and `server-252`, `SuryenduB` only on `server-236`) — see
[`homelab-nodes.json`](./homelab-nodes.json) and
[`docs/homelab/how-to-manage-homelab-power.md`](../docs/homelab/how-to-manage-homelab-power.md).

---

## 8. Build script and known drift

[`AutomatedLabAD.ps1`](./AutomatedLabAD.ps1) is the AutomatedLab build script for **DELL-1's
`IAMLab` only**. It is the original, pre-CrossHost version and **does not describe the current
topology**. Read it as "how `IAMLab` was first built", not as the current architecture.

What the script encodes vs. what is actually deployed:

| Item | In `AutomatedLabAD.ps1` | Actually deployed |
|---|---|---|
| `ROUTER01` NICs | 2 — internal `192.168.100.1` static, external DHCP | 3 — internal `192.168.100.1`, external **static `192.168.0.130`**, CrossHost `10.250.250.1` |
| `DC01` NICs | 1 — `192.168.100.10` | 2 — `192.168.100.10` + CrossHost `10.250.250.10` |
| CrossHost switch | not defined | exists on both hosts |
| `Lab0` / HP-1 | not present at all | separate lab on a separate host |
| Forest trust | not present at all | bidirectional, working |

**This drift is expected and the script is intentionally left as-is.** The CrossHost interfaces were
added *after* `Install-Lab` had already deployed the lab, so they cannot be expressed in the
AutomatedLab definitions — AutomatedLab only builds networking at initial deploy time. Reproducing
the current topology means deploying the lab from the script and then adding the CrossHost NICs by
hand, as was done here.

Lab VM sizing and OS, as defined by the script:

| VM | Forest role | RAM | vCPU | OS |
|---|---|---|---|---|
| `ROUTER01` | RRAS router / NAT | 1 GB | 1 | Windows Server 2022 Standard Evaluation (Core) |
| `DC01` | RootDC + AD DS + DNS | 2 GB | 1 | Windows Server 2022 Standard Evaluation (Core) |
| `SRV01` | Member server / Entra Connect host | 4 GB | 2 | Windows Server 2022 Standard Evaluation (Desktop Experience) |

Two non-obvious things the script works around, worth preserving if you rebuild:

- **RRAS must be reinstalled as `RoutingOnly`** after `Install-Lab`. AutomatedLab's `Routing` role
  installs RRAS with VPN components that need machine certificates, which makes the service fail.
- **DNS forwarders must be set on `DC01`** post-build. AutomatedLab configures AD-integrated DNS but
  no external forwarders, so domain-joined VMs resolve `lab.local` but nothing external — breaking
  Windows Update and Entra Connect endpoint reach.

Lab VM credentials are defined in `AutomatedLabAD.ps1` (`Set-LabInstallationCredential` /
`Add-LabDomainDefinition`) and are intentionally **not** duplicated here.

---

## 9. Extension points

This foundation is intended to be extended with:

- additional forests
- member servers
- AD CS (certificate services)
- DNS scenarios
- identity / IAM testing
- privileged access
- additional trusts
- more sophisticated cross-host networking

When extending, preserve the two invariants that make the current setup work:

1. **Do not merge `IAMLab` and `Lab0`.** They stay independent AutomatedLab environments.
2. **CrossHost DC interfaces stay gateway-less.** Routing is what already failed once (§5).

---

## 10. Reaching HP-1 from the Mac: reverse SSH tunnel

**Never dial HP-1 directly.** Inbound TCP to HP-1 is filtered at the host, and the firewall profile
doing it is not locally writable — HP-1 is Entra-joined (`azuread\fnulnu`), so the policy store wins:

| Attempt | Result |
|---|---|
| `netsh advfirewall set allprofiles settings localfirewallrules enable` | *"This setting can only be changed when configuring a Group Policy object (GPO) store."* |
| `Set-NetFirewallProfile -All -AllowLocalFirewallRules True -PolicyStore ActiveStore` | `Windows System Error 50`, "The request is not supported" (each profile) |

`ActiveStore` reads `AllowLocalFirewallRules False` while the persistent store reads `True`, so the
local allow rules for 22/3389/5985/445 never take effect. Wi-Fi reports `NetworkCategory Private`, so
this is not the usual public-profile mistake.

**Outbound works**, so HP-1 dials this Mac and keeps a reverse tunnel open:

```text
HP-1  localhost:22  ──outbound ssh──▶  this Mac  127.0.0.1:2222
```

The Mac's listener is sshd's own loopback bind, so no extra port is opened on either host.

### Status: working (2026-12-06)

HP-1 ran `hp1-bridge-setup.ps1` and the tunnel is up, verified from this Mac:

| Check | Result |
|---|---|
| `ssh -o BatchMode=yes hp-1 "hostname"` | **`DESKTOP-32DRFM7`** |
| `ssh hp-1 hostname` (plain alias, the way any agent calls it) | **`DESKTOP-32DRFM7`** |
| `whoami` over the tunnel | `desktop-32drfm7\suryendub` |
| `nc -z 127.0.0.1 2222` | open |
| `ssh -G hp-1` | `hostname 127.0.0.1`, `port 2222`, `user SuryenduB`, `identityfile ~/.ssh/hp1_bridge`, `identitiesonly yes` |
| HP-1's key in this Mac's `~/.ssh/authorized_keys` | one line, `restrict,port-forwarding,permitlisten="2222"` |
| `HP1-ReverseTunnel` scheduled task on HP-1 | `Status: Ready` (AtLogOn trigger) |
| **Forced drop**: `taskkill /F /IM ssh.exe` on HP-1 | 2222 closed within 3 s, **reopened by the 15 s keepalive loop**, `ssh hp-1` answered again — self-healing confirmed |

The bootstrap endpoint was removed once the key was registered, and the tunnel kept working without
it; `WindowsLab/install-hp1-bootstrap.sh` brings it back if HP-1 ever has to be rebuilt.

### Check it

```bash
WindowsLab/check-hp1-tunnel.sh
```

```text
hp-1 tunnel check — 2026-12-06 18:15:25
  listener 127.0.0.1:2222            OPEN
  tunnel key on this Mac             registered (restricted to port 2222)
  ssh -o BatchMode=yes -o ConnectTimeout=8 hp-1 hostname OK: DESKTOP-32DRFM7
  HP-1 autostart task                Ready
  HP-1 tunnel client                 running

verdict: HEALTHY
```

It tests both halves — the listener HP-1 builds, and a real `BatchMode` login over it — and when it
fails it names the link that broke, reading HP-1 through the tunnel where it can and this Mac's
`~/.ssh/authorized_keys` for the rest. Exit status: `0` healthy, `1` down, `2` bound but unusable.

| Verdict | Meaning / what to do |
|---|---|
| `DOWN — HP-1's tunnel key is not registered on this Mac` | HP-1's client can never authenticate, so no tunnel is ever built. Run `WindowsLab/hp1-register-key.sh '<key from HP-1>'`, or re-run the bootstrap on HP-1 |
| `DOWN — this Mac is ready …, but nothing is dialing in from HP-1` | key is fine; the tunnel simply is not being built — HP-1 logged off, `HP1-ReverseTunnel` missing, or its client failing. The script prints the three console commands to read on HP-1 |
| `DEGRADED — the tunnel is up but the login was refused` | HP-1's sshd does not accept `~/.ssh/hp1_bridge`: re-run `hp1-bridge-setup.ps1` on HP-1 |
| `DEGRADED — tunnel bound, but HP-1's own sshd refused` | the `sshd` service on HP-1 is down (`Get-Service sshd`) |

Exercised for real: the healthy path, the "nothing is dialing in" verdict (by killing HP-1's client and
running the check inside the 15-second window before the loop healed it), and the "key not registered"
verdict via `HP1_CHECK_AUTH=/dev/null`, which points the key check at another file so the real
`authorized_keys` is untouched. The two `DEGRADED` branches need a deliberately broken key on HP-1 and
were not simulated.

Console notes from getting here, still relevant if HP-1 is rebuilt — Chrome Remote Desktop drops
keystrokes unless its tab is the foreground tab for the whole interaction, and an idle session dies
once input arrives:

- `curl.exe` there can perform the fetch but **cannot write** into `C:\WINDOWS\system32`: the request
  shows up in the server log, yet no file appears, so running the downloaded batch then says *"The term
  '.\s.bat' is not recognized"*. `cd ..\temp` first, or write to an explicitly writable directory.
- HP-1's `PATH` does not include `System32`, so a `.bat` must call
  `C:\Windows\System32\curl.exe` and `...\v1.0\powershell.exe` by absolute path — bare `curl.exe`
  silently does nothing.

### Rebuilding it from scratch (only if the tunnel is lost)

`WindowsLab/install-hp1-bootstrap.sh` republishes the payload behind a **launchd agent**, so no agent
session has to be running while HP-1 is bootstrapped (verified: HTTP 200, launchd restarted the
service with a new PID after `kill -9`, and the served file was byte-identical to the repo copy).

| Piece | Where |
|---|---|
| server | `WindowsLab/hp1-bootstrap-server.py` |
| agent | `WindowsLab/com.hp1bridge.bootstrap.plist` → `~/Library/LaunchAgents/com.hp1bridge.bootstrap.plist` |
| running copy | `~/Library/Application Support/hp1bridge-bootstrap/` (launchd cannot read `~/Documents` — macOS TCC) |
| log | `~/Library/Logs/hp1bridge-bootstrap.log` |
| published URL | `~/Library/Application Support/hp1bridge-bootstrap/endpoint.txt` |

Manage it with `WindowsLab/install-hp1-bootstrap.sh` (install, and republish after editing the
payload) or `WindowsLab/install-hp1-bootstrap.sh --remove`.

On **HP-1**, in an **elevated** PowerShell, with its console focused:

```powershell
irm 100.98.66.97:8080/|iex
```

What you should see while it runs, in order:

```text
[1/4] Authorising the Mac agent key for logins to HP-1
      key added
[2/4] Preparing the tunnel identity
      new key created
[3/4] Writing the keepalive loop
[4/4] Registering autostart and starting the tunnel
Tunnel log (last lines):
Registering this key with the Mac at http://100.98.66.97:8080/p
  registered.
Then, from the Mac:   ssh hp-1
```

`registered.` is the line that matters: it means HP-1's tunnel key landed in this Mac's
`~/.ssh/authorized_keys` (restricted to `permitlisten="2222"`, no shell). If it instead says
`registration failed`, run here: `WindowsLab/hp1-register-key.sh '<key printed above>'`.

Then, on this Mac:

```bash
nc -z 127.0.0.1 2222                              # tunnel bound by HP-1
ssh -o BatchMode=yes hp-1 "hostname"              # expect: DESKTOP-32DRFM7
grep -c hp1-reverse-tunnel ~/.ssh/authorized_keys # expect: 1
```

If it does not come up: on HP-1 `Get-Content C:\ProgramData\hp1bridge\tunnel.log -Tail 20`, and
`Get-ScheduledTask HP1-ReverseTunnel` to confirm the logon task exists. `Permission denied
(publickey)` in that log means the key was not registered here yet; nothing listening on 2222 means
the tunnel is not running on HP-1.

### Use it

```bash
ssh hp-1          # ~/.ssh/config: hp-1/hp1 -> 127.0.0.1:2222, user SuryenduB, key ~/.ssh/hp1_bridge
```

Every coding agent on this Mac reaches HP-1 that way. Two dedicated keys, one per direction:

| Key | Lives on | Authorised on | Purpose |
|---|---|---|---|
| `~/.ssh/hp1_bridge` | Mac | HP-1 `C:\ProgramData\ssh\administrators_authorized_keys` | Mac → HP-1 login |
| `C:\ProgramData\hp1bridge\id_ed25519` | HP-1 | Mac `~/.ssh/authorized_keys`, restricted to `permitlisten="2222"` | HP-1 → Mac tunnel only (no shell) |

### If you cannot use the one-liner

Copy `WindowsLab/hp1-bridge-setup.ps1` to HP-1 and run it from an elevated PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File .\hp1-bridge-setup.ps1
```

It self-registers exactly like the one-liner. Pass `-RegisterUrl ''` to skip that and print the key
for `WindowsLab/hp1-register-key.sh` on this Mac instead.

### Verify and troubleshoot

```bash
nc -z 127.0.0.1 2222 && ssh hp-1 hostname     # from the Mac
```
```powershell
Get-Content C:\ProgramData\hp1bridge\tunnel.log -Tail 20   # on HP-1
```

An `Permission denied (publickey)` in that log means HP-1's key is not registered on the Mac yet;
`nc` refusing means the tunnel is down and HP-1 has not reconnected.

### Limits worth knowing

- The task triggers **AtLogOn**, so the tunnel exists while HP-1 has a logged-on session. There is no
  service-mode variant, because the loop must run as the user who owns the key.
- **If the tunnel is down, no agent on the Mac can restart it remotely.** The ways back in are Chrome
  Remote Desktop (outbound, unaffected by the filter) or the physical console. That is the price of a
  dial-out design; a firewall rule from the Intune policy would remove it.
- The tunnel gives SSH only. It does not make HP-1's WinRM, SMB or RDP reachable — forward those ports
  separately if they are ever needed.

---

## 11. Two-tier PKI (ADCS) on HP-1

A two-tier ADCS PKI runs **on HP-1**, inside the existing `mim.com` forest — no new forest and no new
domain. Two extra Hyper-V guests sit on `Lab0` next to `DC1`/`Router1`. HP-1 was chosen because it is
the only stable Hyper-V host available: DELL-1 is powered off, HP-2 runs Windows **Home** (no Hyper-V),
the Lenovo has ~1.9 GB free, and the Fujitsu has Hyper-V disabled.

```text
HP-1  192.168.0.103
└── Hyper-V
    ├── CA-ROOT      Lab0 192.168.11.20   Mgmt 192.168.130.20   MAC 00155D9A0020 / 00155D9A0120
    │   MIM Root CA        Stand-alone Root CA (CAType 3)          2026-12-06 → 2046-12-06
    ├── CA-ISSUING   Lab0 192.168.11.21   Mgmt 192.168.130.21   MAC 00155D9A0021 / 00155D9A0121
    │   MIM Issuing CA     Stand-alone Subordinate CA (CAType 4)   2026-12-06 → 2027-12-06
    │                      joined to mim.com, issued by MIM Root CA
    ├── DC1          192.168.11.3
    └── Router1      192.168.11.4
```

| VM | Role | `Lab0` IP | Mgmt IP (`ALLovesLinux`) | CA name | Type | Cert validity |
|---|---|---|---|---|---|---|
| `CA-ROOT` | Root CA (keep it shut down between ceremonies) | `192.168.11.20` | `192.168.130.20` | `MIM Root CA` | `CAType 3` — Stand-alone Root | **2026-12-06 → 2046-12-06** |
| `CA-ISSUING` | Issuing CA, domain-joined to `mim.com` | `192.168.11.21` | `192.168.130.21` | `MIM Issuing CA` | `CAType 4` — Stand-alone Subordinate | **2026-12-06 → 2027-12-06** |

Both guests were built from
`C:\AutomatedLab-VMs\BASE_WindowsServer2022DatacenterEvaluation(DesktopExperience)_10.0.20348.587_50.vhdx`
with an injected `unattend.xml`. AutomatedLab itself is unusable here (its module fails to parse), and
unattend TCPIP identifier matching did not take on this base image, so addresses are pinned by **static
MAC matching**: `00155D9A002x` on `Lab0`, `00155D9A012x` on the management NIC.

The second NIC exists because the host's `vEthernet (Lab0)` adapter is **"Not Present"** and toggling
`AllowManagementOS` does not recreate it. Management therefore runs over the internal `ALLovesLinux`
switch (host `192.168.130.1`), which is how these two guests are reached with WinRM.

All four VMs (`DC1`, `Router1`, `CA-ROOT`, `CA-ISSUING`) carry `AutomaticStartAction Start` (15 s
delay) / `AutomaticStopAction ShutDown`, so the PKI comes back with HP-1.

Credentials: local `.\Administrator` / `P@ssw0rd123!`; domain `MIM\Administrator` / `Somepass1`.
Artifacts are in `C:\PKI\` on both guests (`RootCA.cer`, the issued sub-CA certificates,
`test-issued.cer`, logs).

### Endpoints

| URL | What it serves |
|---|---|
| `http://CA-ISSUING.mim.com/CertEnroll/MIM Issuing CA.crl` | issuing-CA base CRL (delta: `MIM Issuing CA+.crl`) |
| `http://CA-ISSUING.mim.com/CertEnroll/MIM Root CA.crl` | root CRL, mirrored here so the issuing CA can validate its own chain |
| `http://CA-ISSUING.mim.com/certsrv/` | ADCS Web Enrollment |

IIS on `CA-ISSUING` serves `C:\Windows\System32\CertSrv\CertEnroll` through a `CertEnroll` virtual
directory on the Default Web Site — created by hand, because installing the Web Enrollment role does
**not** create it. `.crl` / `.crt` / `.cer` MIME types are registered.

### Verified state (2026-12-06)

- `certutil -cainfo` → `CA type: 3 -- Stand-alone Root CA` and `CA type: 4 -- Stand-alone Subordinate CA`.
- `certutil -ping` on both → `ICertRequest2 interface is alive`.
- Issuing CA chain builds valid: `CN=MIM Issuing CA -> CN=MIM Root CA`, empty `ChainStatus`.
- An end-entity certificate (`CN=test.mim.com`, serverAuth) was requested, approved and issued;
  `certutil -verify` reports `dwErrorStatus = 0` on both chain elements and a fresh CRL
  (`CERT_TRUST_HAS_PREFERRED_ISSUER`).
- `mim.com` unaffected: `nltest /dsgetdc:mim.com` → `\\DC1.mim.com`, `192.168.11.3`.

### Verified state (2026-12-09)

Re-verified after the physical hosts were powered back on. Findings:

- **Startup is not fully automatic.** With the host up since 2026-12-06 20:18, `CA-ROOT`/`CA-ISSUING` had
  ~2 d 12 h uptime but `DC1` and `Router1` were **Off** although all four carry
  `AutomaticStartAction Start` / 15 s delay. Starting them by hand brought the whole chain up:
  all four `Running` with heartbeat `OK`. Until this is understood, treat "power on HP-1" as
  "power on HP-1, then check and start `DC1`/`Router1`".
- `DC1`: `NTDS`, `Netlogon`, `DNS`, `KDC` all `Running`; `nltest /dsgetdc:mim.com` → `\\DC1.mim.com`,
  `192.168.11.3`.
- `CA-ISSUING`: `certsvc` `Running`/`Automatic`, `Test-ComputerSecureChannel` → `True` after `DC1` came
  up, `certutil -ping` → `ICertRequest2 interface is alive (16 ms)`.
  `http://CA-ISSUING.mim.com/CertEnroll/MIM Issuing CA.crl` → 200 (796 b),
  `…/MIM Root CA.crl` → 200 (708 b), `…/certsrv/` → 200 (3 683 b).
- **The root CA is now published in AD** (`C:\Temp\hlab\publish-root-to-ad.ps1`, `RESULT: PASS`):
  `certutil -dspublish -f MIMRootCA.cer RootCA` exit 0, writing
  `CN=MIM Root CA,CN=Certification Authorities,CN=Public Key Services,CN=Services,CN=Configuration,DC=mim,DC=com`
  **and** the matching `CN=AIA` object. Root thumbprint `28027A1FC9226F7A88CDE7E2E5A79844E203EFE0`,
  valid until 2046-12-06. `CA-ISSUING` has the root in its local `Root` store; the **enterprise**
  store does not show it yet (normal — it syncs on the next group-policy cycle).
- This does not contradict the *Enterprise CA* limitation below: `Install-AdcsCertificationAuthority
  -CAType EnterpriseSubordinateCA` still fails at its AD-publish step. Publishing the root's
  certificate as a `RootCA` trust anchor is a different, supported operation and it worked here.

### Why stand-alone and not Enterprise

The natural build — an **Enterprise** Subordinate CA, so domain members autoenrol — is **not possible in
this forest** without repairing its schema. `Install-AdcsCertificationAuthority -CAType
EnterpriseSubordinateCA` fails at the AD-publish step with `0x80072082 ERROR_DS_RANGE_CONSTRAINT`, and
the directory rejects the objects it needs:

| Probe (as `MIM\Administrator`, LDAP to `192.168.11.3`) | Result |
|---|---|
| add `pKIEnrollmentService` under `CN=Enrollment Services` with `cn` only, then with `dNSHostName` | succeeds |
| same object plus the `certificate` attribute (even 100 bytes of zeros) | `CommitChanges` → *"The specified directory service attribute or value does not exist"* |
| add `certificationAuthority` under `CN=Certification Authorities` with `cACertificate` | *"…did not satisfy one or more constraints associated with the class of the object"* |
| `CN=Certificate Templates` | **0** objects |

`cACertificate` itself is healthy in the schema (`rangeLower 1`, `rangeUpper 32768`), so this is a
partial / non-standard PKI schema rather than a size limit. Repairing it means a forest schema
operation (`adprep /forestprep` or an explicit schema update) — deliberately **not** performed on the
owner's live `mim.com` forest. Consequences: no AD-published templates, no autoenrolment, no
`certutil -dspublish`; every request is manual (`certutil`/`certreq` or the `/certsrv` page). The
issuing CA is still **domain-joined** and uses `mim.com` for DNS and machine identity.

Note also that `mim.com` publishes a stray `A` record for `192.168.0.115`; nothing in this build depends
on the domain name resolving to a single address, but AD lookups by *hostname* can pick a dead address,
while LDAP to `192.168.11.3` always works.

### The three workarounds that made it work

**1. `certutil -installcert -f -silent` is the only path that completes a subordinate install.**

Every "supported" route fails on this build:

| Path | Failure |
|---|---|
| `Install-AdcsCertificationAuthority -CAType StandaloneSubordinateCA -CertFile <cer>` | `0x8007000d ERROR_INVALID_DATA` — for both PEM and DER |
| `Install-AdcsCertificationAuthority -CAType EnterpriseSubordinateCA -OutputCertRequestFile` | `0x80072082 ERROR_DS_RANGE_CONSTRAINT` (the AD publish above) |
| `certutil -installcert` **without** `-silent` | hangs indefinitely: hidden prompt, no console, no output |
| `certreq -accept` / `certreq -accept -machine` | hangs the same way |
| hand-written `CACertHash` + `SetupStatus=1` | service starts, then dies with *"Could not load or verify the current CA certificate … 0x80070002"* |

The sequence that works:

```powershell
# 1. on CA-ISSUING — configure the CA and emit its request (this also creates its key + config)
Install-AdcsCertificationAuthority -CAType StandaloneSubordinateCA -CACommonName 'MIM Issuing CA' `
  -CryptoProviderName 'RSA#Microsoft Software Key Storage Provider' -KeyLength 4096 -HashAlgorithmName SHA256 `
  -OutputCertRequestFile C:\PKI\subca.req -Force

# 2. on CA-ROOT — submit, approve, retrieve (certreq needs explicit creds when driven over WinRM)
certreq -submit -config "CA-ROOT\MIM Root CA" -UserName "CA-ROOT\Administrator" -p 'P@ssw0rd123!' `
  C:\PKI\subca.req C:\PKI\subca.rsp
certutil -config "CA-ROOT\MIM Root CA" -sid 22 -resubmit <id>
certreq -retrieve -f -config "CA-ROOT\MIM Root CA" -UserName "CA-ROOT\Administrator" -p 'P@ssw0rd123!' `
  <id> C:\PKI\subca-issued.cer

# 3. back on CA-ISSUING — import, link the private key, reset the pending state, then install
certutil -addstore -f My C:\PKI\subca-issued.cer
certutil -repairstore My <thumbprint>        # prints 'Key Container = MIM Issuing CA … test passed'
$k = 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration\MIM Issuing CA'
New-ItemProperty -Path $k -Name SetupStatus -Value 13 -PropertyType DWord -Force   # pending again
Remove-ItemProperty -Path $k -Name CACertHash -ErrorAction SilentlyContinue
certutil -installcert -f -silent -config "CA-ISSUING\MIM Issuing CA" C:\PKI\subca-issued.cer
```

`installcert` refuses with `0x8007139f ERROR_INVALID_STATE` if the CA is already marked installed — that
is what the `SetupStatus=13` / `CACertHash` reset is for. On success it writes `SetupStatus=257` and
starts the service by itself; do not hand-craft those registry values instead (see the table).

**2. CRL and AIA must be HTTP, and the registry values must be `REG_MULTI_SZ`.**

The default `file:////CA-ROOT/CertEnroll/…` CDP is unreachable from `CA-ISSUING`: `CA-ROOT` is
workgroup, SMB falls back to Guest, insecure guest auth is refused, and the CA then fails at startup with
*"Could not load or verify the current CA certificate … 0x80070002"* and **denies issuance** with
`CRYPT_E_NO_REVOCATION_CHECK`. Two changes, both required:

```powershell
# on CA-ROOT — MULTI_SZ, not `certutil -setreg` (that writes REG_SZ and the CA then puts NO CDP/AIA
# in certificates at all, which is how an early sub-CA cert came out with neither extension)
$k = 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration\MIM Root CA'
New-ItemProperty -Path $k -Name CRLPublicationURLs -PropertyType MultiString -Force -Value @(
  '65:C:\Windows\system32\CertSrv\CertEnroll\%3%8%9.crl',
  '6:http://CA-ISSUING.mim.com/CertEnroll/%3%8%9.crl')
New-ItemProperty -Path $k -Name CACertPublicationURLs -PropertyType MultiString -Force -Value @(
  '1:C:\Windows\system32\CertSrv\CertEnroll\%1_%3%4.crt',
  '2:http://CA-ISSUING.mim.com/CertEnroll/%1_%3%4.crt')
Restart-Service CertSvc; certutil -CRL
```

`65:` publishes the CRL to the local folder and `6:` embeds a URL CDP **inside** certificates (`1:`/`2:`
do the same for the AIA). The `ldap:///CN=…` entries were dropped — there is no AD PKI container to
publish to. Then re-issue the sub-CA certificate so the new CDP/AIA land inside it, copy the root's
`CertEnroll` output into `CA-ISSUING`'s `CertEnroll` folder, and add a hosts entry so the old `CA-ROOT`
references still resolve:

```powershell
# C:\Windows\System32\drivers\etc\hosts on CA-ISSUING  (CA-ROOT is workgroup: no DNS record exists)
192.168.11.20	CA-ROOT
```

Belt and braces: `CA\CRLFlags = 6` (`CRLF_REVCHECK_IGNORE_OFFLINE | CRLF_REVCHECK_IGNORE_NOREVCHECK`)
lets the CA issue while its own revocation data is unavailable. With the HTTP CDP in place the check
passes on its own, so treat that flag as a diagnostic aid, not the fix.

**3. Everything that talks to a CA over RPC breaks under WinRM (double hop).**

A WinRM session's token cannot be used for the second hop, even to `localhost`:

- `certreq -submit` → hangs with no output; passing `-UserName`/`-p` makes it work.
- `certutil -resubmit` → `RPC_S_SERVER_UNAVAILABLE`; run it as Local System with `-sid 22`, and put
  options **before** the verb: `certutil -config "CA-ROOT\MIM Root CA" -sid 22 -resubmit 7`.
- LDAP while authenticated as the **local** `Administrator` → *"The specified domain either does not exist
  or could not be contacted"*. Read AD as `MIM\Administrator`, and run anything that must **write** to AD
  from a scheduled task with a real logon token
  (`Register-ScheduledTask -User 'MIM\Administrator' -Password … -RunLevel Highest`), not from
  `Invoke-Command`.

### Re-checking it

```powershell
# on CA-ISSUING (192.168.130.21, .\Administrator / P@ssw0rd123!)
certutil -ping
certutil -cainfo
(Invoke-WebRequest 'http://CA-ISSUING.mim.com/CertEnroll/MIM Issuing CA.crl' -UseBasicParsing).StatusCode  # 200
(Invoke-WebRequest 'http://CA-ISSUING.mim.com/certsrv/' -UseBasicParsing).StatusCode                        # 200
certutil -verify C:\PKI\test-issued.cer
```

```powershell
# on HP-1
Get-VM DC1,Router1,CA-ROOT,CA-ISSUING | Select Name,State,AutomaticStartAction
```

### Limits

- Stand-alone CA: no autoenrolment and no AD-published templates — each request is manual.
- The root is "offline" only in the sense that it is a separate stand-alone root VM. It is still running
  and reachable on `Lab0`; shut `CA-ROOT` down between renewal ceremonies if you want a true offline root
  (normal issuance by `CA-ISSUING` does not need it).
- The issuing CA certificate expires **2027-12-06**. Re-issue before then (`certreq -renew`, or repeat the
  sequence above with a fresh request).
- Leftovers from the SMB detour are still in place and no longer needed now that CRL delivery is HTTP:
  `Guest` is enabled on `CA-ROOT` with a `CertEnroll` share, and `AllowInsecureGuestAuth=1` is set on
  `CA-ISSUING`. Both can be reverted.
