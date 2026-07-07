# Flow — Daily Productivity & Task Management

A premium, offline-first Android productivity app built with **Flutter + Material You**, an Android **home‑screen widget**, a **FastAPI + MongoDB** backend, and **Gemini 3 Flash** for natural language task parsing.

> Turquoise-forward dark theme. Optimized for Google Pixel 9 (Android 14+). Tablet & landscape ready.

---

## ✨ Features shipped

### Core
- **Dashboard** — greeting, progress ring, streak, today's tasks & habits, quick actions, quote card
- **Tasks** — full CRUD with title, description, notes (markdown), category, priority, tags, due date/time, reminder, recurrence, estimated/actual time, progress, unlimited subtasks/checklist, favorite, pin, archive, color label, six statuses
- **Natural Language Input** — "Finish resume tomorrow 7 PM high priority #placement" is parsed by **Gemini 3 Flash** (with a regex fallback that works offline)
- **AI Task Breakdown** — break large tasks into 3–7 actionable subtasks
- **Filter & Sort** — Today / Tomorrow / This week / Overdue / Completed / Favorites / Pinned / Archived + sort by deadline, priority, alphabetical, newest
- **Search** — title, description, notes, tags
- **Calendar** — month, week, day, agenda views
- **Habits** — daily/weekly/monthly frequency, streak tracking, 5-week heatmap
- **Pomodoro Timer** — 25/5, 50/10, 15/3 presets, break/focus cycles
- **Focus Mode** — distraction-free single-task view with elapsed timer + subtasks
- **Statistics** — completion rate, weekly bar chart, category pie chart, best hour/day, longest streak
- **Eisenhower Matrix** — 4 quadrants, long-press drag & drop to re-prioritize
- **Gamification** — XP + level (10 XP per task, 5 XP per habit)
- **Settings** — sync now, JSON backup, CSV export, logout
- **Categories** — 13 defaults auto-seeded on registration + unlimited custom
- **Tags** — unlimited, in-app editor
- **Offline-first** — everything works without internet, syncs when back online

### Android home screen widget
- Real Android widget (`FlowWidgetProvider` — an `AppWidgetProvider` via `home_widget`)
- Shows progress (done / left), next task, streak, motivational quote
- **Quick Add** button → deeplinks straight into the task editor
- **Refresh** button → background sync
- Resizable, updates every 30 min (or on data change)

### Cloud sync & auth
- Email + password with **JWT access + refresh tokens** (bcrypt hashed)
- Automatic silent token refresh via Dio interceptor
- Sync endpoint (`/api/sync/pull` + `/api/sync/push`) with `updated_at` conflict resolution

### AI (Gemini 3 Flash)
- `/api/ai/parse` — natural language → structured task
- `/api/ai/breakdown` — task → subtasks
- `/api/ai/suggest` — reorder tasks by urgency + importance
- `/api/ai/insights` — three actionable insights + productivity score
- All AI endpoints gracefully fall back to deterministic logic when offline

---

## 🏗️ Architecture

```
flutter_app/
  lib/
    main.dart                     # DI, theme, widget sync bootstrap
    core/
      theme/app_theme.dart        # Turquoise M3 dark/light themes
      router/app_router.dart      # go_router w/ auth guard
      network/api_client.dart     # Dio + JWT interceptor
      storage/local_store.dart    # Hive + secure token storage
      notifications/              # flutter_local_notifications
      widgets/main_scaffold.dart  # Bottom nav + FAB
      widgets/widget_sync.dart    # Push data to Android widget
      providers.dart              # Riverpod state notifiers
    data/
      models/models.dart          # Task, Habit, Category, HabitLog, Subtask
      repositories/               # Offline-first repos w/ background sync
    features/
      auth/, onboarding/, dashboard/, tasks/, calendar/,
      habits/, pomodoro/, focus/, stats/, eisenhower/, settings/
  android/
    app/src/main/
      AndroidManifest.xml         # Permissions + widget receiver
      kotlin/com/flow/productivity/
        MainActivity.kt
        FlowWidgetProvider.kt     # Home widget provider
      res/
        layout/flow_widget.xml    # Widget layout
        xml/flow_widget_info.xml  # Widget metadata
        drawable/widget_bg.xml    # Widget background
        values/{strings,styles,colors}.xml

backend/
  server.py     # FastAPI app: auth / tasks / habits / sync / ai / stats
  models.py     # Pydantic models
  auth.py       # JWT + bcrypt
  ai.py         # Gemini 3 Flash via emergentintegrations
  .env          # MONGO_URL, JWT_SECRET, EMERGENT_LLM_KEY
```

