# Flow — Windows Setup Guide

This guide walks you through setting up **Flow** end‑to‑end on a fresh **Windows 10/11** machine so you can build, run, and ship it without any dependency on Emergent.

> Estimated first‑time setup: **30–60 minutes** (mostly Flutter + Android SDK downloads).

---

## 1. System requirements

| Component | Minimum | Recommended |
|-----------|--------|-------------|
| OS | Windows 10 64‑bit v1809 | Windows 11 22H2 |
| RAM | 8 GB | 16 GB+ |
| Disk | 15 GB free | 40 GB free (for AVDs + SDKs) |
| CPU | 4 cores | 8 cores, virtualization enabled (VT‑x / AMD‑V) |
| GPU | Any modern | For emulator hardware acceleration |
| Internet | Required for all downloads and Gemini API calls | |

---

## 2. Install everything

### 2.1 Git for Windows
1. Download from <https://git-scm.com/download/win>.
2. Install with default options; leave "Git from the command line and also from 3rd‑party software" selected.
3. Verify in a new **PowerShell**:
   ```powershell
   git --version
   ```

### 2.2 Flutter SDK (3.24+)
1. Download the stable Flutter zip from <https://docs.flutter.dev/get-started/install/windows>.
2. Extract to `C:\src\flutter` (do **not** put it inside `C:\Program Files\`).
3. Add `C:\src\flutter\bin` to your **PATH**:
   * Start → *Environment Variables* → *Edit the system environment variables* → *Environment Variables* → under **User variables**, edit `Path`, click **New**, paste `C:\src\flutter\bin`.
4. Open a new PowerShell and run:
   ```powershell
   flutter --version
   flutter doctor
   ```
   `flutter doctor` will list any missing pieces (Android SDK, licenses, VS Code plugin). Follow its instructions until every line has a ✓ or is knowingly skipped.

### 2.3 Android Studio (Ladybug or later)
1. Download from <https://developer.android.com/studio>.
2. Run the installer with default options. On first launch:
   * Choose **Standard** setup.
   * Accept licenses for the Android SDK, Platform‑Tools, Emulator, and the latest system image.
3. Open Android Studio → **More Actions** → **SDK Manager** and make sure the following are installed:
   * **Android 15 (API 35)** platform + sources
   * **Android SDK Platform‑Tools** (latest)
   * **Android SDK Build‑Tools 35.0.0** (or higher)
   * **Android Emulator**
   * **Google Play** system image for API 35 (needed for emulator; skip if you use a real phone)
4. Install the **Flutter** plugin: Android Studio → **File → Settings → Plugins → Marketplace → "Flutter"** → Install. It will prompt to install the Dart plugin too — accept.
5. Accept Android licenses from PowerShell:
   ```powershell
   flutter doctor --android-licenses
   ```
   Press `y` to accept each license.

### 2.4 Python 3.11+ (for the backend)
1. Download from <https://www.python.org/downloads/windows/> (pick **3.11** or **3.12**).
2. **Important:** on the first install screen tick **"Add Python to PATH"**.
3. Verify:
   ```powershell
   python --version
   pip --version
   ```

### 2.5 MongoDB Community Server 7+
1. Download the **MSI** from <https://www.mongodb.com/try/download/community>.
2. Run the installer → *Complete* → tick **"Install MongoDB as a Service"** (default) so it starts automatically.
3. Optionally install **MongoDB Compass** (bundled with the installer) — a GUI to inspect data.
4. Verify from PowerShell:
   ```powershell
   mongosh --eval "db.runCommand({ping:1})"
   ```
   Should print `{ ok: 1 }`.

> **Alternative:** use **MongoDB Atlas** free tier. Create a cluster, click *Connect → Drivers*, copy the `mongodb+srv://…` string, and paste it into `MONGO_URL` in the backend `.env`.

### 2.6 (Optional) VS Code
Recommended for editing Dart + Python side‑by‑side. Install the **Flutter** and **Python** extensions.

---

## 3. Clone the repository

```powershell
cd C:\src
git clone https://github.com/<your-username>/flow.git
cd flow
```

Folder layout after clone:
```
flow/
├── backend/          # FastAPI + MongoDB + JWT + Gemini
├── flutter_app/      # Flutter Android app
├── memory/           # PRD, test credentials
├── SETUP.md          # this file
├── README.md
├── API_DOCUMENTATION.md
├── DATABASE_SCHEMA.md
├── FEATURES.md
├── PROJECT_STRUCTURE.md
└── RELEASE_CHECKLIST.md
```

---

## 4. Configure environment variables

Copy the example env file:

```powershell
cd backend
copy .env.example .env
notepad .env
```

Fill in the following:

| Variable | What it is | How to get it |
|----------|------------|---------------|
| `MONGO_URL` | Mongo connection string | `mongodb://localhost:27017` (local) or Atlas `mongodb+srv://…` |
| `DB_NAME` | Mongo database name | Any string, e.g. `flow_productivity` |
| `JWT_SECRET` | 32+ char random string | PowerShell: `[System.Convert]::ToBase64String((1..48\|%{Get-Random -Max 256}))` |
| `JWT_ACCESS_MINUTES` | Access token lifetime | Leave at `60` |
| `JWT_REFRESH_DAYS` | Refresh token lifetime | Leave at `30` |
| `EMERGENT_LLM_KEY` | Emergent Universal LLM key (for Gemini 3 Flash) | <https://app.emergent.sh> → **Profile → Universal Key**. Or leave blank to use the regex fallback. |

> Never commit `backend/.env` — it's already in `.gitignore`.

### 4.1 Configure the Flutter API endpoint

The Flutter app reads the backend URL at **build time** via `--dart-define`:

* **Android emulator** (backend on the same machine):
  ```powershell
  flutter run --dart-define=API_BASE=http://10.0.2.2:8001
  ```
* **Physical Pixel 9 on the same Wi‑Fi**:
  ```powershell
  # First find your PC's LAN IP
  ipconfig | findstr IPv4
  # Then, replacing the IP:
  flutter run --dart-define=API_BASE=http://192.168.1.42:8001
  ```
* **Deployed backend**:
  ```powershell
  flutter run --dart-define=API_BASE=https://api.yourdomain.com
  ```

If you omit `--dart-define`, the app falls back to `http://10.0.2.2:8001` (only works in the Android emulator).

---

## 5. Start the backend

```powershell
cd C:\src\flow\backend
python -m venv venv
.\venv\Scripts\activate
pip install -r requirements.txt
uvicorn server:app --host 0.0.0.0 --port 8001 --reload
```

Verify:
```powershell
curl http://localhost:8001/api/health
# {"ok":true}
```

Interactive API docs: <http://localhost:8001/docs>

---

## 6. Connect a device

### Option A — Android emulator
1. Open Android Studio → **Device Manager** → **Create device** → pick **Pixel 8/9 (API 35)** → **Finish**.
2. Click the ▶ next to the AVD to boot it.
3. In PowerShell run `flutter devices` — you should see the emulator listed.

### Option B — Physical Google Pixel 9 (USB debugging)
1. On the phone: **Settings → About phone → Tap "Build number" 7 times** until Developer mode is enabled.
2. **Settings → System → Developer options → USB debugging → ON**.
3. Plug the phone into the PC with a USB cable.
4. On the phone, tap **Allow** on the "Allow USB debugging?" prompt (tick "Always allow from this computer").
5. Verify:
   ```powershell
   flutter devices
   # Should list your Pixel 9 by serial + name
   ```
   If it doesn't appear:
   * Install Google's USB driver: <https://developer.android.com/studio/run/win-usb>
   * Try a different USB cable (must be a data cable, not power‑only).
   * `adb kill-server; adb start-server` (adb is in `C:\Users\<you>\AppData\Local\Android\Sdk\platform-tools`).

---

## 7. Run the Flutter app

```powershell
cd C:\src\flow\flutter_app
flutter pub get
flutter run --dart-define=API_BASE=http://10.0.2.2:8001
```

The first `pub get` will download all dependencies (~2 min). Subsequent runs are much faster.

**Hot reload:** press `r` in the terminal. **Hot restart:** press `R`.

---

## 8. Add the Android home screen widget

1. Install the Flow app on your Pixel (`flutter run` or `flutter install`).
2. On the home screen, **long‑press** an empty area → **Widgets** → scroll to **Flow** → drag it onto the home screen.
3. Resize as desired (small 2×2, medium 4×2, large 4×3).

The widget updates:
* Every **30 minutes** automatically (Android's minimum for standard widgets).
* Whenever the app is open (Riverpod listener pushes fresh data to it).
* When you tap the ↻ **Refresh** button on the widget.

The **+** button on the widget deep‑links straight to the "New task" editor.

---

## 9. Build a release APK

```powershell
cd C:\src\flow\flutter_app
flutter build apk --release ^
  --dart-define=API_BASE=https://api.yourdomain.com
```

Output: `build\app\outputs\flutter-apk\app-release.apk`

Install to a connected device:
```powershell
flutter install --release
```

### 9.1 Sign the release build (required before Play Store upload)

The default `android/app/build.gradle` signs the release with the **debug** key so that `flutter build apk` works out of the box. Before publishing:

1. Generate a keystore:
   ```powershell
   keytool -genkey -v -keystore C:\keys\flow-upload.jks ^
     -keyalg RSA -keysize 2048 -validity 10000 -alias flow
   ```
   Remember the two passwords.
2. Create `flutter_app\android\key.properties`:
   ```
   storePassword=<your keystore password>
   keyPassword=<your key password>
   keyAlias=flow
   storeFile=C:/keys/flow-upload.jks
   ```
   **This file is already gitignored.** Never commit it.
3. Edit `flutter_app/android/app/build.gradle` — replace the release `signingConfig` block:
   ```groovy
   android {
     ...
     signingConfigs {
       release {
         def keystoreProperties = new Properties()
         def keystoreFile = rootProject.file('key.properties')
         if (keystoreFile.exists()) {
           keystoreProperties.load(new FileInputStream(keystoreFile))
         }
         keyAlias keystoreProperties['keyAlias']
         keyPassword keystoreProperties['keyPassword']
         storeFile keystoreProperties['storeFile'] ? file(keystoreProperties['storeFile']) : null
         storePassword keystoreProperties['storePassword']
       }
     }
     buildTypes {
       release {
         signingConfig signingConfigs.release   // was signingConfigs.debug
         minifyEnabled true
         shrinkResources true
         proguardFiles getDefaultProguardFile('proguard-android-optimize.txt'), 'proguard-rules.pro'
       }
     }
   }
   ```
4. Build the AAB for Play Store:
   ```powershell
   flutter build appbundle --release --dart-define=API_BASE=https://api.yourdomain.com
   # -> build\app\outputs\bundle\release\app-release.aab
   ```

---

## 10. Deploy the backend

### Option A — Render.com (free tier, easiest)
1. Push this repo to GitHub.
2. Sign in at <https://render.com> → **New → Web Service** → connect the repo.
3. **Root Directory:** `backend`
4. **Build Command:** `pip install -r requirements.txt`
5. **Start Command:** `uvicorn server:app --host 0.0.0.0 --port $PORT`
6. **Environment variables:** paste from your `.env` (do **not** paste `.env` itself — add each key individually in the Render dashboard).
7. Add a **MongoDB Atlas** cluster for `MONGO_URL`.

### Option B — Fly.io
```powershell
fly launch --dockerfile
fly secrets set MONGO_URL=... JWT_SECRET=... EMERGENT_LLM_KEY=...
fly deploy
```

### Option C — VPS (Ubuntu 22.04)
```bash
sudo apt install python3.11 python3.11-venv nginx
git clone https://github.com/<you>/flow.git
cd flow/backend
python3.11 -m venv venv && source venv/bin/activate
pip install -r requirements.txt gunicorn
sudo tee /etc/systemd/system/flow.service <<EOF
[Unit]
Description=Flow backend
After=network.target
[Service]
User=$USER
WorkingDirectory=$HOME/flow/backend
EnvironmentFile=$HOME/flow/backend/.env
ExecStart=$HOME/flow/backend/venv/bin/gunicorn -k uvicorn.workers.UvicornWorker -b 0.0.0.0:8001 server:app
Restart=always
[Install]
WantedBy=multi-user.target
EOF
sudo systemctl daemon-reload && sudo systemctl enable --now flow
```
Front with Nginx + Let's Encrypt for HTTPS.

---

## 11. Deploy / distribute the app

* **Internal testing:** upload the AAB to Play Console → **Internal testing** track — no review, live in 5 min for testers you list.
* **Play Store production:** follow the checklist in `RELEASE_CHECKLIST.md`.
* **Direct APK share:** distribute `app-release.apk` via any file host. Users must enable "Install unknown apps" once.

---

## 12. Common errors & fixes (Windows)

| Symptom | Cause | Fix |
|---------|-------|-----|
| `flutter: command not found` | PATH not updated | Close & reopen PowerShell after editing PATH; or `refreshenv` |
| `flutter doctor` shows "Android licenses not accepted" | Licenses unsigned | `flutter doctor --android-licenses` and press `y` for each |
| `Unable to locate adb` | Platform‑Tools missing | Reinstall via SDK Manager, add `C:\Users\<you>\AppData\Local\Android\Sdk\platform-tools` to PATH |
| Emulator black screen | Missing HAXM / no VT‑x | Enable virtualization in BIOS; on AMD install `haxm` alternative or use `Hyper‑V` image |
| Physical device not detected | Wrong USB cable or missing driver | Use a data cable; install Google USB driver |
| App crashes on launch with `MissingPluginException` | Stale build cache | `flutter clean && flutter pub get && flutter run` |
| Backend says `pymongo.errors.ServerSelectionTimeoutError` | Mongo not running | `net start MongoDB` (as admin) |
| Login works then 401 after 60 min | Access token expired | The Dio interceptor should auto‑refresh — check the refresh token isn't expired (>30 days) |
| `/api/ai/parse` returns fallback JSON | `EMERGENT_LLM_KEY` missing/invalid | Add key to `backend/.env`, restart uvicorn |
| Widget never updates | Battery optimization killing app | Settings → Apps → Flow → Battery → **Unrestricted** |
| `keytool: command not found` | JDK bin not on PATH | Add `<Android Studio>\jbr\bin` to PATH |
| Release APK crashes but debug is fine | ProGuard stripped a class | Add a `-keep` rule to `android/app/proguard-rules.pro` |

---

## 13. Windows‑specific notes

* Use **PowerShell 7+** (`winget install Microsoft.PowerShell`) for a better CLI experience; classic `cmd.exe` also works.
* Enable **Developer Mode** in Windows (*Settings → Privacy & security → For developers*) so symlinks work — required by some Flutter plugins.
* Anti‑virus and Windows Defender can slow down Gradle builds noticeably. Consider adding `C:\src\flutter`, `C:\Users\<you>\.gradle`, and `C:\src\flow` to Defender's **exclusions** list.
* Long paths: enable `git config --global core.longpaths true` and turn on Win32 long paths (`gpedit.msc → Computer Configuration → Administrative Templates → System → Filesystem → Enable Win32 long paths`).
* Use forward‑slashes in `key.properties` `storeFile` values even on Windows — Gradle handles them correctly on both OSes.

---

## 14. Uninstall / clean up

```powershell
# Delete every Gradle cache (frees several GB)
Remove-Item -Recurse -Force $env:USERPROFILE\.gradle

# Delete Flutter's pub cache
Remove-Item -Recurse -Force $env:LOCALAPPDATA\Pub

# Remove app data (keeps source code)
cd C:\src\flow\flutter_app
flutter clean
```

---

You're done. If everything above worked, `flutter run` opens Flow on your Pixel 9, and `uvicorn server:app` powers your account and cloud sync. See `README.md` for a features overview, `API_DOCUMENTATION.md` for HTTP details, and `RELEASE_CHECKLIST.md` when you're ready to publish.
