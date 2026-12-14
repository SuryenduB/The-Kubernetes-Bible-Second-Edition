# Upgrade-K3sCluster.ps1 - Orchestrator for K3s Version Upgrade
# Legacy convenience runner. Authoritative inventory: WindowsLab/homelab-nodes.json.
# For the checked procedure (snapshot, checksum, binary backup, restart, verify), see
# k3s-homelab-optimisation/docs/upgrade-runbook.md.
$TargetVersion = "v1.37.3+k3s1"

# Workers first, then servers. kubernetes7 was decommissioned 2026-10-17 and is not included.
$WorkerNodes = @(
    @{ Name = "kubernetes1";  IP = "192.168.0.19"; User = "suryendub"; Role = "worker" },
    @{ Name = "kubernetes2";  IP = "192.168.0.20"; User = "suryendub"; Role = "worker" },
    @{ Name = "kubernetes3";  IP = "192.168.0.22"; User = "suryendub"; Role = "worker" },
    @{ Name = "kubernetes4";  IP = "192.168.0.23"; User = "suryendub"; Role = "worker" },
    @{ Name = "kubernetes5";  IP = "192.168.0.24"; User = "suryendub"; Role = "worker" },
    @{ Name = "kubernetes6";  IP = "192.168.0.25"; User = "suryendub"; Role = "worker" },
    @{ Name = "kubernetes8-debian"; IP = "192.168.0.27"; User = "suryendub"; Role = "worker" }
)

$ServerNodes = @(
    @{ Name = "nuc";         IP = "192.168.0.21";  User = "suryendub";  Role = "server" },
    @{ Name = "server-236";  IP = "192.168.0.236"; User = "SuryenduB"; Role = "server" },
    @{ Name = "server-252";  IP = "192.168.0.252"; User = "suryendub"; Role = "server" }
)

$AllNodes = $WorkerNodes + $ServerNodes

Write-Host "--- K3s Cluster Rolling Upgrade to $TargetVersion ---" -ForegroundColor Cyan
Write-Host "Will upgrade $($WorkerNodes.Count) workers and $($ServerNodes.Count) servers." -ForegroundColor Gray

foreach ($Node in $AllNodes) {
    $n = $Node.Name
    $i = $Node.IP
    $u = $Node.User
    $role = $Node.Role

    # 1. Check current version
    $currentVerRaw = kubectl get node $n -o jsonpath="{.status.nodeInfo.kubeletVersion}" 2>$null
    if ($currentVerRaw -eq $TargetVersion) {
        Write-Host "`n>>> [SKIPPING] Node ${n} is already at ${TargetVersion}." -ForegroundColor Green
        continue
    }

    Write-Host "`n>>> Upgrading Node ${n} (${i}, ${role})..." -ForegroundColor Yellow

    # 2. Execute K3s binary replacement via SSH
    Write-Host "  - Initiating K3s binary upgrade via SSH..." -ForegroundColor Gray

    $serviceName = if ($role -eq "server") { "k3s" } else { "k3s-agent" }

    # Using a bash script string executed over SSH. The manual procedure verifies
    # the release sha256 and backs up the old binary; this runner is a convenience.
    $sshCmd = "echo 558068 | sudo -S -p '' bash -c 'wget -qO /usr/local/bin/k3s https://github.com/k3s-io/k3s/releases/download/$([uri]::EscapeDataString($TargetVersion))/k3s && chmod +x /usr/local/bin/k3s && systemctl restart $serviceName'"

    $sshRes = ssh -o ConnectTimeout=15 -o StrictHostKeyChecking=no "$u@$i" $sshCmd 2>&1

    if ($LASTEXITCODE -ne 0) {
        Write-Host "  [!] Upgrade command failed on ${n}: $sshRes" -ForegroundColor Red
        continue
    }

    Write-Host "  [+] Upgrade command executed successfully. Waiting for node to become Ready..." -ForegroundColor Green

    # 3. Wait for node to be ready and version updated
    $maxRetries = 15
    $retryDelay = 5
    $success = $false

    for ($attempt = 1; $attempt -le $maxRetries; $attempt++) {
        Start-Sleep -Seconds $retryDelay
        $statusRaw = kubectl get node $n -o json 2>$null

        if ($statusRaw) {
            $nodeObj = $statusRaw | ConvertFrom-Json
            $readyCondition = $nodeObj.status.conditions | Where-Object type -eq 'Ready'
            $kubeletVer = $nodeObj.status.nodeInfo.kubeletVersion

            if ($readyCondition.status -eq 'True' -and $kubeletVer -eq $TargetVersion) {
                Write-Host "  [+] Node ${n} is Ready and running ${TargetVersion}!" -ForegroundColor Cyan
                $success = $true
                break
            } else {
                Write-Host "  - Waiting... (Status: $($readyCondition.status), Version: $kubeletVer)" -ForegroundColor DarkGray
            }
        } else {
            Write-Host "  - Waiting for API to see node $n..." -ForegroundColor DarkGray
        }
    }

    if (-not $success) {
        Write-Host "  [!] Node ${n} did not return to Ready state with new version within timeout." -ForegroundColor Red
    }
}

Write-Host "`n--- Cluster Upgrade Routine Complete ---" -ForegroundColor Cyan