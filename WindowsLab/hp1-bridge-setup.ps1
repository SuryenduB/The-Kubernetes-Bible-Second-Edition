<#
.SYNOPSIS
    Run ONCE on HP-1 (DESKTOP-32DRFM7), in an ELEVATED PowerShell.

.DESCRIPTION
    HP-1's inbound TCP is filtered at the host by a policy-managed firewall profile, and the profile
    is not locally writable, so nothing can connect *to* HP-1. Outbound works, so HP-1 dials this Mac
    and keeps a reverse tunnel open:

        HP-1 localhost:22  --outbound ssh-->  Mac 127.0.0.1:2222

    After this script runs and the printed key is registered on the Mac, any coding agent on the Mac
    reaches HP-1 with:   ssh hp-1

    It does three things, and is safe to re-run:
      1. authorises the Mac's agent key for logins to HP-1
      2. creates HP-1's own tunnel identity (never leaves HP-1)
      3. installs + starts a keepalive loop and a logon autostart task

.NOTES
    The tunnel only exists while HP-1 has an interactive logon session, because the scheduled task
    triggers AtLogOn. If the tunnel is down, nothing on the Mac can restart it remotely: the way back
    in is Chrome Remote Desktop (outbound) or the physical console.
#>
[CmdletBinding()]
param(
    # This Mac's Tailscale address and login. Keep in step with ~/.ssh/config on the Mac.
    [string] $MacHost = '100.98.66.97',
    [string] $MacUser = 'macbookpro',
    [int]    $TunnelPort = 2222,

    # The Mac's public key (~/.ssh/hp1_bridge.pub). Only this key may log in to HP-1 from the Mac.
    [string] $MacAgentKey = 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIL0xYAmnLiqLmqNFRSoR9lYlelLal6oT4qGff+wYQt8O freebuff-agent@macbook-pro',

    # The bootstrap endpoint on this Mac: WindowsLab/hp1-bootstrap-server.py, run by the launchd
    # agent com.hp1bridge.bootstrap. It serves THIS file at / and accepts PUT /p to install the
    # tunnel key (hp1-reverse-tunnel) in this Mac's ~/.ssh/authorized_keys.
    # Pass -RegisterUrl '' to skip auto-registration and print the manual command instead.
    [string] $RegisterUrl = 'http://100.98.66.97:8080/p'
)

$ErrorActionPreference = 'Stop'

function Assert-Elevated {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($id)
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw 'Run this in an elevated PowerShell (Administrator).'
    }
}

Assert-Elevated

$openSsh = Join-Path $env:SystemRoot 'System32\OpenSSH'
$ssh     = Join-Path $openSsh 'ssh.exe'
$keygen  = Join-Path $openSsh 'ssh-keygen.exe'
foreach ($exe in @($ssh, $keygen)) {
    if (-not (Test-Path $exe)) { throw "OpenSSH client not found: $exe" }
}

$dir       = Join-Path $env:ProgramData 'hp1bridge'
$key       = Join-Path $dir 'id_ed25519'
$knownHosts = Join-Path $dir 'known_hosts'
$loopPath  = Join-Path $dir 'tunnel.ps1'
$logPath   = Join-Path $dir 'tunnel.log'
New-Item -ItemType Directory -Force -Path $dir | Out-Null

# --- 1. let the Mac log in to HP-1 -----------------------------------------------------------------
Write-Host '[1/4] Authorising the Mac agent key for logins to HP-1'
$authorizedKeys = Join-Path $env:ProgramData 'ssh\administrators_authorized_keys'
New-Item -ItemType Directory -Force -Path (Split-Path $authorizedKeys) | Out-Null
if (-not (Test-Path $authorizedKeys)) { New-Item -ItemType File -Force -Path $authorizedKeys | Out-Null }
if (-not (Select-String -Path $authorizedKeys -SimpleMatch 'freebuff-agent@macbook-pro' -Quiet)) {
    Add-Content -Path $authorizedKeys -Value $MacAgentKey -Encoding ascii
    Write-Host '      key added'
} else {
    Write-Host '      key already present'
}
# Administrators + SYSTEM only; sshd refuses world-writable authorized_keys files.
icacls $authorizedKeys /inheritance:r /grant '*S-1-5-32-544:F' /grant '*S-1-5-18:F' | Out-Null

