# Flow — Project Structure

A map of every meaningful folder and file in the repo, and why it exists.

```
flow/
├── backend/                       # Python FastAPI + MongoDB service
│   ├── server.py                  # Main FastAPI app, all HTTP routes, CORS
│   ├── models.py                  # Pydantic request/response + Mongo document models
│   ├── auth.py                    # JWT sign/verify + bcrypt password hashing
│   ├── ai.py                      # Gemini 3 Flash NLP calls + regex fallbacks
│   ├── requirements.txt           # Pinned Python dependencies (pip freeze)
│   ├── .env                       # Real secrets — NEVER commit (gitignored)
│   └── .env.example               # Documented placeholder for onboarding
│
├── flutter_app/                   # Flutter mobile client (Android target)
│   ├── lib/
│   │   ├── main.dart              # App bootstrap, DI, theme, home_widget callback
│   │   ├── core/
│   │   │   ├── theme/
│   │   │   │   └── app_theme.dart # Turquoise Material 3 dark/light themes
│   │   │   ├── router/
│   │   │   │   └── app_router.dart# go_router config + auth guard redirect
│   │   │   ├── network/
│   │   │   │   └── api_client.dart# Dio instance + JWT interceptor + refresh
│   │   │   ├── storage/
│   │   │   │   └── local_store.dart # Hive boxes + flutter_secure_storage tokens
│   │   │   ├── notifications/
│   │   │   │   └── notification_service.dart # flutter_local_notifications wrapper
│   │   │   ├── widgets/
│   │   │   │   ├── main_scaffold.dart # Bottom nav + FAB used by every tab
│   │   │   │   └── widget_sync.dart   # Pushes state -> Android home widget
│   │   │   └── providers.dart     # Riverpod StateNotifiers for tasks/habits/categories
│   │   ├── data/
│   │   │   ├── models/
│   │   │   │   └── models.dart    # TaskModel, HabitModel, CategoryModel, Subtask, HabitLog
│   │   │   └── repositories/
│   │   │       ├── auth_repository.dart      # register/login/refresh/me + token persistence
│   │   │       ├── task_repository.dart      # Hive-first CRUD + background API push + AI
│   │   │       └── habit_repository.dart     # Habits + logs + streak + Category repo
│   │   └── features/                  # One folder per screen family
│   │       ├── onboarding/splash_screen.dart
│   │       ├── auth/{login,register}_screen.dart
│   │       ├── dashboard/dashboard_screen.dart      # Progress ring, quick actions, today
│   │       ├── tasks/{tasks,task_editor}_screen.dart # List + filter + editor + NL input
│   │       ├── calendar/calendar_screen.dart        # Month/week/day/agenda views
│   │       ├── habits/habits_screen.dart            # Habit cards + 5-week heatmap
│   │       ├── pomodoro/pomodoro_screen.dart        # 25/5, 50/10, 15/3 timer
│   │       ├── focus/focus_screen.dart              # Distraction-free single-task
│   │       ├── stats/stats_screen.dart              # KPI tiles + bar/pie charts
│   │       ├── eisenhower/eisenhower_screen.dart    # Long-press drag & drop matrix
│   │       └── settings/settings_screen.dart        # Sync, backup, CSV, logout
│   │
│   ├── android/
│   │   ├── build.gradle           # Root Gradle
│   │   ├── settings.gradle        # Flutter Gradle plugin config
│   │   ├── gradle.properties      # JVM & AndroidX flags
│   │   ├── gradle/wrapper/gradle-wrapper.properties  # Pinned Gradle 8.9
│   │   ├── local.properties.example  # Copy to local.properties, add SDK path
│   │   └── app/
│   │       ├── build.gradle       # App-level Gradle, min/target SDK, signing
│   │       ├── proguard-rules.pro # Keep rules for release minification
│   │       └── src/main/
│   │           ├── AndroidManifest.xml   # Permissions, widget receiver, deeplink
│   │           ├── kotlin/com/flow/productivity/
│   │           │   ├── MainActivity.kt         # FlutterActivity
│   │           │   └── FlowWidgetProvider.kt   # AppWidgetProvider for home widget
│   │           └── res/
│   │               ├── layout/flow_widget.xml         # Widget layout XML
│   │               ├── xml/flow_widget_info.xml       # Widget metadata (sizes, update)
│   │               ├── drawable/widget_bg.xml         # Gradient background
│   │               ├── drawable/launch_background.xml # Splash background
│   │               ├── values/strings.xml
│   │               ├── values/styles.xml              # Launch + normal themes
│   │               └── values/colors.xml
│   │
│   ├── assets/
│   │   ├── icons/                 # (empty scaffold) additional icon SVGs
│   │   └── fonts/                 # Custom fonts if not using google_fonts
│   │
│   ├── pubspec.yaml               # Dart deps + assets manifest
│   ├── .gitignore                 # Flutter/Android build artefacts
│   └── README.md                  # Client-only quick reference
│
├── memory/
│   ├── PRD.md                     # Product requirements & scope
│   └── test_credentials.md        # Demo/E2E credentials (gitignored in prod)
│
├── tests/                         # Backend pytest suite (added by testing_agent)
│
├── SETUP.md                       # Windows-first end-to-end setup guide
├── README.md                      # Marketing-style overview + quick start
├── API_DOCUMENTATION.md           # Every REST endpoint with examples
├── DATABASE_SCHEMA.md             # Mongo collections, fields, indexes
├── FEATURES.md                    # Feature checklist + status matrix
├── PROJECT_STRUCTURE.md           # This file
├── RELEASE_CHECKLIST.md           # Pre-Play-Store checklist
└── .gitignore                     # Root ignore rules (.env, node_modules, build/, …)
```

## Key design choices

* **Hive is the source of truth** on the client — every screen reads/writes Hive, and repositories asynchronously push to the FastAPI server. This makes every action instant and lets the app work fully offline.
* **`updated_at` timestamps** on tasks/habits/categories drive a "last write wins" sync policy in `POST /api/sync/push`.
* **`flutter_secure_storage`** stores only JWT access + refresh tokens; the rest of the data sits in unencrypted Hive boxes (encryption can be enabled later per box).
* **`home_widget` package** is the Flutter ↔ Kotlin bridge for the Android widget. Dart writes into `SharedPreferences`; `FlowWidgetProvider` reads them and re-renders the RemoteViews.
* **`emergentintegrations`** wraps three LLM providers behind a single key. All AI endpoints fall back to deterministic code if the key is missing so no feature ever crashes offline.
* **go_router** handles routing including auth redirects, so screens don't manually check for tokens.
* **Riverpod** `StateNotifier` classes own the in-memory task/habit/category lists — UI rebuilds subscribe automatically.

## Where to add things

| I want to… | Edit / create |
|-----------|--------------|
| Add a new screen | `flutter_app/lib/features/<name>/<name>_screen.dart` + register a route in `core/router/app_router.dart` |
| Add a new API endpoint | Route in `backend/server.py`, model in `backend/models.py`, doc in `API_DOCUMENTATION.md` |
| Add a new Mongo field | Update the Pydantic model + `DATABASE_SCHEMA.md` |
| Add a new widget variant | New layout XML in `android/app/src/main/res/layout/`, new `xml/` metadata, register a second `<receiver>` in `AndroidManifest.xml` |
| Add a new AI prompt | Add a function in `backend/ai.py`, expose it as a route in `server.py`, add a `TaskRepository.<name>()` in Flutter |
| Ship a new dependency | `flutter pub add <pkg>` (Dart) or `pip install <pkg> && pip freeze > requirements.txt` (Python) |
