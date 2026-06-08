<#
  seed-demo.ps1 - create demo sensor devices for a user and backfill
  historical sensor_data so the ONE_HOUR dashboard charts render immediately.

  Idempotent: devices are matched by (user, name); history for each demo
  device is wiped and regenerated on each run.

  Usage:  pwsh scripts\seed-demo.ps1 -UserName leha -Days 5 -StepMinutes 30
#>
param(
    [string]$UserName    = "leha",
    [int]   $Days        = 5,
    [int]   $StepMinutes = 30
)

$ErrorActionPreference = "Stop"
$repo = Split-Path -Parent $PSScriptRoot

# --- locate bundled mysql client ---
$mysqlExe = Get-ChildItem (Join-Path $repo ".local") -Recurse -Filter mysql.exe -ErrorAction SilentlyContinue |
            Select-Object -First 1 -ExpandProperty FullName
if (-not $mysqlExe) { throw "mysql.exe not found under .local - is MySQL set up?" }

# Pass the password via env so mysql doesn't print the insecure-password warning
# to stderr (which PowerShell 5.1 would treat as a terminating error).
$env:MYSQL_PWD = "root"

function Sql([string]$q) {
    # -N no header, -B batch (tab-separated), single statement per connection
    & $mysqlExe -u root monitoring -N -B -e $q
}

# scalar query that is null-safe (empty result -> "")
function SqlScalar([string]$q) {
    $r = Sql $q
    if ($null -eq $r) { return "" }
    return ([string]$r).Trim()
}

# --- resolve user ---
$userId = SqlScalar "SELECT id FROM users WHERE name='$UserName' LIMIT 1;"
if (-not $userId) { throw "User '$UserName' not found. Register it first (POST /users/register)." }
Write-Host "User '$UserName' -> id=$userId"

# --- demo device definitions: name, type, baseline, amplitude, critical, lower ---
$devices = @(
    @{ name='Temperature Sensor'; desc='Ambient temperature';   type='TEMPERATURE'; base=22; amp=4;  crit=35;  lower=5  },
    @{ name='Humidity Sensor';    desc='Relative humidity';      type='HUMIDITY';    base=45; amp=10; crit=70;  lower=20 },
    @{ name='LPG Sensor';         desc='LPG concentration';      type='LPG';         base=6;  amp=3;  crit=50;  lower=0  },
    @{ name='CH4 Sensor';         desc='Methane concentration';  type='CH4';         base=12; amp=5;  crit=100; lower=0  },
    @{ name='Smoke Sensor';       desc='Smoke level';            type='SMOKE';       base=9;  amp=4;  crit=100; lower=0  }
)

# Use UTC wall-clock: the backend stores measurements in UTC (JDBC serverTimezone=UTC)
# and the frontend queries with Date.toISOString() (UTC), so history must match.
$now    = (Get-Date).ToUniversalTime()
$points = [int](($Days * 24 * 60) / $StepMinutes)
Write-Host "Seeding $($devices.Count) devices x $points points (every $StepMinutes min over $Days days)..."

foreach ($d in $devices) {
    # ensure device exists for this user (match by name through user_devices)
    $devId = SqlScalar @"
SELECT d.id FROM devices d
JOIN user_devices ud ON ud.device_id = d.id
WHERE ud.user_id = $userId AND d.name = '$($d.name)' LIMIT 1;
"@

    if (-not $devId) {
        Sql @"
INSERT INTO devices (name, description, critical_value, lower_value, type, status, last_checked)
VALUES ('$($d.name)', '$($d.desc)', $($d.crit), $($d.lower), '$($d.type)', 'OK', NOW());
"@
        $devId = SqlScalar "SELECT id FROM devices WHERE name='$($d.name)' ORDER BY id DESC LIMIT 1;"
        Sql "INSERT INTO user_devices (user_id, device_id, role) VALUES ($userId, $devId, 'OWNER');"
        Write-Host "  + created '$($d.name)' -> device $devId"
    } else {
        Write-Host "  = device '$($d.name)' already exists -> $devId"
    }

    # wipe old history for a clean, repeatable seed
    Sql "DELETE FROM sensor_data WHERE device_id = $devId;"

    # generate history as multi-row INSERTs (batched)
    $rows = New-Object System.Collections.Generic.List[string]
    for ($k = $points; $k -ge 0; $k--) {
        $ts   = $now.AddMinutes(-1 * $StepMinutes * $k)
        $frac = $ts.Hour + ($ts.Minute / 60.0)
        $val  = $d.base + $d.amp * [math]::Sin(2 * [math]::PI * $frac / 24.0) + (Get-Random -Minimum -100 -Maximum 100) / 100.0
        $val  = [math]::Round($val, 2)
        $tsStr = $ts.ToString("yyyy-MM-dd HH:mm:ss")
        $rows.Add("($devId,'$tsStr',$val)")
    }

    # flush in batches of 500
    for ($i = 0; $i -lt $rows.Count; $i += 500) {
        $chunk = $rows.GetRange($i, [math]::Min(500, $rows.Count - $i)) -join ","
        Sql "INSERT INTO sensor_data (device_id, timestamp, value) VALUES $chunk;"
    }
    Write-Host "    seeded $($rows.Count) points for '$($d.name)'"
}

Write-Host "Done. Devices for '$UserName':"
Sql @"
SELECT d.id, d.name, d.type, COUNT(s.id) AS points
FROM devices d
JOIN user_devices ud ON ud.device_id = d.id AND ud.user_id = $userId
LEFT JOIN sensor_data s ON s.device_id = d.id
GROUP BY d.id, d.name, d.type ORDER BY d.id;
"@
