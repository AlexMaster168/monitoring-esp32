<#
  run-local.ps1 - start the whole monitoring stack locally WITHOUT Docker.

  Brings up (each in its own window): MySQL, mosquitto (MQTT), Spring Boot
  backend (profile=local), React frontend, and an ESP32 MQTT simulator.
  On first run it initializes the MySQL data dir, creates the DB + session
  tables, registers a demo user and seeds demo devices + history.

  Prereq (one-time setup, already done on this machine):
    - JDK 17 under "C:\Program Files\Microsoft\jdk-17*"
    - MySQL 8 zip extracted under ".local\mysql-8.0.*-winx64"
    - mosquitto installed under "C:\Program Files\mosquitto"

  Usage:
    powershell -ExecutionPolicy Bypass -File run-local.ps1
    powershell -ExecutionPolicy Bypass -File run-local.ps1 -SkipSimulator
    powershell -ExecutionPolicy Bypass -File run-local.ps1 -UserName bob -Password secret123
#>
param(
    [string]$UserName      = "leha",
    [string]$Password      = "leha12345",
    [switch]$SkipSeed,
    [switch]$SkipSimulator,
    [switch]$NoBrowser
)

$ErrorActionPreference = "Stop"
$repo = $PSScriptRoot

function Info($m)  { Write-Host "[run-local] $m" -ForegroundColor Cyan }
function Warn($m)  { Write-Host "[run-local] $m" -ForegroundColor Yellow }
function Die($m)   { Write-Host "[run-local] $m" -ForegroundColor Red; exit 1 }

function Test-Port([int]$port) {
    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $async = $client.BeginConnect("127.0.0.1", $port, $null, $null)
        if (-not $async.AsyncWaitHandle.WaitOne(500, $false)) { return $false }
        $client.EndConnect($async)
        return $true
    } catch {
        return $false
    } finally {
        $client.Close()
    }
}
function Wait-Port([int]$port, [int]$timeoutSec, [string]$name) {
    for ($i = 0; $i -lt $timeoutSec; $i++) {
        if (Test-Port $port) { Info "$name is up on :$port"; return $true }
        Start-Sleep -Seconds 1
    }
    return $false
}

# ------------------------------------------------------------------
# Resolve tools
# ------------------------------------------------------------------
$jdk = Get-ChildItem "C:\Program Files\Microsoft" -Directory -Filter "jdk-17*" -ErrorAction SilentlyContinue |
       Sort-Object Name -Descending | Select-Object -First 1 -ExpandProperty FullName
if (-not $jdk) { Die "JDK 17 not found under 'C:\Program Files\Microsoft\jdk-17*'. Install: winget install Microsoft.OpenJDK.17" }

$mysqlDir = Get-ChildItem (Join-Path $repo ".local") -Directory -Filter "mysql-8.0.*-winx64" -ErrorAction SilentlyContinue |
            Select-Object -First 1 -ExpandProperty FullName
if (-not $mysqlDir) { Die "MySQL not found under '.local\mysql-8.0.*-winx64'. Extract the MySQL 8 zip there." }
$mysqld = Join-Path $mysqlDir "bin\mysqld.exe"
$mysql  = Join-Path $mysqlDir "bin\mysql.exe"
$dataDir = Join-Path $repo ".local\mysql-data"

$mosq = "C:\Program Files\mosquitto\mosquitto.exe"
if (-not (Test-Path $mosq)) { Die "mosquitto not found. Install: winget install EclipseFoundation.Mosquitto" }
$mosqConf = Join-Path $repo ".local\mosquitto-local.conf"
if (-not (Test-Path $mosqConf)) {
    "listener 1883 0.0.0.0`r`nallow_anonymous true`r`npersistence false" | Set-Content -Encoding ASCII $mosqConf
}

Info "JDK:       $jdk"
Info "MySQL:     $mysqlDir"
Info "mosquitto: $mosq"

