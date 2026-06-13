<#
  Stops processes that listen on local development ports used by this project.

  Usage:
    powershell -ExecutionPolicy Bypass -File scripts\kill-local-ports.ps1
    powershell -ExecutionPolicy Bypass -File scripts\kill-local-ports.ps1 -Ports 3000,8080
#>
param(
    [int[]]$Ports = @(3000, 8080, 3306, 1883, 9001, 8081)
)

$ErrorActionPreference = "Continue"

Write-Host "[clean:ports] Checking ports: $($Ports -join ', ')"

$connections = Get-NetTCPConnection -LocalPort $Ports -State Listen -ErrorAction SilentlyContinue
if (-not $connections) {
    Write-Host "[clean:ports] No matching listeners found."
    exit 0
}

$owners = $connections |
    Select-Object LocalAddress, LocalPort, OwningProcess -Unique |
    Sort-Object LocalPort

foreach ($owner in $owners) {
    $processId = [int]$owner.OwningProcess
    if ($processId -eq $PID) {
        continue
    }

    $process = Get-Process -Id $processId -ErrorAction SilentlyContinue
    $name = if ($process) { $process.ProcessName } else { "pid-$processId" }

    Write-Host "[clean:ports] Stopping $name ($processId) on port $($owner.LocalPort)..."
    try {
        Stop-Process -Id $processId -Force -ErrorAction Stop
    } catch {
        $service = Get-CimInstance Win32_Service -ErrorAction SilentlyContinue |
            Where-Object { $_.ProcessId -eq $processId } |
            Select-Object -First 1

        if ($service) {
            Write-Host "[clean:ports] Could not stop service '$($service.Name)' without admin rights."
            Write-Host "[clean:ports] Admin command: sc.exe stop $($service.Name)"
        } else {
            Write-Host "[clean:ports] Could not stop PID ${processId}: $($_.Exception.Message)"
        }
    }
}

Start-Sleep -Seconds 1
$remaining = Get-NetTCPConnection -LocalPort $Ports -State Listen -ErrorAction SilentlyContinue |
    Select-Object LocalAddress, LocalPort, State, OwningProcess

if ($remaining) {
    Write-Host "[clean:ports] Remaining listeners:"
    $remaining | Format-Table -AutoSize
    exit 1
}

Write-Host "[clean:ports] All project localhost ports are free."
