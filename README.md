# Monitoring System

A comprehensive sensor monitoring platform with real-time data ingestion via MQTT, advanced ML-based anomaly detection, and predictive analytics. Built with Spring Boot 3.2, React 19, MySQL, and XGBoost.

## 🚀 Quick Start

### Local Development (Windows, No Docker)

**Full project startup (recommended):**

```powershell
powershell -ExecutionPolicy Bypass -File run-local.ps1
```

This is the full local stack command. It brings up the entire stack in separate windows:

- MySQL 8 on `:3306` (credentials: `root/root`)
- MQTT Broker (Mosquitto) on `:1883`
- Spring Boot Backend on `:8080`
- React Frontend on `:3000`
- MQTT Simulator (emulates ESP32 sensors)

Equivalent npm wrapper from the repository root:

```powershell
npm.cmd install
npm.cmd run dev
```

For a real Proteus MQTT device broker, set MQTT variables first:

```powershell
$env:MQTT_BROKER_URL="tcp://139.59.148.159:1883"
$env:MQTT_USER="proteus1121"
$env:MQTT_PASS="SecureMonitoringProteus1121"
npm.cmd run dev
```

**Default credentials:** `leha / leha12345`

**Features:**

- Idempotent: safely re-run the script
- Auto-initializes MySQL on first run
- Seeds demo devices with historical data (5 days of synthetic measurements)
- Opens browser to `http://localhost:3000`

**Flags:**

```powershell
powershell -ExecutionPolicy Bypass -File run-local.ps1 -SkipSimulator      # Skip MQTT simulator
powershell -ExecutionPolicy Bypass -File run-local.ps1 -SkipSeed           # Skip device seeding
powershell -ExecutionPolicy Bypass -File run-local.ps1 -NoBrowser          # Don’t open browser
powershell -ExecutionPolicy Bypass -File run-local.ps1 -UserName bob -Password secret123
```

### Prerequisites (One-Time Setup)

1. **JDK 17**

   ```powershell
   winget install Microsoft.OpenJDK.17
   ```

2. **MySQL 8**
   - Download: https://dev.mysql.com/downloads/mysql/
   - Extract to: `.local\mysql-8.0.40-winx64\`
   - Data directory will be auto-created at: `.local\mysql-data\`

3. **Mosquitto (MQTT Broker)**

   ```powershell
   winget install EclipseFoundation.Mosquitto
   ```

4. **Node.js v24 + npm**
   - Download: https://nodejs.org/

### Environment Details

- **Backend Profile:** `local` (Spring profile)
  - Database: `localhost:3306/monitoring`
  - Datasource: `root/root`
  - Cookies: `secure=false`, `SameSite=Lax` (HTTP-friendly)
  - ML: `ml.enabled=false` (no XGBoost native dependency)
  - LLM: `llm.enabled=true` (lightweight rule-based)

- **MQTT Topics:**
  - Sensor data: `users/{userId}/devices/{deviceId}/measurements`
  - Payload: plain number (e.g., `"23.47"`)

### Manual Commands

Full local stack via npm:

```powershell
npm.cmd install
npm.cmd run dev
```

If a failed run leaves stale local processes behind, clean the project ports and start again:

```powershell
npm.cmd run clean:ports
npm.cmd run dev
```

If infra is already running and you only need backend + frontend, use:

```powershell
npm.cmd run dev:app
```

`dev:app` uses `concurrently` and starts Spring Boot on `:8080` plus React on `:3000`.

If you prefer to start services individually:

```powershell
# Start MySQL
.\scripts\start-mysql.ps1

# Start Mosquitto
mosquitto -c .local\mosquitto-local.conf

# Start Backend
$env:JAVA_HOME=’C:\Program Files\Microsoft\jdk-17.*’; gradle bootRun --args=’--spring.profiles.active=local’

# Start Frontend
cd src\frontend; npm run dev:local

# Run MQTT Simulator
pwsh scripts\mqtt-simulator.ps1 -UserName leha -IntervalSec 5
```

### Real MQTT Device

The backend subscribes to:

```text
users/{userId}/devices/{deviceId}/measurements
```

Payload must be a plain number, for example `23.47`.

To point the backend at the Proteus device broker instead of local Mosquitto, set environment variables before `npm run dev`:

```powershell
$env:MQTT_BROKER_URL="tcp://139.59.148.159:1883"
$env:MQTT_USER="proteus1121"
$env:MQTT_PASS="SecureMonitoringProteus1121"
npm.cmd run dev
```

In MQTT Explorer use the same host, port, username and password. In the ESP setup page, set `User ID` to the numeric database user id, not the login name.

---

## 🐳 Docker Deployment (Production)

### Build & Run with Docker Compose

```bash
docker-compose -f docker-compose.prod.yml up -d
```

Stack includes:

- MySQL 8 Container
- Mosquitto MQTT Broker
- Spring Boot Backend
- React Frontend (Nginx)
- Custom Network Bridge

**Access:**

- Frontend: `http://localhost:80`
- Backend Swagger: `http://localhost:8080/swagger-ui.html`
- MySQL: `localhost:3306`

### Environment Variables