$env:MYSQL_PWD = "root"
function Sql([string]$q) { & $mysql -u root monitoring -N -B -e $q }
function SqlRoot([string]$q) { & $mysql -u root -N -B -e $q }
function SqlScalar([string]$q) {
    $r = Sql $q
    if ($null -eq $r) { return "" }
    return ([string]$r).Trim()
}

# ------------------------------------------------------------------
# 1) MySQL
# ------------------------------------------------------------------
if (Test-Port 3306) {
    Info "MySQL already running on :3306"
} else {
    if (-not (Test-Path (Join-Path $dataDir "mysql"))) {
        Info "Initializing MySQL data dir (first run)..."
        & $mysqld --initialize-insecure --datadir=$dataDir --console
        Start-Process $mysqld -ArgumentList "--datadir=$dataDir","--port=3306","--console" -WindowStyle Minimized
        if (-not (Wait-Port 3306 40 "MySQL")) { Die "MySQL failed to start" }
        Info "Setting root password and creating database..."
        & $mysql -u root --skip-password -e "ALTER USER 'root'@'localhost' IDENTIFIED BY 'root'; CREATE DATABASE IF NOT EXISTS monitoring CHARACTER SET utf8mb4; FLUSH PRIVILEGES;"
    } else {
        Info "Starting MySQL..."
        Start-Process $mysqld -ArgumentList "--datadir=$dataDir","--port=3306","--console" -WindowStyle Minimized
        if (-not (Wait-Port 3306 40 "MySQL")) { Die "MySQL failed to start" }
    }
}

# Ensure DB + Spring Session tables (Hibernate does NOT create the session tables)
SqlRoot "CREATE DATABASE IF NOT EXISTS monitoring CHARACTER SET utf8mb4;" | Out-Null
Sql @"
CREATE TABLE IF NOT EXISTS SESSION (
  PRIMARY_ID CHAR(36) NOT NULL, SESSION_ID CHAR(36) NOT NULL,
  CREATION_TIME BIGINT NOT NULL, LAST_ACCESS_TIME BIGINT NOT NULL,
  MAX_INACTIVE_INTERVAL INT NOT NULL, EXPIRY_TIME BIGINT NOT NULL,
  PRINCIPAL_NAME VARCHAR(100), CONSTRAINT SESSION_PK PRIMARY KEY (PRIMARY_ID)
) ENGINE=InnoDB ROW_FORMAT=DYNAMIC;
"@ | Out-Null
if ((SqlScalar "SELECT COUNT(*) FROM information_schema.statistics WHERE table_schema = DATABASE() AND table_name = 'SESSION' AND index_name = 'SESSION_IX1';") -eq "0") {
    Sql "CREATE UNIQUE INDEX SESSION_IX1 ON SESSION (SESSION_ID);" | Out-Null
}
Sql @"
CREATE TABLE IF NOT EXISTS SESSION_ATTRIBUTES (
  SESSION_PRIMARY_ID CHAR(36) NOT NULL, ATTRIBUTE_NAME VARCHAR(200) NOT NULL,
  ATTRIBUTE_BYTES BLOB NOT NULL,
  CONSTRAINT SESSION_ATTRIBUTES_PK PRIMARY KEY (SESSION_PRIMARY_ID, ATTRIBUTE_NAME),
  CONSTRAINT SESSION_ATTRIBUTES_FK FOREIGN KEY (SESSION_PRIMARY_ID) REFERENCES SESSION(PRIMARY_ID) ON DELETE CASCADE
) ENGINE=InnoDB ROW_FORMAT=DYNAMIC;
"@ | Out-Null

# ------------------------------------------------------------------
# 2) mosquitto
# ------------------------------------------------------------------
if (Test-Port 1883) {
    Info "mosquitto already running on :1883"
} else {
    Info "Starting mosquitto..."
    Start-Process $mosq -ArgumentList "-c","$mosqConf" -WindowStyle Minimized
    Wait-Port 1883 15 "mosquitto" | Out-Null
}

