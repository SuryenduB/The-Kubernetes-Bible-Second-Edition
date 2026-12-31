# Public exposure: dual-path Tailscale Funnel + Cloudflare backup gates

**Status (2026-12-31, updated 19:15): two independent public technologies run
side by side at $0** into the same password-gated auth proxies:

1. **Primary (stable URLs): Tailscale Funnel** (`funnel-ingress.yaml`):
   - `https://abs-gate.tail35421d.ts.net` -> `abs-auth-proxy` (ns `media`)
   - `https://kuma-gate.tail35421d.ts.net` -> `kuma-auth-proxy` (ns `monitoring`)

**Note (2026-12-31, Audiobookshelf v3.0.1):** `abs-auth-proxy` exempts `/audiobookshelf/_next/static/` from `limit_req` (app limit `30r/s`, burst `100`) because v3's Next.js client loads dozens of chunks concurrently and tunnel traffic shares proxy pod IPs — at the old `10r/s` burst `20` setting chunks returned `429`. After editing `.tmpl` run `render-abs-auth-proxy.py` and `kubectl -n media rollout restart deploy/abs-auth-proxy` (`gate-sha256` only tracks Python gate code). This is the v3 static-chunk exemption.

2. **Secondary backup (ephemeral URLs): Cloudflare Quick Tunnels** restored on
   owner request (`quick-tunnel-audiobookshelf.yaml`, `quick-tunnel-kuma.yaml`):
   - `cloudflared-audiobookshelf-quick` -> `abs-auth-proxy.media.svc:80`
   - `cloudflared-kuma-quick` -> `kuma-auth-proxy.monitoring.svc:80`
   - Only 1 replica each (a 2nd replica creates a 2nd random URL). URLs rotate on
     pod restart and can still suffer edge-route rot — acceptable here **only**
     because they are a backup to Funnel, not the sole public path. Use
     `Get-CloudflareTunnelUrls.ps1 -Verify` to find and probe current URLs.
   - Local verification gotchas on this Mac: unset `HTTP_PROXY`/`HTTPS_PROXY`
     (and lowercase variants) before running `-Verify` — otherwise PowerShell
     routes the probe through the local proxy `127.0.0.1:54447` and reports
     false failures. Also, macOS `mDNSResponder` can cache an initial NXDOMAIN
     for the first minute after a brand-new Quick Tunnel is minted while
     `dig` against public DNS already resolves — verify with
     `curl --noproxy '*' --resolve <host>:443:<ip from @1.1.1.1>` or wait ~1 min.

`homepage` is deliberately **not** published to Funnel **or** restored as a
Quick Tunnel (it has no authentication).
Funnel is configured on an **Ingress** because Tailscale operator `v1.94.2` ignores
`tailscale.com/funnel` on Services. Two non-obvious requirements learned on
2026-12-31:

1. **Tailnet ACL `nodeAttrs` must grant `funnel` to `tag:k8s`.** The policy only
   granted `funnel` to `autogroup:member`, which excludes tagged proxy devices, so
   `tailscale funnel status` said `Funnel on` locally while public DNS stayed
   `NXDOMAIN`. Added `{ "target": ["tag:k8s"], "attr": ["funnel"] }` via Tailscale
   API. Also beware testing with `curl` from a tailnet client: MagicDNS resolves
   `*-gate.tail35421d.ts.net` to the proxy's `100.x` tailnet IP, giving a false
   positive. Verify via public DNS A records (`185.40.x.x` Funnel ingress IPs).
2. **Nginx must resolve upstreams per request, with a full FQDN.** Both auth proxy
   manifests use `resolver 10.43.0.10 valid=10s ipv6=off;` + variable `proxy_pass`
   (no static `upstream {}` block) targeting `*.svc.cluster.local` — **not** the
   short `*.svc` name, because nginx's `resolver` ignores `/etc/resolv.conf` search
   domains and `audiobookshelf.media.svc` returned `NXDOMAIN` (post-login 502).
   With FQDN + variable proxy_pass, CoreDNS having 0 endpoints returns a 502
   instead of crashlooping nginx at config load. Edit `.tmpl` (and `.py`) sources
   and re-run `render-*.py` — never hand-edit the generated `.yaml`.

Below is the historical Cloudflare Tunnel record, kept for its failure-mode
analysis and gate design. Quick Tunnels were removed briefly on 2026-12-31
(17:58, `bf578d3`) and restored ~19:10 the same day as a secondary backup path
alongside Funnel (Homepage quick tunnel intentionally left retired).