Create `.env`:

```
MYSQL_USER=monitoring_user
MYSQL_PASSWORD=secure_password
SPRING_JPA_HIBERNATE_DDL_AUTO=validate
ML_ENABLED=true
LLM_ENABLED=true
```

---

## 📊 Features

### Real-Time Monitoring

- MQTT-based sensor data ingestion
- Live dashboard with multi-sensor visualization
- Device status tracking (OK, WARNING, CRITICAL, OFFLINE)
- Device sharing with role-based access (OWNER/EDITOR/VIEWER)

### ML & Anomaly Detection

#### 1. **XGBoost Anomaly Detection**

- Detects unexpected sensor behavior patterns
- 12-feature input: 9 sensor readings + 3 temporal features
- Returns anomaly probability [0.0, 1.0]

#### 2. **Neural Network Ensemble Forecasting**

- Time-series prediction with uncertainty bounds
- Confidence intervals and risk levels
- Feature importance explanations (SHAP-like)
- Calibrated predictions for production use

#### 3. **Lightweight Rule-Based LLM**

- Generates natural language incident descriptions
- Zero network calls (fully offline)
- Processes time-series deltas and thresholds

### Device Management

- Create/update/delete sensors
- Share devices with other users (role-based)
- Device-type configuration (TEMPERATURE, HUMIDITY, LPG, CH4, SMOKE, etc.)
- Critical & lower value thresholds per device

### Alerts & Notifications

- Telegram integration (chat ID + bot token)
- Email configuration (placeholder)
- SMS alerts (placeholder)
- Alert templates with severity levels (INFO, WARNING, CRITICAL)
- Incident logging with resolution tracking

### Dashboard

- Real-time metric visualization (Chart.js)
- Historical data charts with date range filtering
- Predicted sensor trends (24-hour forecast)
- Recent incidents card with severity indicators

---

## 🏗️ Architecture

### Backend (Spring Boot 3.2)

```
src/main/java/org/proteus1121/
├── controller/           # REST endpoints
├── service/
│   ├── DeviceService     # Device CRUD
│   ├── MetricService     # ML pipeline orchestration
│   ├── ml/               # Anomaly detection & forecasting
│   ├── mqtt/             # MQTT consumer
│   └── network/          # Neural network models
├── model/                # JPA entities & DTOs
├── exception/            # Global exception handling
└── config/               # Spring configuration & properties
```

### Frontend (React 19)

```
src/frontend/src/
├── pages/
│   ├── DashboardPage     # Real-time metrics & predictions
│   ├── DevicesPage       # Device management
│   ├── AlertsPage        # Notification templates
│   ├── MapPage           # Device status grid
│   └── ConfigurationsPage # System settings
├── lib/api/              # Axios-based API client with error handling
├── redux/                # RTK + RTK Query state management
├── components/           # Reusable UI (Ant Design + Tailwind)
└── layouts/              # MainLayout, AuthLayout, guards
```

### Database (MySQL)

```sql
users                    # User accounts
devices                  # Sensor definitions
user_devices            # Device sharing (OWNER/EDITOR/VIEWER roles)
sensor_data             # Time-series measurements
incidents               # Detected anomalies
telegram_notifications  # Alert templates
predicted_sensor_data   # ML forecast results
```

---

## 🔧 Configuration

### Spring Properties

**application.properties** (default):

```properties
spring.datasource.url=jdbc:mysql://localhost:3306/monitoring
spring.datasource.username=${DB_USER:root}
spring.datasource.password=${DB_PASSWORD:root}
spring.jpa.hibernate.ddl-auto=update
ml.enabled=true
ml.provider=xgboost4j
ml.model-path=file:./models/environmental_xgb.json
llm.enabled=true
server.servlet.session.cookie.secure=false
server.servlet.session.cookie.same-site=lax
```

**application-local.properties** (development):

```properties
spring.datasource.url=jdbc:mysql://localhost:3306/monitoring?serverTimezone=UTC&createDatabaseIfNotExist=true
ml.enabled=false
llm.enabled=true
logging.level.org.springframework.integration=WARN
logging.level.org.mosquitto=WARN
```

### ML Model

XGBoost model path: `./models/environmental_xgb.json`

- Pre-trained on sensor anomaly patterns
- Input: 12 features (sensor values + time deltas)
- Output: anomaly probability [0.0, 1.0]
- Ensemble size: 3 models for uncertainty estimation

---

## 🚨 API Endpoints

### Authentication

- `POST /users/register` - Register new user
- `POST /users/login` - Login (session-based cookies)
- `POST /users/logout` - Logout

### Devices

- `GET /devices` - List user’s devices (owned + shared)
- `GET /devices/{id}` - Get device details
- `POST /devices` - Create device (requires user auth)
- `PUT /devices/{id}` - Update device (requires EDITOR role)
- `DELETE /devices/{id}` - Delete device (requires OWNER role)
- `POST /devices/{id}/share` - Share with another user
- `DELETE /devices/{id}/share/{userId}` - Revoke access

### Metrics & Predictions

