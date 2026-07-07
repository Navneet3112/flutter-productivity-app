# Flow — Features Matrix

Status legend: ✅ Fully implemented · 🟡 Partial · 🔒 Manual step required · ⛔️ Not started

## Core

| Feature | Status | Notes |
|--------|--------|-------|
| Email + password registration | ✅ | JWT access + refresh, bcrypt hashing |
| Login / logout | ✅ | Silent access token refresh via Dio interceptor |
| Multi‑device cloud sync | ✅ | `sync/pull` + `sync/push`, `updated_at` last‑write‑wins |
| Offline‑first storage | ✅ | Hive; every screen reads Hive so no network stalls |
| Dark mode (turquoise) | ✅ | Default theme |
| Light mode | ✅ | Material 3, unused by default |
| Material You (dynamic color) | ✅ | Via `dynamic_color` on Android 12+ |
| Notifications | ✅ | `flutter_local_notifications`, exact‑alarm permission declared |
| Deep links (widget → editor) | ✅ | `flow://task/new` intent‑filter registered |

## Task management

| Feature | Status |
|--------|--------|
| Create / edit / delete | ✅ |
| Title, description, notes (markdown) | ✅ |
| Category, priority (high/med/low) | ✅ |
| Tags (unlimited) | ✅ |
| Due date + due time | ✅ |
| Reminder → local notification | ✅ |
| Recurrence (none/daily/weekly/monthly/yearly/weekdays/custom) | 🟡 Field exists; server side stores; auto‑spawn of recurring instances is not yet automated |
| Estimated + actual minutes | ✅ (actual populated by Pomodoro attach flow) |
| Progress 0–100 | ✅ |
| Unlimited subtasks | ✅ |
| Checklist | ✅ (separate field) |
| Attachments (image / file / link / voice) | 🟡 Schema + endpoints ready; UI picker not wired |
| Location | 🟡 Free text only |
| Status (6 states) | ✅ |
| Favorite / Pin / Archive / Color label | ✅ |
| Natural language input | ✅ Gemini 3 Flash + regex fallback |
| AI task breakdown | ✅ |
| AI priority suggest | ✅ |
| Search (title / notes / tags) | ✅ |
| Filters (Today / Tomorrow / Week / Overdue / Completed / Favorites / Pinned / Archived) | ✅ |
| Sort (deadline / priority / alpha / newest) | ✅ |
| Custom drag‑and‑drop sort | 🟡 Long‑press drag works in Eisenhower matrix; free‑form list DnD not shipped |
| Swipe‑to‑complete / swipe‑to‑delete | ✅ Dismissible with left / right actions |

## Calendar

| Feature | Status |
|--------|--------|
| Month view | ✅ |
| Week view | ✅ |
| Day view | ✅ |
| Agenda view | ✅ |
| Timeline view | ⛔️ |

## Habits

| Feature | Status |
|--------|--------|
| Daily / weekly / monthly frequency | ✅ |
| Streak tracking | ✅ (server recomputes on every log) |
| Longest streak stored | ✅ |
| 5‑week heatmap | ✅ |
| Reminder time | 🟡 Field stored; local notification scheduling wired for tasks — habits use the same channel but require a per‑habit `scheduleTaskReminder` call, currently manual |
| Category assignment | ✅ |

## Focus & timers

| Feature | Status |
|--------|--------|
| Pomodoro 25/5, 50/10, 15/3 | ✅ |
| Custom pomodoro | 🟡 UI presets only |
| Attach timer to task | 🟡 Focus mode tracks elapsed; no auto‑Pomodoro session write yet |
| Focus mode (distraction free) | ✅ |

## Statistics

| Feature | Status |
|--------|--------|
| Daily / weekly / monthly completion counts | ✅ |
| Completion rate % | ✅ |
| Overdue / pending counts | ✅ |
| Category distribution pie chart | ✅ |
| Weekly bar chart | ✅ |
| Most productive hour & weekday | ✅ |
| Longest streak highlight | ✅ |
| Animated charts | ✅ (`fl_chart` default animations) |

## Eisenhower matrix

| Feature | Status |
|--------|--------|
| 4 quadrants (Urgent × Important) | ✅ |
| Long‑press drag & drop between quadrants | ✅ Adjusts priority + due_date accordingly |

## Gamification

| Feature | Status |
|--------|--------|
| XP (+10 per completed task, +5 per habit log) | ✅ |
| Levels (1 + xp/100) | ✅ Derived in `/stats/overview` |
| Achievements / badges (100 tasks, 30‑day streak, …) | ⛔️ Not shipped |
| Daily / weekly challenges | ⛔️ |

## Reports

| Feature | Status |
|--------|--------|
| Daily / weekly / monthly totals in Stats | ✅ |
| Export tasks to CSV | ✅ (Settings) |
| Export everything to JSON backup | ✅ (Settings) |
| Export PDF report | ⛔️ |

## Android home‑screen widget

| Feature | Status |
|--------|--------|
| Native `AppWidgetProvider` (Kotlin) | ✅ |
| Progress (done / left), streak, next task, quote | ✅ |
| Quick Add button (deep link to `/task/new`) | ✅ |
| Refresh button (background broadcast) | ✅ |
| Auto‑updates every 30 min + on state change | ✅ |
| Small / medium / large variants | 🟡 Single resizable layout ships today; distinct XMLs for small/medium/large are scaffolded but require duplicate `<receiver>` entries |
| Mark task complete from widget | ⛔️ Needs per‑item RemoteViews `PendingIntent` routing to Flutter |
| Scrollable task list inside widget | ⛔️ Requires `RemoteViewsService` (v0.7 roadmap) |

## Sync & backup

| Feature | Status |
|--------|--------|
| Automatic sync on app open + pull‑to‑refresh | ✅ |
| Manual "Sync now" | ✅ |
| Local JSON export & share | ✅ |
| CSV export | ✅ |
| Restore from JSON | 🟡 Endpoint + client picker missing; JSON file can be restored via `sync/push` in the API |
| Google Drive auto backup | ⛔️ |

## Settings

| Feature | Status |
|--------|--------|
| Sync now | ✅ |
| Export JSON / CSV | ✅ |
| Log out | ✅ |
| Change theme accent | ⛔️ Reserved (theme is currently fixed turquoise) |
| Notification preferences | 🟡 Global channel exists; per‑category toggle not wired |
| Language | ⛔️ English only |
| Default priority / reminder | ⛔️ |

## Known limitations

* **Live widget "Complete task"** — requires wiring per‑row RemoteViews `PendingIntent`s back into Flutter through `home_widget`'s background callback. Scaffolded but not shipped.
* **Recurring tasks** — the field is persisted, but a scheduler that materialises the next instance when the current one completes is not yet implemented.
* **Voice notes / attachment recording** — schema + endpoints exist, no UI recorder.
* **Play Store readiness** — release build works but requires you to plug in your own signing keystore (see `SETUP.md §9.1`) before publishing.
* **Push notifications** — deliberately out of scope. Reminders use local scheduled notifications instead.
* **Multi‑user households / sharing** — Flow is strictly single‑user per account.
