# Flow — API Documentation

Base URL: `http://<host>:8001/api` (interactive Swagger UI at `/docs`).

All timestamps are UTC ISO‑8601. All IDs are UUID v4 strings (or 16‑char hex for user IDs).

## Conventions

| Convention | Details |
|-----------|--------|
| Auth | `Authorization: Bearer <access_token>` on every route below except the three under **Auth**. |
| Content type | `application/json` on requests + responses |
| Errors | `{ "detail": "human message" }` with an appropriate HTTP status |
| Common statuses | 200 OK · 401 Unauthorized · 403 Forbidden · 404 Not Found · 409 Conflict · 422 Unprocessable Entity · 500 Internal Server Error |

The Dio interceptor in the Flutter client silently refreshes on 401 using the refresh token, then retries the original request. If the refresh also fails, tokens are cleared and the user is redirected to `/login`.

---

## Auth

### `POST /api/auth/register`

Create an account and receive a token pair.

**Body**
```json
{ "email": "you@example.com", "password": "min6chars", "name": "Your Name" }
```

**Response 200**
```json
{ "access_token": "eyJ…", "refresh_token": "eyJ…", "token_type": "bearer" }
```

**Side effect:** seeds 13 default categories for the new user.

**Errors**
* `409 Conflict` — email already registered
* `422` — password shorter than 6 chars / invalid email

---

### `POST /api/auth/login`

Exchange credentials for a token pair.

**Body**
```json
{ "email": "you@example.com", "password": "min6chars" }
```

**Response 200** — same shape as `/register`.

**Errors** `401` — invalid credentials.

---

### `POST /api/auth/refresh`

Get a fresh access token (also rotates the refresh token).

**Body** `{ "refresh_token": "eyJ…" }`

**Response 200** — same shape as `/register`.

**Errors** `401` — refresh token expired or invalid.

---

### `GET /api/auth/me`

Return the current user's profile.

**Auth required.**

**Response 200**
```json
{
  "id": "abc123", "email": "you@example.com", "name": "You",
  "created_at": "2026-02-14T09:11:03Z",
  "xp": 130, "level": 2, "current_streak": 4, "longest_streak": 12
}
```

---

## Categories

### `GET /api/categories`
Return non‑deleted categories owned by the user.

**Response 200**  `Category[]`
```json
{
  "id": "…", "user_id": "…", "name": "DSA", "icon": "code",
  "color": "#14B8C4", "is_default": true,
  "created_at": "…", "updated_at": "…", "deleted": false
}
```

### `POST /api/categories`
**Body** `{ "name": "Investing", "icon": "trending_up", "color": "#4ADE80" }`  →  `201 Category`.

### `PUT /api/categories/{id}`
Same body as POST — full replace of the mutable fields.

### `DELETE /api/categories/{id}`
Soft delete → `{ "ok": true }`. `404` if not owned by the caller.

---

## Tasks

### `GET /api/tasks`

Return non‑deleted tasks for the user, most‑recently updated first.

**Query parameters (all optional)**
| Param | Type | Notes |
|-------|------|------|
| `status` | `pending` / `in_progress` / `completed` / `cancelled` / `archived` | Exact match |
| `category_id` | string | Filter by category |
| `favorite` | bool | |
| `pinned` | bool | |
| `archived` | bool | |
| `q` | string | Fuzzy match across title/description/notes/tags (Mongo regex, case‑insensitive) |
| `limit` | int, ≤2000 | Default 500 |

**Response 200** `Task[]` — see the shape below.

### `POST /api/tasks`
**Body** (all optional except `title`):
```json
{
  "title": "Study DSA",
  "description": "Neetcode roadmap",
  "notes": "*focus on graphs*",
  "category_id": "…",
  "priority": "high",         // low | medium | high
  "tags": ["placement", "leetcode"],
  "due_date": "2026-02-15T00:00:00Z",
  "due_time": "21:00",
  "reminder_at": "2026-02-15T20:45:00Z",
  "recurrence": "daily",      // none | daily | weekly | monthly | yearly | weekdays | custom
  "estimated_minutes": 60,
  "actual_minutes": 0,
  "progress": 0,
  "subtasks": [ { "id": "…", "title": "watch video", "completed": false, "order": 0 } ],
  "checklist": [],
  "attachments": [],
  "status": "pending",
  "is_favorite": false,
  "is_pinned": false,
  "is_archived": false,
  "color_label": "#63F2FF"
}
```

**Response 200** — full `Task` including server‑set `id`, `user_id`, `created_at`, `updated_at`.

### `GET /api/tasks/{id}` → single `Task`, or `404`.

### `PUT /api/tasks/{id}`
Full replace of mutable fields. If the incoming `status == "completed"`, `completed_at` is set to server time and the user is granted **+10 XP** on `users.xp`. If it's changed to a non‑completed status, `completed_at` is cleared.

### `PATCH /api/tasks/{id}/toggle`
Flip `completed ↔ pending` without sending the full payload. Awards +10 XP when marking complete.

### `DELETE /api/tasks/{id}`
Soft delete → `{ "ok": true }`. Deleted tasks are excluded from `/tasks` but preserved for sync conflict resolution.

---

## Habits

