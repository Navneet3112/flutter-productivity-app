# Flow — Premium Daily Productivity for Android

> A beautifully crafted Flutter + FastAPI productivity app with an Android home‑screen widget, cloud sync, offline‑first storage, and Gemini 3 Flash‑powered natural language input.

**Turquoise‑forward dark theme. Optimised for the Google Pixel 9. Tablet & landscape ready.**

<p align="center">
  <em>Replace these placeholders with real captures before publishing:</em><br/><br/>
  <img src="docs/screenshots/dashboard.png" alt="Dashboard" width="220"/>
  <img src="docs/screenshots/tasks.png"     alt="Tasks"     width="220"/>
  <img src="docs/screenshots/calendar.png"  alt="Calendar"  width="220"/>
  <br/>
  <img src="docs/screenshots/habits.png"    alt="Habits"    width="220"/>
  <img src="docs/screenshots/stats.png"     alt="Statistics" width="220"/>
  <img src="docs/screenshots/widget.png"    alt="Home Widget" width="220"/>
</p>

---

## Table of contents

- [Features](#features)
- [Architecture](#architecture)
- [Folder structure](#folder-structure)
- [Technology stack](#technology-stack)
- [Installation](#installation)
- [Running locally](#running-locally)
- [Building the APK](#building-the-apk)
- [Deployment](#deployment)
- [Documentation index](#documentation-index)
- [Future improvements](#future-improvements)
- [License](#license)

---

## Features

### Everyday productivity
- **Dashboard** — greeting, progress ring, streak, today's tasks & habits, quick actions, motivational quote.
- **Tasks** — full CRUD with title, description, markdown notes, category, priority, tags, due date/time, reminder, recurrence, estimated/actual time, progress, unlimited subtasks & checklists, favourite/pin/archive, colour label, 6 statuses.
- **Natural language input** — "Finish resume tomorrow 7 PM high priority #placement" is parsed by Gemini 3 Flash; regex fallback keeps it working offline.
- **AI task breakdown** — one tap turns a big task into 3–7 actionable subtasks.
- **Filters** — Today · Tomorrow · This week · Overdue · Completed · Favourites · Pinned · Archived.
- **Sorting** — Deadline · Priority · Alphabetical · Newest.
- **Full‑text search** — title, description, notes, tags.
- **Calendar** — month, week, day, and agenda views.
- **Habits** — daily/weekly/monthly frequency, streak, longest streak, 5‑week heatmap.
- **Pomodoro** — 25/5, 50/10, 15/3 presets, break cycles.
- **Focus mode** — distraction‑free single task with elapsed timer.
- **Statistics** — completion rate, weekly bar chart, category pie, best hour/day, longest streak.
- **Eisenhower matrix** — long‑press drag & drop to re‑prioritise.
- **Gamification** — XP + level (10 XP per task, 5 XP per habit).

### Native Android integration
- Real **home‑screen widget** with progress, next task, streak, quote + Quick Add & Refresh buttons.
- **Deep links** — the widget opens the task editor directly.
- **Material You** dynamic colour on Android 12+ (falls back to turquoise theme).
- **Notifications** with exact‑alarm scheduling that survives reboot.

### Reliability
- **Offline‑first** — Hive is the source of truth; every action is instant.
- **JWT** access + refresh tokens with silent Dio interceptor refresh.
- **Cloud sync** — `updated_at` last‑write‑wins conflict resolution.
- **JSON & CSV export** — full account backup from the Settings screen.

See [`FEATURES.md`](./FEATURES.md) for the exhaustive status matrix.

---

## Architecture

```mermaid
flowchart LR
  subgraph Phone["📱 Android device"]
    UI[Flutter UI<br/>Riverpod + go_router]
    Hive[(Hive local DB<br/>Source of truth)]
    Secure[(flutter_secure_storage<br/>JWT tokens)]
    Widget[Home widget<br/>FlowWidgetProvider.kt]
    Notif[Local notifications<br/>flutter_local_notifications]

    UI -->|read/write| Hive
    UI --> Secure
    UI -->|WidgetSyncService| Widget
    UI --> Notif
  end

  subgraph Cloud["☁️ Backend"]
    API[FastAPI<br/>server.py]
    Mongo[(MongoDB<br/>flow_productivity)]
    Gemini{{Gemini 3 Flash<br/>via emergentintegrations}}
  end

  UI -->|Dio + JWT| API
  API --> Mongo
  API --> Gemini
```

The Flutter client is fully functional offline. Every write hits Hive first; a background push publishes it to the FastAPI backend. On next open (or pull‑to‑refresh) the client pulls the latest snapshot for the user.

---

## Folder structure

```
flow/
├── backend/          # FastAPI + MongoDB + JWT + Gemini
├── flutter_app/      # Flutter Android client
│   ├── lib/          # Dart source (core, data, features, main)
│   ├── android/      # Native Android project (Manifest, Kotlin widget, Gradle)
│   └── assets/       # Icons + fonts
├── memory/           # PRD + test credentials
├── tests/            # Backend pytest suite
├── docs/
│   └── screenshots/  # Marketing captures (placeholders)
├── SETUP.md          # Windows-first end-to-end setup
├── API_DOCUMENTATION.md
├── DATABASE_SCHEMA.md
├── FEATURES.md
├── PROJECT_STRUCTURE.md
├── RELEASE_CHECKLIST.md
└── README.md         # this file
```

Full breakdown in [`PROJECT_STRUCTURE.md`](./PROJECT_STRUCTURE.md).

---

## Technology stack

| Layer | Choice | Why |
|-------|--------|-----|
| Mobile UI | **Flutter 3.24+ · Material 3 · Dart 3.5** | Single codebase, gorgeous animations, native Pixel performance |
| Local DB | **Hive** | Zero‑config offline storage, faster than SQLite for KV loads |
| State | **Riverpod 2** | Compile‑safe DI, no BuildContext coupling |
| Routing | **go_router 14** | Declarative deep‑link‑aware navigation |
| Network | **Dio 5** | Interceptor for silent JWT refresh |
| Secure storage | **flutter_secure_storage** | Encrypted SharedPreferences for tokens |
| Notifications | **flutter_local_notifications 17** | Exact alarms, reboot recovery |
| Home widget | **home_widget** + native `AppWidgetProvider` (Kotlin) | Real Android widget, not a fake preview |
| Charts | **fl_chart** | Beautiful animated bars & pies |
| Backend | **FastAPI 0.110 + Motor + Pydantic v2** | Async Mongo access, auto docs |
| Database | **MongoDB 7** | Document model fits the polymorphic task shape |
| Auth | **PyJWT + bcrypt** | HS256 tokens, salted hashes |
| AI | **Gemini 3 Flash** via `emergentintegrations` | Fast, cheap, no external key required |

Full pinned lists in `flutter_app/pubspec.yaml` and `backend/requirements.txt`.

---

## Installation

### Prerequisites (Windows / macOS / Linux)
- Flutter **3.24+** (with the Android SDK)
- Android Studio (Ladybug or newer)
- Python **3.11+**
- MongoDB **7+** (local or Atlas)

Windows users: follow the step‑by‑step guide in **[SETUP.md](./SETUP.md)** — it covers Flutter, Android Studio, Python, MongoDB, USB debugging, and every gotcha.

### Clone & configure

```bash
git clone https://github.com/<your-username>/flow.git
cd flow

# Backend
cd backend
cp .env.example .env      # then edit .env with your secrets
python -m venv venv && source venv/bin/activate      # on Windows: .\venv\Scripts\activate
pip install -r requirements.txt

# Flutter
cd ../flutter_app
flutter pub get
```

### Configure environment variables

Everything the backend needs is in `backend/.env.example` — copy it to `backend/.env` and fill in real values. Common minimum:

```dotenv
MONGO_URL=mongodb://localhost:27017
DB_NAME=flow_productivity
JWT_SECRET=<48 random bytes>
JWT_ACCESS_MINUTES=60
JWT_REFRESH_DAYS=30
EMERGENT_LLM_KEY=<your Emergent Universal Key>
```

The Flutter app doesn't have an `.env` — it takes the backend URL at build time:

```bash
flutter run --dart-define=API_BASE=http://10.0.2.2:8001            # emulator
flutter run --dart-define=API_BASE=http://192.168.1.42:8001         # LAN device
flutter run --dart-define=API_BASE=https://api.yourdomain.com       # prod
```

---

## Running locally

```bash
# Terminal 1 — backend
cd backend
uvicorn server:app --host 0.0.0.0 --port 8001 --reload
# → http://localhost:8001/docs

# Terminal 2 — Flutter (with a Pixel 9 or emulator connected)
cd flutter_app
flutter run --dart-define=API_BASE=http://10.0.2.2:8001
```

Verify the backend independently:
```bash
curl http://localhost:8001/api/health   # → {"ok":true}
```

Full endpoint reference: **[API_DOCUMENTATION.md](./API_DOCUMENTATION.md)**.

---

## Building the APK

```bash
cd flutter_app
flutter build apk --release --dart-define=API_BASE=https://api.yourdomain.com
# → build/app/outputs/flutter-apk/app-release.apk

# For Play Store:
flutter build appbundle --release --dart-define=API_BASE=https://api.yourdomain.com
# → build/app/outputs/bundle/release/app-release.aab
```

Signing a release keystore is documented in [`SETUP.md §9.1`](./SETUP.md#91-sign-the-release-build-required-before-play-store-upload) and [`RELEASE_CHECKLIST.md §6`](./RELEASE_CHECKLIST.md#6-build--signing).

---

## Deployment

### Backend (pick one)
- **Render.com** — connect the repo, root dir `backend`, `pip install -r requirements.txt` build, `uvicorn server:app --host 0.0.0.0 --port $PORT` start. Add each env var in the dashboard.
- **Fly.io** — `fly launch` then `fly secrets set …` and `fly deploy`.
- **VPS** — full systemd unit example in `SETUP.md §10 Option C`.

### App
- **Direct APK** — ship `app-release.apk` to testers.
- **Play Store internal testing** — upload the AAB to the Internal track; live in ~5 min.
- **Play Store production** — follow [`RELEASE_CHECKLIST.md`](./RELEASE_CHECKLIST.md).

---

## Documentation index

| File | Purpose |
|------|---------|
| [`SETUP.md`](./SETUP.md) | Windows‑first end‑to‑end setup guide |
| [`API_DOCUMENTATION.md`](./API_DOCUMENTATION.md) | Every HTTP endpoint with request/response examples |
| [`DATABASE_SCHEMA.md`](./DATABASE_SCHEMA.md) | Mongo collections, fields, indexes, relationships |
| [`PROJECT_STRUCTURE.md`](./PROJECT_STRUCTURE.md) | Folder‑by‑folder map |
| [`FEATURES.md`](./FEATURES.md) | Feature status matrix (✅ / 🟡 / ⛔️) |
| [`RELEASE_CHECKLIST.md`](./RELEASE_CHECKLIST.md) | Pre‑Play‑Store checklist |
| [`backend/.env.example`](./backend/.env.example) | All required environment variables |
| [`memory/PRD.md`](./memory/PRD.md) | Product requirements |

---

## Future improvements

- **Widget "complete task" tap** — per‑item RemoteViews click routing back into Flutter through `home_widget`'s background isolate.
- **Voice notes** — recorder + audio playback for `Attachment.kind == "voice"`.
- **Google Drive automatic backup** — nightly zipped export to the user's Drive.
- **Recurring task materialisation** — server cron that spawns the next instance when a recurring task is completed.
- **Achievements / badges** — front‑end for the `xp` / `level` primitives already in the schema.
- **Weekly PDF report** — generated server‑side and emailed on Sunday nights.
- **Wear OS companion tile** — glance‑at streak + next task from your wrist.
- **Widget variants** — dedicated small/medium/large layouts with their own `<receiver>` entries.

---

## License

Personal use. Fork freely for your own productivity setup.
