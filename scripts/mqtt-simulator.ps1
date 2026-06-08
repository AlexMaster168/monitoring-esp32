<#
  mqtt-simulator.ps1 - emulate ESP32 sensors by publishing live measurements
  to the local MQTT broker. The backend MQTT consumer is subscribed to
  users/+/devices/+/measurements and stores each value into sensor_data.

  Topic:   users/{userId}/devices/{deviceId}/measurements
  Payload: a plain number (e.g. "23.47")

  Usage:   pwsh scripts\mqtt-simulator.ps1 -UserName leha -IntervalSec 5
  Stop:    Ctrl+C
#>
param(
    [string]$UserName    = "leha",
    [int]   $IntervalSec = 5
)

$ErrorActionPreference = "Stop"
$repo = Split-Path -Parent $PSScriptRoot

# --- locate tools ---
$mysqlExe = Get-ChildItem (Join-Path $repo ".local") -Recurse -Filter mysql.exe -ErrorAction SilentlyContinue |
            Select-Object -First 1 -ExpandProperty FullName
if (-not $mysqlExe) { throw "mysql.exe not found under .local" }

$pubExe = "C:\Program Files\mosquitto\mosquitto_pub.exe"
if (-not (Test-Path $pubExe)) { throw "mosquitto_pub.exe not found at $pubExe" }

$env:MYSQL_PWD = "root"
function Sql([string]$q) { & $mysqlExe -u root monitoring -N -B -e $q }

# --- per-type signal profile: base value + daily amplitude ---
$profiles = @{
    TEMPERATURE = @{ base = 22; amp = 4  }
    HUMIDITY    = @{ base = 45; amp = 10 }
    LPG         = @{ base = 6;  amp = 3  }
    CH4         = @{ base = 12; amp = 5  }
    SMOKE       = @{ base = 9;  amp = 4  }
    DEFAULT     = @{ base = 10; amp = 3  }
}

# --- resolve user + devices ---
$userId = ([string](Sql "SELECT id FROM users WHERE name='$UserName' LIMIT 1;")).Trim()
if (-not $userId) { throw "User '$UserName' not found." }

$rows = Sql @"
SELECT d.id, COALESCE(d.type,'DEFAULT')
FROM devices d JOIN user_devices ud ON ud.device_id = d.id
WHERE ud.user_id = $userId ORDER BY d.id;
"@
if (-not $rows) { throw "No devices for user '$UserName'. Run seed-demo.ps1 first." }

$devices = @()
foreach ($line in $rows) {
    $parts = $line -split "`t"
    $devices += [pscustomobject]@{ Id = $parts[0]; Type = $parts[1] }
}

Write-Host "MQTT simulator: user '$UserName' (id=$userId), $($devices.Count) devices, every ${IntervalSec}s. Ctrl+C to stop."

# --- publish loop ---
while ($true) {
    foreach ($dev in $devices) {
        $p    = $profiles[$dev.Type]; if (-not $p) { $p = $profiles.DEFAULT }
        $now  = Get-Date
        $frac = $now.Hour + ($now.Minute / 60.0)
        $val  = $p.base + $p.amp * [math]::Sin(2 * [math]::PI * $frac / 24.0) + (Get-Random -Minimum -100 -Maximum 100) / 100.0
        $val  = [math]::Round($val, 2)
        # Force '.' decimal separator regardless of system locale (backend does Double.parseDouble)
        $valStr = $val.ToString([System.Globalization.CultureInfo]::InvariantCulture)
        $topic = "users/$userId/devices/$($dev.Id)/measurements"
        & $pubExe -h localhost -p 1883 -t $topic -m $valStr
        Write-Host ("{0:HH:mm:ss}  {1}  = {2}" -f $now, $topic, $valStr)
    }
    Start-Sleep -Seconds $IntervalSec
}
