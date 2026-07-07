# Flow — Database Schema

Flow uses **MongoDB** (single database, default name `flow_productivity`). Every collection is scoped by `user_id`. IDs are UUID v4 strings (or 16‑char hex for users). All timestamps are stored as native BSON `Date` objects; the API serialises them as ISO‑8601.

## Design principles

* **Soft delete** on tasks / habits / categories (`deleted: true`) so sync can propagate deletions without losing history.
* **Updated‑at wins** conflict resolution across offline clients.
* Every response projects `{ _id: 0 }` so the internal ObjectId never leaks over HTTP.
* Denormalise `user_id` on every child document (habit_logs, habits, tasks) so `Query({ user_id, ... })` doesn't need joins.

---

## `users`

| Field | Type | Notes |
|-------|------|------|
| `_id` | ObjectId | Mongo default (never returned) |
| `id` | string (16 hex) | Public user id, referenced by every other collection |
| `email` | string, unique | Lower‑cased on write |
| `name` | string | Display name |
| `password_hash` | string | bcrypt hash — never returned by any endpoint |
| `created_at` | datetime | UTC |
| `xp` | int, default 0 | +10 per task completion, +5 per habit log |
| `level` | int, default 1 | Computed as `1 + xp // 100` in `/stats/overview` |
| `current_streak` | int, default 0 | Reserved for future daily‑app‑usage streak |
| `longest_streak` | int, default 0 | Same |

**Indexes**
```js
db.users.createIndex({ email: 1 }, { unique: true })
db.users.createIndex({ id: 1 }, { unique: true })
```

---

## `categories`

| Field | Type | Notes |
|-------|------|------|
| `id` | string | UUID v4 |
| `user_id` | string | fk → `users.id` |
| `name` | string | e.g. "DSA" |
| `icon` | string | Material icon identifier |
| `color` | string | `#RRGGBB` hex |
| `is_default` | bool | True for the 13 seeded categories |
| `created_at` | datetime | |
| `updated_at` | datetime | Bumped on every write |
| `deleted` | bool, default false | Soft delete flag |

**Indexes**
```js
db.categories.createIndex({ user_id: 1, id: 1 }, { unique: true })
db.categories.createIndex({ user_id: 1, deleted: 1 })
```

---

## `tasks`

| Field | Type | Notes |
|-------|------|------|
| `id` | string (UUID v4) | |
| `user_id` | string | fk → `users.id` |
| `title` | string | Required |
| `description` | string \| null | Short summary |
| `notes` | string \| null | Long‑form markdown |
| `category_id` | string \| null | fk → `categories.id` |
| `priority` | enum | `low` / `medium` / `high` |
| `tags` | string[] | Free‑form, no `#` prefix |
| `due_date` | datetime \| null | |
| `due_time` | string \| null | `"HH:mm"` (24h) |
| `reminder_at` | datetime \| null | Scheduled via `flutter_local_notifications` client‑side |
| `recurrence` | enum | `none` / `daily` / `weekly` / `monthly` / `yearly` / `weekdays` / `custom` |
| `recurrence_rule` | string \| null | Reserved for RFC 5545 later |
| `estimated_minutes` | int \| null | |
| `actual_minutes` | int \| null | Populated by Pomodoro |
| `progress` | int 0‑100 | Auto‑set to 100 when status flips to completed |
| `subtasks` | `Subtask[]` | See below |
| `checklist` | `Subtask[]` | Same shape as subtasks; separate list for grocery‑list style |
| `attachments` | `Attachment[]` | image (base64) / file / link / voice — reserved |
| `location` | string \| null | Free text |
| `status` | enum | `pending` / `in_progress` / `completed` / `cancelled` / `archived` |
| `is_favorite`, `is_pinned`, `is_archived` | bool | |
| `color_label` | string \| null | `#RRGGBB` optional visual tag |
| `completed_at` | datetime \| null | Server‑set when status flips to completed |
| `created_at`, `updated_at` | datetime | |
| `deleted` | bool | Soft delete |

**Sub‑document `Subtask`**
```json
{ "id": "uuid", "title": "step 1", "completed": false, "order": 0 }
```

**Sub‑document `Attachment`**
```json
{ "id": "uuid", "kind": "link", "name": "…", "url": "…", "data": null, "mime": null }
```
`data` is a base64 string when `kind ∈ { image, voice }`.