### `GET /api/habits` → `Habit[]`
```json
{
  "id": "…", "user_id": "…", "name": "Meditate",
  "icon": "self_improvement", "color": "#4FD1C5",
  "frequency": "daily",         // daily | weekly | monthly
  "target_per_period": 1,
  "reminder_time": "07:30",     // "HH:mm" or null
  "category_id": null,
  "notes": null,
  "current_streak": 3, "longest_streak": 21,
  "updated_at": "…", "deleted": false
}
```

### `POST /api/habits` — create a habit. **Body** matches `HabitIn` above (subset without server fields).

### `PUT /api/habits/{id}` — full replace.

### `DELETE /api/habits/{id}` — soft delete.

### `POST /api/habits/{id}/log?day=YYYY-MM-DD`
Log a completion. **Idempotent** — logging the same habit for the same day twice returns the existing entry. Recomputes `current_streak` and updates `longest_streak`.

**Response 200** `HabitLog`:
```json
{ "id": "…", "habit_id": "…", "user_id": "…", "date": "2026-02-14", "count": 1, "created_at": "…" }
```

### `GET /api/habits/{id}/logs` → `HabitLog[]` newest first.

---

## Pomodoro sessions

### `POST /api/pomodoros`
**Body** `PomodoroSession` (client generates `id`):
```json
{ "id": "…", "task_id": "…", "mode": "25/5", "focus_minutes": 25, "break_minutes": 5, "completed": true, "started_at": "…", "ended_at": "…" }
```

### `GET /api/pomodoros` — history, newest first (last 200).

---

## Sync

### `GET /api/sync/pull?since=<ISO>`

Return everything owned by the user that changed after `since`. If `since` is omitted, returns everything.

**Response 200**
```json
{
  "server_time": "2026-02-14T09:00:00Z",
  "tasks": [...], "habits": [...], "habit_logs": [...],
  "categories": [...], "pomodoros": [...]
}
```

### `POST /api/sync/push`

Send local changes. Each item is upserted by `id`; server keeps the row with the newer `updated_at`. HabitLogs are upserted by `(habit_id, user_id, date)`.

**Body**
```json
{ "tasks": [...], "habits": [...], "habit_logs": [...], "categories": [...], "pomodoros": [...] }
```

**Response 200**
```json
{ "ok": true, "server_time": "…", "counts": { "tasks": 4, "habits": 1, ... } }
```

---

## Statistics

### `GET /api/stats/overview`

**Response 200**
```json
{
  "total": 42, "completed": 27, "pending": 12, "overdue": 3,
  "completion_rate": 64.3,
  "daily": { "2026-02-14": 5, "2026-02-13": 3, ... },
  "weekly": 18, "monthly": 63,
  "category_distribution": { "cat-id-1": 12, "cat-id-2": 7, "none": 3 },
  "most_productive_hour": 9,      // 0-23 or null
  "most_productive_day": "Tue",   // Mon..Sun or null
  "focus_minutes": 275,           // sum of completed pomodoros
  "xp": 320, "level": 4,
  "current_streak": 4, "longest_streak": 21
}
```

---

## AI (Gemini 3 Flash)

All AI endpoints degrade to deterministic responses when `EMERGENT_LLM_KEY` is missing or the Gemini call fails — they never return 500.

### `POST /api/ai/parse`
Natural language → structured task.

**Body** `{ "text": "Finish resume tomorrow 7 PM high priority #placement", "now": "2026-02-14T12:00:00Z" }`

**Response 200**
```json
{
  "title": "Finish resume", "description": null,
  "due_date": "2026-02-15", "due_time": "19:00",
  "priority": "high", "category": null,
  "tags": ["placement"], "reminder_at": null,
  "recurrence": "none"
}
```

### `POST /api/ai/breakdown`
**Body** `{ "title": "Ship Flow to Play Store", "description": "…" }`
**Response 200** `{ "subtasks": ["Generate signed AAB", "Create Play Console listing", …] }` (3–7 items)

### `POST /api/ai/suggest`
Reorder tasks by urgency × importance.

**Body**
```json
{ "tasks": [
  { "id": "t1", "title": "…", "priority": "high", "due_date": "…" },
  { "id": "t2", "title": "…", "priority": "medium", "due_date": null }
] }
```
**Response 200** `{ "ordering": ["t1", "t2"], "reasoning": "short human-readable explanation" }`

### `POST /api/ai/insights`
Produce actionable coaching notes.

**Body** `{ "tasks": [ …recent tasks… ], "habits": [ …recent habits… ] }`
**Response 200** `{ "insights": ["Focus on your top 3 tasks today.", …], "productivity_score": 72 }`

---

## Health & meta

### `GET /api/`  → `{ "app": "Flow Productivity", "status": "ok", "time": "…" }`

### `GET /api/health`
Pings MongoDB and returns `{ "ok": true }` or `500` with the error.

---

## curl quick reference

```bash
BASE=http://localhost:8001/api

# register + capture token
TOKEN=$(curl -s -X POST $BASE/auth/register -H 'Content-Type: application/json' \
  -d '{"email":"me@flow.app","password":"password123","name":"Me"}' \
  | python -c "import sys,json;print(json.load(sys.stdin)['access_token'])")

# create a task
curl -s -X POST $BASE/tasks -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' \
  -d '{"title":"Ship Flow","priority":"high","tags":["ship"]}'

# NLP parse
curl -s -X POST $BASE/ai/parse -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' \
  -d '{"text":"Finish resume tomorrow 7 PM high priority #placement"}'

# stats
curl -s $BASE/stats/overview -H "Authorization: Bearer $TOKEN"
```
