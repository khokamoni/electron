# 🗳️ ElectGuard — Private & Secure Election Communication Suite

**ElectGuard** is a defense-grade, privacy-first communication mobile application built with **Flutter**, designed specifically for election observers, campaign legal desks, field monitors, and election coordinators operating in high-scrutiny and contested environments.

---

## 🚨 Emergency Distress Audio & Video Routing (Hot-Mic / Cam Dispatch Uplink)

When an election field observer or monitor gets into an accident, faces voter intimidation, or calls for immediate assistance:

### 1. 🎤 / 📹 Direct Distress Feed to Command Dashboard
- **Live Voice Routing**: When an emergency distress trigger occurs (via SOS Panic button, distress gesture, or emergency beacon), the device's audio microphone stream is routed with low latency directly to the Central Admin Fleet Dashboard.
- **Live Video Visualization**: The camera feed is simultaneously uplinked to the admin screen with a live visualizer showing the exact surrounding situation.
- **Real-Time GPS Coordinate Lock**: The emergency feed includes the exact latitude, longitude, polling station name, and battery level.
- **Visual Audio Decibel Meter**: The Admin Dashboard displays live animated soundwave bars reflecting the observer speaking or asking for assistance.

### 2. 🚑 Rapid Response & Aid Dispatch
- The Admin can listen to the live voice channel, watch the situation unfold on the camera stream, and click **`DISPATCH RAPID AID`**.
- This dispatches nearest mobile legal and security escort units directly to the observer's GPS pin.

---

## 🏢 Enterprise Mobility Management (MDM) & Fleet Map

### 1. 📍 Live GPS / Google Map Fleet Monitor
- Multi-device interactive tactical map with real-time observer locations, battery meters, and sensor statuses across districts.

### 2. 🔍 Lost Device Recovery Mode
- **Remote GPS Activation**: Overrides battery savers to continuously transmit precise recovery coordinates.
- **Acoustic Locator Siren**: Triggers a high-pitch acoustic locator alert on the missing device's speakers.
- **Lost Screen Lock**: Displays an official Election Commission recovery notice while locking out all local data.

### 3. 🎛️ Remote Hardware Sensor Control (Kill-Switches)
- **Remote Camera Kill-Switch**: Remotely lock out camera hardware (e.g. inside secret voting compartments).
- **Remote Mic Kill-Switch**: Remotely lock out microphone recording during confidential vote tallying.
- **Administrative Transparency**: Device shows sensor states (`IN-USE`, `IDLE`, or `BLOCKED BY ADMIN`).

### 4. 🕒 Operational Hours & Privacy Boundary
- Monitoring and telemetry are active strictly during election operations (06:00 – 22:00). Outside duty hours, telemetry is suspended unless a lost device incident is declared.

### 5. 📜 Immutable Audit Trail
- All administrative actions, sensor overrides, and emergency feed views are cryptographically signed and logged with justification.

---

## 🚀 Key Communication Capabilities

- **Encrypted Voice & Video Calls**: 1-on-1 calls with SAS verification numbers and multi-party conference rooms.
- **Secure Messaging**: 256-bit voice memos with waveforms, encrypted text, and operational group channels.
- **Disappearing Messages (Auto-Shredder)**: Auto-destruct timers (30s, 5m, 1h, 24h) zeroizing expired packets.
- **Secure Evidence Camera**: Real-time viewfinder with SHA-256 tamper-proof watermark, GPS stamp, and EXIF scrubber.
- **Plausible Deniability Decoy Calculator**: Master PIN (`7391`) unlocks the app; Duress PIN (`9999`) opens a functional decoy calculator.
- **Panic Wipe**: Instantly zeroizes local memory, secret keys, and database.

---

## 🔑 Default Credentials for Testing

| Mode | PIN | Purpose |
| :--- | :--- | :--- |
| **Normal Master Access** | `7391` | Unlocks ElectGuard full encrypted suite |
| **Duress / Coercion Access** | `9999` | Launches innocent Decoy Calculator |
| **Organization Admin Console** | `1337` | Unlocks Device Policy & Fleet Map |
| **Biometric Bypass** | Tap *Biometric ID* | Authenticates simulated fingerprint |