Layers: **presentation → repositories → API/local store**. Repositories treat Hive as the source of truth and push to the server in the background — the UI is never blocked by the network.

---

## 🚀 Quick start

### 1. Backend

```bash
cd backend
pip install -r requirements.txt
# Start MongoDB locally (or set MONGO_URL in .env)
uvicorn server:app --host 0.0.0.0 --port 8001 --reload
```

Backend is reachable at `http://localhost:8001/api`. Interactive docs at `http://localhost:8001/docs`.

### 2. Flutter app

Requires **Flutter 3.24+** and **Android SDK 35**.

```bash
cd flutter_app
flutter pub get

# Run on a connected Pixel 9 (or emulator)
# The Android emulator can reach your host machine via 10.0.2.2
flutter run \
  --dart-define=API_BASE=http://10.0.2.2:8001

# For a physical Pixel 9 use your machine's LAN IP:
flutter run --dart-define=API_BASE=http://192.168.1.42:8001
```

### 3. Build the release APK

```bash
cd flutter_app
flutter build apk --release \
  --dart-define=API_BASE=https://your-api-host.com

# Signed release for the Play Store
flutter build appbundle --release \
  --dart-define=API_BASE=https://your-api-host.com
```

The APK will be at `build/app/outputs/flutter-apk/app-release.apk`.

> **Signing:** the default config in `android/app/build.gradle` uses the debug key so `flutter build apk` works out of the box. Before publishing, replace `signingConfig signingConfigs.debug` in the `release` block with a proper release keystore (see [Flutter docs](https://docs.flutter.dev/deployment/android#signing-the-app)).

### 4. Install the home screen widget
After installing the APK, long-press an empty home screen → **Widgets** → **Flow** → drag to place. It supports resize.

---

## 🔑 Environment variables

`backend/.env`:
```dotenv
MONGO_URL="mongodb://localhost:27017"
DB_NAME="flow_productivity"
JWT_SECRET="change-this-in-production"
JWT_ACCESS_MINUTES=60
JWT_REFRESH_DAYS=30
EMERGENT_LLM_KEY=sk-emergent-...   # provided by Emergent for Gemini/OpenAI/Claude
```

The Emergent universal key is already wired in this repo. To use your own Gemini key, replace `emergentintegrations` usage in `backend/ai.py` with the official `google-generativeai` client (same JSON contract).

---

## 🧪 Testing the backend

```bash
# Health check
curl http://localhost:8001/api/health

# Register
TOKEN=$(curl -sX POST http://localhost:8001/api/auth/register \
  -H 'Content-Type: application/json' \
  -d '{"email":"me@flow.app","password":"password123","name":"Me"}' \
  | python -c "import sys,json;print(json.load(sys.stdin)['access_token'])")

# Create a task
curl -sX POST http://localhost:8001/api/tasks \
  -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  -d '{"title":"Ship Flow","priority":"high"}'

# AI parse
curl -sX POST http://localhost:8001/api/ai/parse \
  -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  -d '{"text":"Finish resume tomorrow 7 PM high priority #placement"}'
```

---

## 📱 Platform notes

- **Min SDK 24 / Target SDK 35** (Android 7 → 15)
- **Material You** dynamic colors via `dynamic_color` (auto on Android 12+)
- **Notification permission** requested at first launch (Android 13+)
- **Exact alarm permission** declared for precise reminders (Android 12+)
- Landscape and tablet layouts inherit from Material Navigation defaults

---

## 🗺️ Roadmap
- Google Drive / Nextcloud automatic backup
- Voice notes attachment recording
- Widget "Complete task" tap action (needs RemoteViews click routing → Flutter callback — placeholder wired via `home_widget` background broadcast)
- Weekly PDF report export
- Wear OS companion tile

---

## 📄 License
Personal use. Fork freely.