- `GET /metrics?deviceId=X&start=...&end=...&period=ONE_HOUR` - Historical measurements
- `GET /predictions?deviceId=X&horizonHours=24` - Next 24 hours forecast with confidence intervals
- `GET /incidents` - List detected anomalies (with details & resolution)

### Alerts & Notifications

- `GET /notifications` - List alert templates
- `POST /notifications` - Create alert template (Telegram)
- `PUT /notifications/{id}` - Update template
- `DELETE /notifications/{id}` - Delete template
- `POST /notifications/{id}/test` - Send test notification

### Health

- `GET /actuator/health` - Service health status
- `GET /actuator/metrics` - Prometheus metrics

---

## 📈 Monitoring & Observability

### Health Check

```bash
curl http://localhost:8080/actuator/health
```

Response:

```json
{
  "status": "UP",
  "components": {
    "db": { "status": "UP" },
    "mqtt": { "status": "UP" },
    "xgboost": { "status": "UP" }
  }
}
```

### Logs

Backend:

```bash
# Watch Spring Boot logs
tail -f logs/spring-boot.log

# View only ERROR level
grep ERROR logs/spring-boot.log

# Check MQTT integration
grep -i mqtt logs/spring-boot.log
```

Frontend (dev):

```bash
# Console output in webpack dev server window
# Check browser console (F12 → Console tab)
# Redux DevTools extension: https://github.com/reduxjs/redux-devtools
```

---

## 🐛 Troubleshooting

### MySQL Won’t Start

```powershell
# Kill existing MySQL process
Get-Process mysqld | Stop-Process -Force

# Reinitialize data directory
Remove-Item -Recurse .local\mysql-data\*
pwsh run-local.ps1
```

### MQTT Simulator Not Sending Data

```powershell
# Check MQTT connectivity
.\scripts\mqtt-simulator.ps1 -UserName leha

# Verify broker is running
Get-Process mosquitto

# Check MQTT logs
mosquitto -v -c .local\mosquitto-local.conf
```

### Frontend Can’t Connect to Backend

- Ensure backend is up: `curl http://localhost:8080/actuator/health`
- Check CORS: backend allows `http://localhost:3000`
- Session cookies: inspect in browser DevTools (F12 → Application → Cookies)
- Network tab: check for failed requests and error messages

### Model Not Loading (ML Error)

- Verify XGBoost model exists: `./models/environmental_xgb.json`
- Set `ml.enabled=false` in `application-local.properties` if model missing
- Check logs: `grep -i xgboost logs/spring-boot.log`
- Ensure XGBoost4J dependency is on classpath: `gradle dependencies | grep xgboost`

### TimeZone Mismatch (Historical Data Shows Wrong Times)

- Backend must use UTC: `serverTimezone=UTC` in datasource URL ✓
- Frontend sends UTC: `Date.toISOString()` ✓
- Seed script uses UTC: `(Get-Date).ToUniversalTime()` ✓
- All three components aligned → data syncs correctly

---

## 📚 Development Workflow

### Adding a New Device Type

1. Add enum to `DeviceType` in `api.types.ts` (frontend)
2. Update backend enum in `Device.java`
3. Add signal profile in `mqtt-simulator.ps1` with base/amplitude
4. Seed new device: `.\scripts\seed-demo.ps1`

### Customizing Alert Thresholds

1. Edit device via `PUT /devices/{id}` with new `criticalValue` & `lowerValue`
2. Thresholds checked in `MetricService.checkThresholds()` on each measurement
3. Incident created when exceeded
4. Alert template sent if enabled

### Training New ML Model

1. Export sensor_data from MySQL:

   ```sql
   SELECT device_id, timestamp, value FROM sensor_data
   WHERE timestamp > DATE_SUB(NOW(), INTERVAL 3 MONTH)
   INTO OUTFILE ‘/var/lib/mysql/sensor_history.csv’
   FIELDS TERMINATED BY ‘,’
   ```

2. Prepare features in Python (sklearn + pandas)
3. Train XGBoost with GridSearchCV
4. Save as JSON:
   ```python
   booster.save_model(‘./models/environmental_xgb.json’)
   ```
5. Restart backend to reload model

### Writing Custom Tests

```bash
# Backend tests
gradle test

# Frontend tests (if configured)
cd src/frontend && npm run test
```

---

## 📄 License

MIT

---

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch: `git checkout -b feature/my-feature`
3. Commit changes: `git commit -am ‘Add my feature’`
4. Push to branch: `git push origin feature/my-feature`
5. Submit pull request to `main` branch

---

## 📞 Support

For issues or questions:

1. **Check troubleshooting** section above for common issues
2. **Review logs:**
   - Backend: `logs/spring-boot.log`
   - Frontend: Browser DevTools Console (F12)
   - MQTT: Check PowerShell window output
3. **Enable debug logging:**
   ```properties
   logging.level.root=DEBUG
   logging.level.org.proteus1121=DEBUG
   ```

**Key Log Locations:**

- Backend Spring Boot: `logs/spring-boot.log` (when running locally)
- Frontend Webpack: Console in dev server window
- MySQL: Check Windows Event Viewer or MySQL error log
- MQTT: Mosquitto console output