**Indexes**
```js
db.tasks.createIndex({ user_id: 1, id: 1 }, { unique: true })
db.tasks.createIndex({ user_id: 1, updated_at: -1 })
db.tasks.createIndex({ user_id: 1, deleted: 1, status: 1 })
db.tasks.createIndex({ user_id: 1, due_date: 1 })
db.tasks.createIndex({ user_id: 1, tags: 1 })
db.tasks.createIndex({ user_id: 1, category_id: 1 })
```

---

## `habits`

| Field | Type | Notes |
|-------|------|------|
| `id` | string (UUID v4) | |
| `user_id` | string | |
| `name` | string | Required |
| `icon`, `color` | string | Same conventions as categories |
| `frequency` | enum | `daily` / `weekly` / `monthly` |
| `target_per_period` | int | e.g. 3 workouts/week |
| `reminder_time` | string \| null | `"HH:mm"` |
| `category_id` | string \| null | |
| `notes` | string \| null | |
| `current_streak` | int | Server‑recomputed on every `/log` call |
| `longest_streak` | int | Server‑maintained |
| `created_at`, `updated_at` | datetime | |
| `deleted` | bool | Soft delete |

**Indexes**
```js
db.habits.createIndex({ user_id: 1, id: 1 }, { unique: true })
db.habits.createIndex({ user_id: 1, deleted: 1 })
```

---

## `habit_logs`

| Field | Type | Notes |
|-------|------|------|
| `id` | string (UUID v4) | |
| `habit_id` | string | fk → `habits.id` |
| `user_id` | string | denormalised |
| `date` | string | `"YYYY-MM-DD"` local ISO date (client's timezone) |
| `count` | int, default 1 | Reserved for habits with per‑day multiplicity |
| `note` | string \| null | Optional free text |
| `created_at` | datetime | |

**Uniqueness:** one log per `(habit_id, user_id, date)`. Enforced by index + upsert logic in `/sync/push` and `/habits/{id}/log`.

**Indexes**
```js
db.habit_logs.createIndex({ habit_id: 1, user_id: 1, date: 1 }, { unique: true })
db.habit_logs.createIndex({ user_id: 1, date: -1 })
```

---

## `pomodoros`

| Field | Type | Notes |
|-------|------|------|
| `id` | string (UUID v4) | |
| `user_id` | string | |
| `task_id` | string \| null | fk → `tasks.id` when a session is attached to a task |
| `mode` | string | `"25/5"`, `"50/10"`, `"15/3"`, custom |
| `focus_minutes` | int | Total focus time in the session |
| `break_minutes` | int | Total break time |
| `completed` | bool | Was the full timer finished? |
| `started_at` | datetime | |
| `ended_at` | datetime \| null | |

**Indexes**
```js
db.pomodoros.createIndex({ user_id: 1, started_at: -1 })
```

---

## Relationships (ASCII)

```
┌─────────┐        ┌──────────────┐       ┌──────────┐
│  users  │──1─n──▶│  categories  │◀─n───│  tasks   │
│   .id   │        │  .user_id    │       │ .cat_id  │
└─────────┘        └──────────────┘       └──────────┘
      │                                        │
      │                                        │
      ├──1─n──▶┌──────────┐              ┌─────▼─────┐
      │        │  habits  │              │ pomodoros │
      │        │ .user_id │              │  .task_id │
      │        └────┬─────┘              └───────────┘
      │             │
      │             1
      │             │
      │             n
      │        ┌────▼──────┐
      └─n────▶│ habit_logs │
               │ .user_id  │
               │ .habit_id │
               └───────────┘
```

## Data lifecycle

1. **Create** — Flutter writes to Hive immediately (UI updates instantly) then fires `POST /api/tasks|habits|…` in the background.
2. **Update** — same path; `updated_at` is bumped client‑side and again server‑side.
3. **Sync pull** — `since` timestamp fetches every changed row for the user.
4. **Sync push** — server upserts by `id`; the row with the newer `updated_at` wins.
5. **Soft delete** — `deleted: true` propagates through sync; hard deletion is a manual admin task (not exposed by the API).
6. **XP** — mutated only by the backend (`/tasks/{id}/toggle`, PUT completion, `/habits/{id}/log`) via `{ $inc: { xp: +N } }` to avoid double‑award races.

## Data retention

There are no automatic TTL indexes — data lives forever unless the owner deletes it. The `/settings → Export JSON` client feature is the current backup mechanism.