**Historical status (2026-10-06):** both Quick Tunnels LIVE from `nuc`. The Homepage one has
been continuously healthy; the Audiobookshelf one is **intermittently unreachable
at the edge** (~15 min of 522/523/timeouts, then self-recovers, reproduced before
and after a connector restart) — see
[Known failure mode](#known-failure-mode-silent-edge-route-rot). Quick Tunnels are
not reliable enough to be anyone's daily access path.

| Service | Origin | Gated |
|---|---|---|
| Homepage | `http://homepage.homepage.svc:80` | no — a dashboard holds no library data |
| Audiobookshelf | `http://abs-auth-proxy.media.svc:80` | **yes** — session-cookie gate, see below |
| Uptime Kuma | `http://kuma-auth-proxy.monitoring.svc:80` | **yes** — session-cookie gate (added 2026-10-17), see below |

> **The public hostnames are deliberately not recorded here.** They are
> ephemeral: they change on every connector restart and can rot without warning.
> A hostname pasted into a document is a dead link within hours. Get the live
> pair on demand:
>
> ```bash
> pwsh -File ./WindowsLab/Get-CloudflareTunnelUrls.ps1 -Verify
> ```
>
> `-Verify` probes each URL through the edge and exits non-zero when one is dead,
> because a dead tunnel looks identical to a healthy one in `kubectl` output.

**Daily use goes to the tailnet URL, not these:**
`http://audiobookshelf.tail35421d.ts.net` held a websocket for **275s+** and then
for a second **150s** run end-to-end, against the same pod, with no connector, no
untrusted edge and no rotating hostname. A Cloudflare socket on the same pod held
60s, failed its upgrade, and failed outright (522/523/000) during the same
sessions. The Quick Tunnel is for reaching ABS from a device that cannot run a
VPN — nothing more.

## Files

| File | Purpose |
|---|---|
| `cloudflared.yaml` | Namespace, ServiceAccount, empty Role only (no ConfigMap override) |
| `quick-tunnel-audiobookshelf.yaml` | **Backup public path:** Quick Tunnel Deployment `cloudflared-audiobookshelf-quick` -> `abs-auth-proxy` (ephemeral `*.trycloudflare.com` URL) |
| `quick-tunnel-kuma.yaml` | **Backup public path:** Quick Tunnel Deployment `cloudflared-kuma-quick` -> `kuma-auth-proxy` (ephemeral `*.trycloudflare.com` URL) |
| `funnel-ingress.yaml` | **Live public path:** Tailscale Funnel Ingresses `abs-gate-funnel` (`media`) and `kuma-gate-funnel` (`monitoring`) -> `*-auth-proxy` Services |
| `abs-gate.py` | The gate application source — a stdlib-only login form plus HMAC-signed session cookies |
| `render-abs-auth-proxy.py` | Renders `abs-auth-proxy.yaml` from `abs-gate.py` + `abs-auth-proxy.tmpl`. `--check` fails if the committed manifest is stale (use in CI) |
| `abs-auth-proxy.tmpl` | Manifest skeleton, with a placeholder for the gate source |
| `abs-auth-proxy.yaml` | **Generated** — the applied manifest. Do not hand-edit; edit `abs-gate.py` or the template and re-render |
| `kuma-gate.py` | Kuma gate application source — mirror of `abs-gate.py` (same shared password, different sessionSecret + cookie name) |
| `kuma-auth-proxy.tmpl` | Kuma gate manifest skeleton (nginx upstream resolution, gate code placeholder) |
| `render-kuma-auth-proxy.py` | Renders `kuma-auth-proxy.yaml` from `kuma-gate.py` + `kuma-auth-proxy.tmpl`; `--check` fails if stale |
| `kuma-auth-proxy.yaml` | **Generated** for the monitoring namespace — do not hand-edit; edit `kuma-gate.py` or the template and re-render |
| `permanent-tunnel-homepage.yaml` | Token-based tunnel for a real domain, both origins, 2 replicas — dormant until a token is set, **and unusable until a domain is owned** |

### Changing the gate

```bash
cd kubernetes-manifests/cloudflare
$EDITOR abs-gate.py                       # edit the source
python3 render-abs-auth-proxy.py          # regenerate the manifest
kubectl apply -f abs-auth-proxy.yaml
```

The Uptime-Kuma gate works identically with `kuma-gate.py` +
`render-kuma-auth-proxy.py` + `kuma-auth-proxy.yaml` (applies to the
`monitoring` namespace). Rotate only one gate's password by patching
`monitoring/kuma-gate` or `media/abs-gate` separately - the two
`passwordEntry` values are deliberately equal-but-independent.

The rendered Deployment carries a `kubernetes-specialist/gate-sha256` pod
annotation derived from `abs-gate.py`. This matters because **Kubernetes does not
restart pods when a mounted ConfigMap changes** — without the hash, a gate fix
would apply successfully and then sit inert in the cluster until some unrelated
restart. The hash makes `kubectl apply` roll the pods. `render-abs-auth-proxy.py
--check` exits non-zero when the committed manifest no longer matches its
sources, which is the CI hook.

## Security posture

**Published (browser-facing UIs only):** Homepage, Audiobookshelf, Uptime Kuma
(added 2026-10-17; the Kuma gate shares the audiobookshelf gate password by
design, but has its own sessionSecret and `kuma_gate` cookie - independent
session domain, independently rotatable).

**Never publish here:** `iiq`, `db`, every `postgres`/`redis`/
`mariadb` Service, the K3s API (6443) and Longhorn. Those stay on Tailscale/LAN.
A tunnel origin is public internet — anything with a login screen becomes an
attack surface.

A Quick Tunnel has **no authentication**: whoever has the URL reaches the
service's own login form. Fine for sharing, not for a permanent URL. For that use
the permanent tunnel plus **CF Access** (email OTP or Google) in front.

## How it works

- `--http-host-header <svc>` rewrites the Host header the origin sees, so
  Homepage's `HOMEPAGE_ALLOWED_HOSTS` and Audiobookshelf's virtual-host check
  pass without knowing the random `*.trycloudflare.com` hostname in advance.
- Metrics are enabled on `:2000`; the readiness/liveness probes use cloudflared's
  own `/ready`. That only reflects the **connector's local view** — see the known
  failure mode below for what it cannot see.
- `--url` mode accepts the origin-request knobs that the permanent tunnel sets in
  its ConfigMap: `--proxy-keepalive-timeout` defaults to **1m30s** (same as the
  permanent tunnel's `keepAliveTimeout: 90s`) and `--proxy-keepalive-connections`
  defaults to **100**. So the Quick Tunnel is *not* missing websocket tuning; when
  it drops a socket it is because the edge has lost the route to the connector,
  not because of an idle keepalive.

## Known failure mode: silent edge-route rot

`trycloudflare.com` Quick Tunnels can stop serving traffic while every signal you
would normally check still says healthy. Measured on 2026-10-06:

```
abs  HTTP=200 200 200 000 000 000 000 000   <- Audiobookshelf, dies within ~15s
hp   HTTP=200 200 200 200 200 200 200 200   <- Homepage, same node, same image
```

- The edge answers `522`/`523`, or times out with no response at all, while the
  Homepage connector on the same node (`nuc`), same image, same QUIC transport
  keeps serving — node, cluster, connector image and origin are all healthy.
  It is per-tunnel, not per-node.
- From a second, unrelated network the same URL returned `522` too.
- It is intermittent and **self-recovers**: one burst ran ~15 min, then the URL
  answered `200` for a 140s sampling window with no intervention. A connector
  `rollout restart` also clears it (fresh tunnel, new URL) — and the replacement
  rotted again within ~4 min.
- The connector was `Running 1/1`, `restarts=0`, `creationTimestamp` 10h old and
  metricically clean: `cloudflared_tunnel_request_errors 0`,
  `cloudflared_tunnel_ha_connections 1`, `cloudflared_tunnel_total_requests 85`
  (78x `200`). The failing requests **never reach the connector**, so they cannot
  be counted, logged or probed from inside the pod.
- `cloudflared tunnel --help` shows `--retries` (default 5) retries
  connection/protocol errors only — cloudflared never noticed one, and the pod
  log held a single `Registered tunnel connection` line for its whole 10h life.
  It does not re-register, so **it does not self-heal**.

Symptom for Audiobookshelf users: its web client is
`transports: ["websocket"]` with `upgrade: false` (no polling fallback), so when
this rot hits, the browser shows the *Socket Disconnected* banner and
socket.io reconnects in a loop. Audiobookshelf's own log looks like:

```
[SocketAuthority] Socket Connected to /audiobookshelf/socket.io 8-AW...
[SocketAuthority] Socket 8-AW... disconnected from client "<user>" after 35922ms (Reason: transport close)
```

What it is *not*: an idle-timeout, a keepalive, or an unhealthy connector — see
§How it works for the keepalive defaults that rule that out.

`--region <name>` is **not** a usable workaround: `--region fra` makes cloudflared
fail its own SRV lookup and crash-loop
(`Could not lookup srv records on _fra-v2-origintunneld._tcp.argotunnel.com`).
One clue worth knowing: the healthy Homepage connector registered to edge `fra21`,
while both broken Audiobookshelf connectors registered to `txl01`.

Detect it with the repo's own tooling — it probes each discovered URL through the
edge and exits non-zero when one is dead:

```bash
pwsh -File Get-CloudflareTunnelUrls.ps1 -Verify
pwsh -File Get-CloudflareTunnelUrls.ps1 -Watch -Verify -IntervalSeconds 60
```

Historical repair was restarting that connector (the URL then changed and the old
one stayed dead, which is why Quick Tunnels are not viable for daily use — and why
they were retired). To verify or restart the current Funnel path instead:

```bash
kubectl apply -f cloudflare/funnel-ingress.yaml
kubectl -n tailscale get pods | grep gate-funnel
curl -s -o /dev/null -w '%{http_code}\n' https://abs-gate.tail35421d.ts.net/login
```

The real fix for a stable, monitorable, authenticated public URL is
[Option B](#option-b-permanent-tunnel-needs-token-and-a-domain-you-own): a named tunnel
keeps a fixed hostname, runs 2 replicas and survives this failure mode.

## Pod hardening (kubernetes-specialist review 2026-10-06)

Applied to every connector, against that skill's MUST-DO/MUST-NOT list:

- `image: cloudflare/cloudflared:2025.8.1` — pinned, never `:latest`.
- `securityContext`: `runAsNonRoot` (uid 65532), `seccompProfile: RuntimeDefault`,
  `allowPrivilegeEscalation: false`, `readOnlyRootFilesystem: true`,
  `capabilities: drop ["ALL"]`, `emptyDir` `/tmp` for writes.
- Resource requests **and** limits on every container.
- Readiness + liveness probes on `/ready`.
- `serviceAccountName: cloudflared` with `automountServiceAccountToken: false` and
  an intentionally empty Role — cloudflared only dials outbound to Cloudflare's
  edge and needs no Kubernetes API access.
- Placement: `nodeAffinity` on `node-role.kubernetes.io/control-plane` (not
  `kubernetes.io/hostname`, which the control-plane VMs do not carry), plus
  tolerations for both the legacy `master` and current `control-plane` NoSchedule
  taints. This keeps the tunnel off `kubernetes7` (failing disk).

Permanent tunnel runs 2 replicas: it is the only public entry point, so it must
survive a single node loss.

## Public Audiobookshelf without owning a domain

**Constraint:** no domain is owned, and CF Access is unusable because it keys off
a hostname in a Cloudflare-managed zone. A named tunnel (`Option B`) is therefore
unavailable too, for the same reason — not a pricing issue. Cloudflare's free tier
would cover both; the blocker is the absent domain, not the cost.

**Why there is still a public path at all:** the tailnet URL is the daily path,
but a corporate iPhone cannot install a VPN client, so the tailnet cannot serve it.

**The gate is in git** — `abs-auth-proxy.yaml`: nginx in front of
`audiobookshelf.media.svc` plus an `abs-gate` sidecar that serves a login form
and issues a signed session cookie. Per-IP rate limits (`10r/s` for the app,
`1r/s` for the login form), connection caps, and the websocket headers
Audiobookshelf requires. The Quick Tunnel points at that proxy, not at
Audiobookshelf, so the public URL yields a login page rather than an open one.

```
browser --TLS--> CF edge --http--> nginx (auth_request + limit_req) --> ABS
                              \-> abs-gate (login form, session cookie)
```

nginx's phase ordering is what makes this a real gate rather than a redirect:
`auth_request` runs in the access phase, `proxy_pass` in the content phase, so an
unauthenticated request is answered before a single byte reaches
Audiobookshelf.

**Two logins, two credential sets.** The gate (`absproxy`) is a shared secret
held only by the nginx pods; the Audiobookshelf login (`SuryenduB`) is the app's
own. Neither credential works in the other form. On the tailnet URL there is only
the Audiobookshelf login — no gate.

**The in-cluster hops are plain HTTP.** Reasonable on a flat LAN, and no less
private than the rest of the cluster, but it does mean the session cookie crosses
the pod network in the clear. The compensating controls that actually apply here
are the gate itself, ABS's own auth, and Service-level exposure (below) —
not NetworkPolicy, which this cluster cannot enforce.

**Why a cookie and not HTTP Basic auth.** Basic auth was tried first and Chrome
re-challenged endlessly, including in incognito — the public endpoint is HTTP/2
at the edge and Chrome drops Basic credentials on reused h2 connections. A
cookie means one login per session and no browser-native prompt. The gate is
stateless (HMAC-signed cookie, no session store), so both replicas are
independent and a restart logs nobody out.

**Why not CF Access or a cookie-based IdP (Authelia).** Both key off a hostname
in a domain you control. `trycloudflare.com` is on the Public Suffix List, so a
cookie domain cannot be configured there at all, and the same constraint rules
out Audiobookshelf's native OIDC with Google as the provider. This is why the
gate is self-contained.

**Rotate the proxy password** — regenerate the PBKDF2 entry in the Secret
(`media/abs-gate`):

```bash
# 1. generate a new entry for the chosen password
python3 -c "import hashlib,os;p=b'NEWPASS';s=os.urandom(16);\
  d=hashlib.pbkdf2_hmac('sha256',p,s,200000);\
  print(f'pbkdf2_sha256$200000${s.hex()}${d.hex()}')"
# 2. patch the secret, then restart
kubectl -n media patch secret abs-gate \
  -p '{"stringData":{"passwordEntry":"pbkdf2_sha256$200000$<salt>$<hash>"}}'
kubectl -n media rollout restart deploy/abs-auth-proxy
```

Rotating `sessionSecret` instead logs out every device without changing the
password.

**No third action is required — there is nothing to disable in Audiobookshelf.**
Earlier revisions of this file claimed public registration had to be switched
off in the app. That was wrong: Audiobookshelf has no self-service signup, so
there is no such setting and no registration endpoint to abuse. Verified on the
running instance (2.36.1):

| Check | Result |
|---|---|
| `/register`, `/audiobookshelf/register` | 404 |
| `/api/auth/register`, `/api/register`, `/api/auth/signup` | 401 (ordinary auth guard, not a signup path) |
| `sign up` / `register` / `create account` in the login page HTML | none |
| Accounts in `/config/absdatabase.sqlite` | 1 — `SuryenduB`, type `root`, active |

Per the upstream docs the only account types are Root, Admin, User and Guest,
and "Admins can create new users through the server settings" — so the gate is
the only way in, which is what makes the two-layer design sufficient.

**Replicas and node failure.** `abs-auth-proxy` runs 2 replicas with
`topologySpreadConstraints` on `kubernetes.io/hostname` and
`whenUnsatisfiable: DoNotSchedule`, so the scheduler cannot place both on one
node — without it "replicas: 2" can silently provide no availability at all.
Verified landing on distinct nodes.

The Quick Tunnel is deliberately **1 replica**. A second replica would be a
second *ephemeral hostname*, and only one of them could ever be the URL written
here, so two replicas would guarantee a stale link in this document. Fixing that
properly needs a stable hostname, which means owning a domain (see Option B).

**NetworkPolicy is intentionally absent.** The cluster's CNI is stock Flannel
(`/var/lib/rancher/k3s/agent/etc/cni/net.d/10-flannel.conflist` contains
exactly the `flannel`, `portmap` and `bandwidth` plugins) and has **no
NetworkPolicy enforcement**, so policy objects would be accepted by the API
server and then do nothing. Inert manifests that look like segmentation are worse
than documented absence of it. This also means the `iiqstack` NetworkPolicies may
be equally ineffective and are worth a separate look.

Replacing the CNI (Calico, Cilium) to gain east-west policy is a far larger
change than adding YAML — it can affect pod networking, routing and service
connectivity across every other workload. Treat it as a deliberate future
project, not a prerequisite for this deployment.

**Known limits of this design:** one shared credential is weaker than per-user
identity. The rotating Quick Tunnel hostname limitation was eliminated on
2026-12-31 by switching public exposure to stable Tailscale Funnel hostnames
(`abs-gate` and `kuma-gate`).

### What would actually improve this

Owning a domain — roughly £5/yr — is the only thing that materially changes the
picture. Cloudflare's free tier would then cover a named tunnel (fixed hostname,
no rot, no silent-route failure) plus CF Access email OTP, which replaces the
shared password with per-user identity and named audit logs. That is a domain
purchase, **not** a Cloudflare subscription.

Until then, the honest summary: this is a single shared secret in front of an
application that has no self-service signup, reachable only through a Quick
Tunnel that can drop at any moment. Reasonable for a homelab; it should not be
mistaken for a hardened production endpoint.

**Troubleshooting the gate.** The nginx access log records `up=$upstream_status`,
which distinguishes the gate from Audiobookshelf: `401 up=-` is the gate
rejecting a request (no session cookie) and `401 up=401` is Audiobookshelf
rejecting one (bad ABS password). The gate's own log lines are prefixed
`abs-gate`:

```bash
kubectl -n media logs -l app=abs-auth-proxy -c nginx --tail=50
kubectl -n media logs -l app=abs-auth-proxy -c gate --tail=50
```

Two paths deliberately return 401 to the browser: the gate's own (rendered as
the login form, and it is what you see when you are not logged in) and
Audiobookshelf's (its login form). They are distinguished by which service
produced it, not by the status code.

Two subtleties worth knowing before you touch this config:

- `absolute_redirect off` is required. The connector rewrites `Host` to
  `audiobookshelf.media.svc`, so without it nginx builds absolute redirects to an
  in-cluster address the browser cannot resolve. Relative `/login` also survives
  hostname rotation.
- `error_page 401` must be routed through `$gate_denied`, not a variable that can
  be empty. An empty-valued redirect still fires, which turns an Audiobookshelf
  401 into a loop back to the gate.

**Troubleshooting the gate.** The nginx access log records `up=$upstream_status`,
which distinguishes the gate from Audiobookshelf: `401 up=-` is the gate
rejecting a request (no session cookie) and `401 up=401` is Audiobookshelf
rejecting one (bad ABS password). The gate's own log lines are prefixed
`abs-gate`:

```bash
kubectl -n media logs -l app=abs-auth-proxy -c nginx --tail=50
kubectl -n media logs -l app=abs-auth-proxy -c gate --tail=50
```

Two paths deliberately return 401 to the browser: the gate's own (rendered as
the login form, and it is what you see when you are not logged in) and
Audiobookshelf's (its login form). They are distinguished by which service
produced it, not by the status code.