# ------------------------------------------------------------------
# 3) Backend (Spring Boot, profile=local)
# ------------------------------------------------------------------
if (Test-Port 8080) {
    Info "Backend already running on :8080"
} else {
    Info "Starting backend (gradle bootRun, profile=local) in a new window..."
    $beCmd = "set `"JAVA_HOME=$jdk`" && set `"PATH=$jdk\bin;%PATH%`" && cd /d `"$repo`" && gradlew.bat bootRun --args=--spring.profiles.active=local"
    Start-Process cmd.exe -ArgumentList "/k",$beCmd
    Info "Waiting for backend on :8080 (compiling, ~30-60s)..."
    if (-not (Wait-Port 8080 180 "Backend")) { Die "Backend did not come up on :8080 - check its window" }
}

# Wait for actuator health = UP
for ($i = 0; $i -lt 30; $i++) {
    try { $h = Invoke-RestMethod "http://localhost:8080/actuator/health" -TimeoutSec 3; if ($h.status -eq "UP") { break } } catch {}
    Start-Sleep -Seconds 2
}

# ------------------------------------------------------------------
# 4) Demo user + seed
# ------------------------------------------------------------------
Info "Ensuring demo user '$UserName'..."
try {
    Invoke-RestMethod -Method Post "http://localhost:8080/users/register" `
        -ContentType "application/json" `
        -Body (@{ username = $UserName; password = $Password } | ConvertTo-Json) -TimeoutSec 5 | Out-Null
    Info "Registered user '$UserName'."
} catch {
    Info "User '$UserName' already exists (ok)."
}

if (-not $SkipSeed) {
    $uid = ([string](Sql "SELECT id FROM users WHERE name='$UserName' LIMIT 1;")).Trim()
    $devCount = ([string](Sql "SELECT COUNT(*) FROM user_devices WHERE user_id=$uid;")).Trim()
    if ($devCount -eq "0") {
        Info "Seeding demo devices + history..."
        & powershell.exe -ExecutionPolicy Bypass -File (Join-Path $repo "scripts\seed-demo.ps1") -UserName $UserName
    } else {
        Info "User '$UserName' already has $devCount devices - skipping seed."
    }
}

# ------------------------------------------------------------------
# 5) Frontend
# ------------------------------------------------------------------
if (Test-Port 3000) {
    Info "Frontend already running on :3000"
} else {
    Info "Starting frontend (npm run dev:local) in a new window..."
    $feCmd = "cd /d `"$repo\src\frontend`" && npm.cmd run dev:local"
    Start-Process cmd.exe -ArgumentList "/k",$feCmd
    Wait-Port 3000 90 "Frontend" | Out-Null
}

# ------------------------------------------------------------------
# 6) MQTT simulator
# ------------------------------------------------------------------
if (-not $SkipSimulator) {
    Info "Starting MQTT esp32 simulator in a new window..."
    Start-Process powershell.exe -ArgumentList "-NoExit","-ExecutionPolicy","Bypass","-File","$repo\scripts\mqtt-simulator.ps1","-UserName",$UserName
}

# ------------------------------------------------------------------
# Done
# ------------------------------------------------------------------
Write-Host ""
Write-Host "==================================================" -ForegroundColor Green
Write-Host " monitoring is UP (no Docker)" -ForegroundColor Green
Write-Host "  Frontend : http://localhost:3000" -ForegroundColor Green
Write-Host "  Backend  : http://localhost:8080  (Swagger: /swagger-ui.html)" -ForegroundColor Green
Write-Host "  Login    : $UserName / $Password" -ForegroundColor Green
Write-Host "  MySQL :3306   MQTT :1883" -ForegroundColor Green
Write-Host "==================================================" -ForegroundColor Green

if (-not $NoBrowser) { Start-Process "http://localhost:3000" }
