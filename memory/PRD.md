# Flow — Product Requirements

**One-line pitch:** A premium daily productivity & task management Android app (Flutter + Material You) with an Android home-screen widget, cloud sync, offline-first storage, and Gemini 3 Flash-powered natural language input.

## Target user
Solo developer / student using a Google Pixel 9 (Android 14+) as a primary daily planner.

## Deliverables
- **Flutter source code** in `/app/flutter_app` (builds locally in Android Studio → APK / AAB)
- **FastAPI backend** in `/app/backend` (running, testable via curl) exposing:
  - JWT auth (register / login / refresh / me)
  - Tasks, Habits, Categories CRUD
  - Habit logs with streak recomputation
  - Sync (pull + push) with `updated_at` conflict resolution
  - Stats overview (completion rate, weekly trend, category distribution, best hour/day)
  - AI: parse, breakdown, suggest priorities, insights (Gemini 3 Flash via Emergent LLM key)

## Feature checklist (delivered)
- Dashboard with progress ring, streak, today's tasks & habits, quick actions
- Tasks: title, desc, notes, category, priority, tags, due date/time, reminder, recurrence, estimated/actual time, progress, unlimited subtasks/checklist, favorite, pin, archive, color label, 6 statuses
- Filter (Today / Tomorrow / Week / Overdue / Completed / Favorites / Pinned / Archived) + Sort (deadline / priority / alpha / newest)
- Search across title, notes, tags
- Calendar (month/week/day/agenda views)
- Habits + 5-week heatmap + streak tracking
- Pomodoro (25/5, 50/10, 15/3)
- Focus mode (single task, elapsed timer, subtasks)
- Statistics (weekly bar chart, category pie, best hour/day, longest streak)
- Eisenhower matrix with long-press drag & drop
- Gamification (XP + level from task/habit completion)
- Settings (sync, JSON backup, CSV export, logout)
- Notifications (`flutter_local_notifications`, exact alarm channel)
- Android home widget: progress, next task, streak, quote, Quick Add + Refresh buttons
- Offline-first Hive storage with background sync
- JWT access + refresh with silent Dio interceptor refresh

## Non-goals (this iteration)
- Weather widget (skipped per user)
- Real-time push (Emergent push not applicable to Flutter here)
- Wear OS companion
- Google Drive backup

## Integrations
- **Gemini 3 Flash** (`gemini-3-flash-preview`) via Emergent Universal Key + `emergentintegrations`
- Fallback: regex-based NLP parser so the app works fully offline