### An ungated path that existed, and was removed

A live-only Service named `audiobookshelf-nodeport` (NodePort 30652) selected
`app: audiobookshelf` directly, **bypassing this gate entirely**, and answered
`HTTP 200` with no credentials from anywhere on the LAN. It was not in the repo,
which is how it survived a manifest review. It has been deleted.

Recorded here because the same shape recurs: any Service whose `selector`
targets the `audiobookshelf` pod is an alternate entrance that does not pass
through this proxy. Check with:

```bash
kubectl -n media get svc -o json \
  | python3 -c "import json,sys; print([(i['metadata']['name'],i['spec']['type'],i['spec'].get('selector')) for i in json.load(sys.stdin)['items']])"
```

`audiobookshelf` and `abs-auth-proxy` are the only two Services that should
select anything ABS-related, and both are ClusterIP.

## Option B: Permanent Tunnel (needs token AND a domain you own)

Blocked today only by the missing domain — the token is a few clicks away. Cloudflare's
free tier covers a named tunnel plus Access for 50 users, so this is a domain
purchase, not a subscription.

1. Dashboard: Networking -> Tunnels -> Create Tunnel, copy the token from
   `cloudflared tunnel run --token eyJhIjoi....`
2. `kubectl -n cloudflare create secret generic cloudflared-token \
      --from-literal=token='<PASTE>' --dry-run=client -o yaml | kubectl apply -f -`
   (homelab convention allows a plaintext secret; the Secret block in the manifest
   is only a fallback)
3. Add the domain to the Cloudflare account, then set both hostnames in the
   ConfigMap ingress of `permanent-tunnel-homepage.yaml` to match, and apply it.
4. Put CF Access in front of both hostnames.
5. Optionally drop the ABS Quick Tunnel and point the permanent tunnel at
   `audiobookshelf.media.svc` directly — with Access gating the hostname, the
   nginx gate becomes redundant and one password is removed.

That removes every limit listed above except the shared password, which Access
replaces with per-user identity.

None of the `cloudflare/` manifests are wired into the top-level
`kustomization.yaml`; the permanent named-tunnel manifest sleeps until a real
token is set. Public exposure is live via `funnel-ingress.yaml` (Tailscale Funnel).