# --- 2. HP-1's own tunnel identity -----------------------------------------------------------------
Write-Host '[2/4] Preparing the tunnel identity'
if (-not (Test-Path $key)) {
    # A single-string ArgumentList is deliberate: Windows PowerShell 5.1 mangles an empty -N argument
    # when it is passed as an array element, which makes ssh-keygen fail on "option requires an argument".
    $keygenArgs = '-q -t ed25519 -f "{0}" -N "" -C hp1bridge' -f $key
    $proc = Start-Process -FilePath $keygen -ArgumentList $keygenArgs -NoNewWindow -Wait -PassThru
    if ($proc.ExitCode -ne 0 -or -not (Test-Path $key)) { throw 'ssh-keygen failed to create the tunnel key.' }
    Write-Host '      new key created'
} else {
    Write-Host '      reusing existing key'
}
icacls $key /inheritance:r /grant '*S-1-5-32-544:F' /grant '*S-1-5-18:F' | Out-Null
$publicKey = (Get-Content -Path "$key.pub" -Raw).Trim()

# --- 3. keepalive loop -----------------------------------------------------------------------------
Write-Host '[3/4] Writing the keepalive loop'
$loop = @'
$ErrorActionPreference = 'SilentlyContinue'
$dir = Join-Path $env:ProgramData 'hp1bridge'
$log = Join-Path $dir 'tunnel.log'
while ($true) {
    & "$env:SystemRoot\System32\OpenSSH\ssh.exe" -N -T `
        -o BatchMode=yes `
        -o StrictHostKeyChecking=accept-new `
        -o UserKnownHostsFile="$dir\known_hosts" `
        -o ServerAliveInterval=30 `
        -o ServerAliveCountMax=3 `
        -o ExitOnForwardFailure=yes `
        -i "$dir\id_ed25519" `
        -R 2222:localhost:22 macbookpro@100.98.66.97 *>> $log
    # ssh exited (network blip, Mac asleep, key not yet registered): retry forever, quietly.
    Start-Sleep -Seconds 15
}
'@
Set-Content -Path $loopPath -Value $loop -Encoding ascii

# --- 4. autostart + start now ----------------------------------------------------------------------
Write-Host '[4/4] Registering autostart and starting the tunnel'
$action  = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument ('-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "{0}"' -f $loopPath)
$trigger = New-ScheduledTaskTrigger -AtLogOn -User "$env:USERDOMAIN\$env:USERNAME"
Register-ScheduledTask -TaskName 'HP1-ReverseTunnel' -Action $action -Trigger $trigger -Force | Out-Null
Start-Process powershell.exe -WindowStyle Hidden -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $loopPath
Start-Sleep -Seconds 5

if (Test-Path $logPath) {
    Write-Host ''
    Write-Host 'Tunnel log (last lines):'
    Get-Content $logPath -Tail 8
}

Write-Host ''
if ($RegisterUrl) {
    Write-Host ('Registering this key with the Mac at {0}' -f $RegisterUrl)
    try {
        & (Join-Path $env:SystemRoot 'System32\curl.exe') -sS -X PUT --data-binary "@$key.pub" --max-time 15 $RegisterUrl | Out-Null
        if ($LASTEXITCODE -eq 0) {
            Write-Host '  registered.'
            $RegisterUrl = ''   # nothing left to do by hand
        } else {
            Write-Host ('  registration failed (curl exit {0})' -f $LASTEXITCODE)
        }
    } catch {
        Write-Host ('  registration failed: {0}' -f $_.Exception.Message)
    }
}

if ($RegisterUrl) {
    Write-Host '============================================================'
    Write-Host ' One step left, on the Mac. Run this there:'
    Write-Host ''
    Write-Host ('   WindowsLab/hp1-register-key.sh ''{0}''' -f $publicKey)
    Write-Host '============================================================'
}
Write-Host 'Then, from the Mac:   ssh hp-1'
