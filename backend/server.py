"""Flow productivity backend — FastAPI + MongoDB + JWT + Gemini 3 Flash."""
from __future__ import annotations
import logging
import os
from datetime import datetime, timezone, date, timedelta
from pathlib import Path
from typing import List, Optional

from fastapi import APIRouter, Depends, FastAPI, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware
from dotenv import load_dotenv
from motor.motor_asyncio import AsyncIOMotorClient

ROOT_DIR = Path(__file__).parent
load_dotenv(ROOT_DIR / ".env")

from models import (  # noqa: E402
    UserRegister, UserLogin, TokenPair, RefreshRequest, UserPublic,
    CategoryIn, Category, TaskIn, Task, HabitIn, Habit, HabitLog,
    PomodoroSession, SyncPushRequest, SyncPullResponse,
    NlpParseRequest, NlpParseResponse, BreakdownRequest, BreakdownResponse,
    SuggestPrioritiesRequest, SuggestPrioritiesResponse,
    InsightsRequest, InsightsResponse,
)
from auth import (  # noqa: E402
    hash_password, verify_password, create_access_token, create_refresh_token,
    decode_token, get_current_user_id,
)
import ai as ai_mod  # noqa: E402

# ---- DB ----
mongo_url = os.environ["MONGO_URL"]
client = AsyncIOMotorClient(mongo_url)
db = client[os.environ["DB_NAME"]]

users = db.users
tasks_col = db.tasks
habits_col = db.habits
habit_logs_col = db.habit_logs
categories_col = db.categories
pomodoros_col = db.pomodoros

app = FastAPI(title="Flow Productivity API", version="1.0.0")
api = APIRouter(prefix="/api")

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s: %(message)s")
log = logging.getLogger("flow")


# ---------- Helpers ----------
def _strip_id(doc: dict) -> dict:
    if doc and "_id" in doc:
        doc.pop("_id", None)
    return doc


DEFAULT_CATEGORIES = [
    ("College", "school", "#63F2FF"),
    ("DSA", "code", "#14B8C4"),
    ("Spring Boot", "leaf", "#4ADE80"),
    ("Backend", "dns", "#4FD1C5"),
    ("Placement", "work", "#FACC15"),
    ("Projects", "rocket_launch", "#F87171"),
    ("Fitness", "fitness_center", "#4ADE80"),
    ("Reading", "menu_book", "#AFC6D5"),
    ("Personal", "person", "#63F2FF"),
    ("Finance", "account_balance_wallet", "#FACC15"),
    ("Shopping", "shopping_cart", "#F87171"),
    ("Health", "favorite", "#4FD1C5"),
    ("Others", "folder", "#AFC6D5"),
]


async def _seed_defaults(user_id: str) -> None:
    existing = await categories_col.count_documents({"user_id": user_id})
    if existing:
        return
    now = datetime.now(timezone.utc)
    docs = [
        Category(user_id=user_id, name=n, icon=i, color=c, is_default=True,
                 created_at=now, updated_at=now).model_dump()
        for n, i, c in DEFAULT_CATEGORIES
    ]
    await categories_col.insert_many(docs)


# =====================================================================
# AUTH
# =====================================================================
@api.post("/auth/register", response_model=TokenPair)
async def register(payload: UserRegister):
    existing = await users.find_one({"email": payload.email.lower()})
    if existing:
        raise HTTPException(status_code=409, detail="Email already registered")
    user_id = os.urandom(8).hex()
    doc = {
        "id": user_id,
        "email": payload.email.lower(),
        "name": payload.name,
        "password_hash": hash_password(payload.password),
        "created_at": datetime.now(timezone.utc),
        "xp": 0, "level": 1, "current_streak": 0, "longest_streak": 0,
    }
    await users.insert_one(doc)
    await _seed_defaults(user_id)
    return TokenPair(access_token=create_access_token(user_id),
                     refresh_token=create_refresh_token(user_id))


@api.post("/auth/login", response_model=TokenPair)
async def login(payload: UserLogin):
    user = await users.find_one({"email": payload.email.lower()}, {"_id": 0})
    if not user or not verify_password(payload.password, user["password_hash"]):
        raise HTTPException(status_code=401, detail="Invalid credentials")
    return TokenPair(access_token=create_access_token(user["id"]),
                     refresh_token=create_refresh_token(user["id"]))


@api.post("/auth/refresh", response_model=TokenPair)
async def refresh(payload: RefreshRequest):
    uid = decode_token(payload.refresh_token, "refresh")
    return TokenPair(access_token=create_access_token(uid),
                     refresh_token=create_refresh_token(uid))


@api.get("/auth/me", response_model=UserPublic)
async def me(user_id: str = Depends(get_current_user_id)):
    u = await users.find_one({"id": user_id}, {"_id": 0, "password_hash": 0})
    if not u:
        raise HTTPException(status_code=404, detail="User not found")
    return UserPublic(**u)


# =====================================================================
# CATEGORIES
# =====================================================================
@api.get("/categories", response_model=List[Category])
async def list_categories(uid: str = Depends(get_current_user_id)):
    docs = await categories_col.find(
        {"user_id": uid, "deleted": False}, {"_id": 0}
    ).to_list(500)
    return [Category(**d) for d in docs]


@api.post("/categories", response_model=Category)
async def create_category(payload: CategoryIn, uid: str = Depends(get_current_user_id)):
    cat = Category(user_id=uid, **payload.model_dump())
    await categories_col.insert_one(cat.model_dump())
    return cat


@api.put("/categories/{cid}", response_model=Category)
async def update_category(cid: str, payload: CategoryIn, uid: str = Depends(get_current_user_id)):
    upd = {**payload.model_dump(), "updated_at": datetime.now(timezone.utc)}
    res = await categories_col.find_one_and_update(
        {"id": cid, "user_id": uid}, {"$set": upd},
        projection={"_id": 0}, return_document=True,
    )
    if not res:
        raise HTTPException(status_code=404, detail="Category not found")
    return Category(**res)


@api.delete("/categories/{cid}")
async def delete_category(cid: str, uid: str = Depends(get_current_user_id)):
    await categories_col.update_one(
        {"id": cid, "user_id": uid},
        {"$set": {"deleted": True, "updated_at": datetime.now(timezone.utc)}},
    )
    return {"ok": True}


# =====================================================================
# TASKS
# =====================================================================
@api.get("/tasks", response_model=List[Task])
async def list_tasks(
    uid: str = Depends(get_current_user_id),
    status: Optional[str] = None,
    category_id: Optional[str] = None,
    favorite: Optional[bool] = None,
    pinned: Optional[bool] = None,
    archived: Optional[bool] = None,
    q: Optional[str] = None,
    limit: int = Query(500, le=2000),
):
    query: dict = {"user_id": uid, "deleted": False}
    if status:
        query["status"] = status
    if category_id:
        query["category_id"] = category_id
    if favorite is not None:
        query["is_favorite"] = favorite
    if pinned is not None:
        query["is_pinned"] = pinned
    if archived is not None:
        query["is_archived"] = archived
    if q:
        query["$or"] = [
            {"title": {"$regex": q, "$options": "i"}},
            {"description": {"$regex": q, "$options": "i"}},
            {"notes": {"$regex": q, "$options": "i"}},
            {"tags": {"$in": [q]}},
        ]
    docs = await tasks_col.find(query, {"_id": 0}).sort("updated_at", -1).to_list(limit)
    return [Task(**d) for d in docs]


@api.post("/tasks", response_model=Task)
async def create_task(payload: TaskIn, uid: str = Depends(get_current_user_id)):
    task = Task(user_id=uid, **payload.model_dump())
    await tasks_col.insert_one(task.model_dump())
    return task


@api.get("/tasks/{tid}", response_model=Task)
async def get_task(tid: str, uid: str = Depends(get_current_user_id)):
    doc = await tasks_col.find_one({"id": tid, "user_id": uid}, {"_id": 0})
    if not doc:
        raise HTTPException(status_code=404, detail="Task not found")
    return Task(**doc)


@api.put("/tasks/{tid}", response_model=Task)
async def update_task(tid: str, payload: TaskIn, uid: str = Depends(get_current_user_id)):
    upd = payload.model_dump()
    upd["updated_at"] = datetime.now(timezone.utc)
    if payload.status == "completed" and payload.progress == 0:
        upd["progress"] = 100
    if payload.status == "completed":
        upd["completed_at"] = datetime.now(timezone.utc)
    else:
        upd["completed_at"] = None
    res = await tasks_col.find_one_and_update(
        {"id": tid, "user_id": uid}, {"$set": upd},
        projection={"_id": 0}, return_document=True,
    )
    if not res:
        raise HTTPException(status_code=404, detail="Task not found")
    # Award XP for completion (once)
    if payload.status == "completed":
        await users.update_one({"id": uid}, {"$inc": {"xp": 10}})
    return Task(**res)


@api.patch("/tasks/{tid}/toggle", response_model=Task)
async def toggle_task(tid: str, uid: str = Depends(get_current_user_id)):
    doc = await tasks_col.find_one({"id": tid, "user_id": uid}, {"_id": 0})
    if not doc:
        raise HTTPException(status_code=404, detail="Task not found")
    now = datetime.now(timezone.utc)
    if doc.get("status") == "completed":
        upd = {"status": "pending", "progress": 0, "completed_at": None, "updated_at": now}
    else:
        upd = {"status": "completed", "progress": 100, "completed_at": now, "updated_at": now}
        await users.update_one({"id": uid}, {"$inc": {"xp": 10}})
    res = await tasks_col.find_one_and_update(
        {"id": tid, "user_id": uid}, {"$set": upd},
        projection={"_id": 0}, return_document=True,
    )
    return Task(**res)


@api.delete("/tasks/{tid}")
async def delete_task(tid: str, uid: str = Depends(get_current_user_id)):
    await tasks_col.update_one(
        {"id": tid, "user_id": uid},
        {"$set": {"deleted": True, "updated_at": datetime.now(timezone.utc)}},
    )
    return {"ok": True}


# =====================================================================
# HABITS
# =====================================================================
@api.get("/habits", response_model=List[Habit])
async def list_habits(uid: str = Depends(get_current_user_id)):
    docs = await habits_col.find({"user_id": uid, "deleted": False}, {"_id": 0}).to_list(500)
    return [Habit(**d) for d in docs]


@api.post("/habits", response_model=Habit)
async def create_habit(payload: HabitIn, uid: str = Depends(get_current_user_id)):
    habit = Habit(user_id=uid, **payload.model_dump())
    await habits_col.insert_one(habit.model_dump())
    return habit


@api.put("/habits/{hid}", response_model=Habit)
async def update_habit(hid: str, payload: HabitIn, uid: str = Depends(get_current_user_id)):
    upd = {**payload.model_dump(), "updated_at": datetime.now(timezone.utc)}
    res = await habits_col.find_one_and_update(
        {"id": hid, "user_id": uid}, {"$set": upd},
        projection={"_id": 0}, return_document=True,
    )
    if not res:
        raise HTTPException(status_code=404, detail="Habit not found")
    return Habit(**res)


@api.delete("/habits/{hid}")
async def delete_habit(hid: str, uid: str = Depends(get_current_user_id)):
    await habits_col.update_one(
        {"id": hid, "user_id": uid},
        {"$set": {"deleted": True, "updated_at": datetime.now(timezone.utc)}},
    )
    return {"ok": True}


@api.post("/habits/{hid}/log", response_model=HabitLog)
async def log_habit(hid: str, day: Optional[str] = None, uid: str = Depends(get_current_user_id)):
    habit = await habits_col.find_one({"id": hid, "user_id": uid}, {"_id": 0})
    if not habit:
        raise HTTPException(status_code=404, detail="Habit not found")
    d = day or date.today().isoformat()
    existing = await habit_logs_col.find_one({"habit_id": hid, "user_id": uid, "date": d}, {"_id": 0})
    if existing:
        return HabitLog(**existing)
    entry = HabitLog(habit_id=hid, user_id=uid, date=d)
    await habit_logs_col.insert_one(entry.model_dump())
    await users.update_one({"id": uid}, {"$inc": {"xp": 5}})
    # Recompute streak (simple version)
    logs = await habit_logs_col.find(
        {"habit_id": hid, "user_id": uid}, {"_id": 0, "date": 1}
    ).sort("date", -1).to_list(400)
    dates = {row["date"] for row in logs}
    streak = 0
    cur = date.today()
    while cur.isoformat() in dates:
        streak += 1
        cur -= timedelta(days=1)
    longest = max(habit.get("longest_streak", 0), streak)
    await habits_col.update_one(
        {"id": hid, "user_id": uid},
        {"$set": {"current_streak": streak, "longest_streak": longest,
                  "updated_at": datetime.now(timezone.utc)}},
    )
    return entry


@api.get("/habits/{hid}/logs", response_model=List[HabitLog])
async def list_habit_logs(hid: str, uid: str = Depends(get_current_user_id)):
    docs = await habit_logs_col.find(
        {"habit_id": hid, "user_id": uid}, {"_id": 0}
    ).sort("date", -1).to_list(500)
    return [HabitLog(**d) for d in docs]


# =====================================================================
# POMODORO
# =====================================================================
@api.post("/pomodoros", response_model=PomodoroSession)
async def create_pomodoro(payload: PomodoroSession, uid: str = Depends(get_current_user_id)):
    payload.user_id = uid
    await pomodoros_col.insert_one(payload.model_dump())
    return payload


@api.get("/pomodoros", response_model=List[PomodoroSession])
async def list_pomodoros(uid: str = Depends(get_current_user_id)):
    docs = await pomodoros_col.find({"user_id": uid}, {"_id": 0}).sort("started_at", -1).to_list(200)
    return [PomodoroSession(**d) for d in docs]


# =====================================================================
# SYNC
# =====================================================================
@api.get("/sync/pull", response_model=SyncPullResponse)
async def sync_pull(uid: str = Depends(get_current_user_id), since: Optional[str] = None):
    q: dict = {"user_id": uid}
    if since:
        try:
            dt = datetime.fromisoformat(since)
            q["updated_at"] = {"$gt": dt}
        except ValueError:
            pass
    t = await tasks_col.find(q, {"_id": 0}).to_list(5000)
    h = await habits_col.find(q, {"_id": 0}).to_list(1000)
    hl_q = {"user_id": uid}
    hl = await habit_logs_col.find(hl_q, {"_id": 0}).to_list(5000)
    c = await categories_col.find(q, {"_id": 0}).to_list(500)
    p = await pomodoros_col.find({"user_id": uid}, {"_id": 0}).to_list(2000)
    return SyncPullResponse(
        server_time=datetime.now(timezone.utc),
        tasks=[Task(**d) for d in t],
        habits=[Habit(**d) for d in h],
        habit_logs=[HabitLog(**d) for d in hl],
        categories=[Category(**d) for d in c],
        pomodoros=[PomodoroSession(**d) for d in p],
    )


@api.post("/sync/push")
async def sync_push(payload: SyncPushRequest, uid: str = Depends(get_current_user_id)):
    async def upsert(col, items):
        n = 0
        for it in items:
            d = it.model_dump()
            d["user_id"] = uid
            existing = await col.find_one({"id": d["id"], "user_id": uid}, {"_id": 0})
            if not existing or (existing.get("updated_at") and d.get("updated_at")
                                and d["updated_at"] > existing["updated_at"]):
                await col.replace_one({"id": d["id"], "user_id": uid}, d, upsert=True)
                n += 1
        return n

    counts = {
        "tasks": await upsert(tasks_col, payload.tasks),
        "habits": await upsert(habits_col, payload.habits),
        "categories": await upsert(categories_col, payload.categories),
        "pomodoros": await upsert(pomodoros_col, payload.pomodoros),
    }
    for hl in payload.habit_logs:
        d = hl.model_dump()
        d["user_id"] = uid
        await habit_logs_col.replace_one(
            {"habit_id": d["habit_id"], "user_id": uid, "date": d["date"]}, d, upsert=True
        )
    counts["habit_logs"] = len(payload.habit_logs)
    return {"ok": True, "counts": counts, "server_time": datetime.now(timezone.utc).isoformat()}


# =====================================================================
# STATS
# =====================================================================
@api.get("/stats/overview")
async def stats_overview(uid: str = Depends(get_current_user_id)):
    now = datetime.now(timezone.utc)
    today = date.today()
    week_start = today - timedelta(days=today.weekday())
    month_start = today.replace(day=1)

    all_tasks = await tasks_col.find(
        {"user_id": uid, "deleted": False}, {"_id": 0}
    ).to_list(5000)

    total = len(all_tasks)
    completed = [t for t in all_tasks if t.get("status") == "completed"]
    pending = [t for t in all_tasks if t.get("status") in ("pending", "in_progress")]
    overdue = [t for t in pending if t.get("due_date") and t["due_date"] < now]

    def _completed_on(day: date) -> int:
        return sum(1 for t in completed
                   if t.get("completed_at") and t["completed_at"].date() == day)

    daily = {(today - timedelta(days=i)).isoformat(): _completed_on(today - timedelta(days=i))
             for i in range(0, 7)}
    weekly = sum(1 for t in completed
                 if t.get("completed_at") and t["completed_at"].date() >= week_start)
    monthly = sum(1 for t in completed
                  if t.get("completed_at") and t["completed_at"].date() >= month_start)

    category_dist: dict = {}
    for t in all_tasks:
        cid = t.get("category_id") or "none"
        category_dist[cid] = category_dist.get(cid, 0) + 1

    hour_counts = [0] * 24
    for t in completed:
        if t.get("completed_at"):
            hour_counts[t["completed_at"].hour] += 1
    most_hour = int(max(range(24), key=lambda h: hour_counts[h])) if any(hour_counts) else None

    weekday_counts = [0] * 7
    for t in completed:
        if t.get("completed_at"):
            weekday_counts[t["completed_at"].weekday()] += 1
    weekday_names = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    most_day = weekday_names[max(range(7), key=lambda i: weekday_counts[i])] \
        if any(weekday_counts) else None

    completion_rate = round(len(completed) * 100 / total, 1) if total else 0.0

    pomos = await pomodoros_col.find({"user_id": uid, "completed": True}, {"_id": 0}).to_list(2000)
    focus_minutes = sum(p.get("focus_minutes", 0) for p in pomos)

    user = await users.find_one({"id": uid}, {"_id": 0, "password_hash": 0}) or {}

    return {
        "total": total,
        "completed": len(completed),
        "pending": len(pending),
        "overdue": len(overdue),
        "completion_rate": completion_rate,
        "daily": daily,
        "weekly": weekly,
        "monthly": monthly,
        "category_distribution": category_dist,
        "most_productive_hour": most_hour,
        "most_productive_day": most_day,
        "focus_minutes": focus_minutes,
        "xp": user.get("xp", 0),
        "level": 1 + user.get("xp", 0) // 100,
        "current_streak": user.get("current_streak", 0),
        "longest_streak": user.get("longest_streak", 0),
    }


# =====================================================================
# AI
# =====================================================================
@api.post("/ai/parse", response_model=NlpParseResponse)
async def ai_parse(payload: NlpParseRequest, uid: str = Depends(get_current_user_id)):
    data = await ai_mod.parse_nlp(payload.text, payload.now)
    return NlpParseResponse(**data)


@api.post("/ai/breakdown", response_model=BreakdownResponse)
async def ai_breakdown(payload: BreakdownRequest, uid: str = Depends(get_current_user_id)):
    subs = await ai_mod.break_down_task(payload.title, payload.description)
    return BreakdownResponse(subtasks=subs)


@api.post("/ai/suggest", response_model=SuggestPrioritiesResponse)
async def ai_suggest(payload: SuggestPrioritiesRequest, uid: str = Depends(get_current_user_id)):
    data = await ai_mod.suggest_priorities(payload.tasks)
    return SuggestPrioritiesResponse(**data)


@api.post("/ai/insights", response_model=InsightsResponse)
async def ai_insights(payload: InsightsRequest, uid: str = Depends(get_current_user_id)):
    data = await ai_mod.productivity_insights(payload.tasks, payload.habits)
    return InsightsResponse(**data)


# =====================================================================
# HEALTH
# =====================================================================
@api.get("/")
async def root():
    return {"app": "Flow Productivity", "status": "ok",
            "time": datetime.now(timezone.utc).isoformat()}


@api.get("/health")
async def health():
    try:
        await db.command("ping")
        return {"ok": True}
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


app.include_router(api)
app.add_middleware(
    CORSMiddleware, allow_origins=["*"], allow_credentials=True,
    allow_methods=["*"], allow_headers=["*"],
)


@app.on_event("shutdown")
async def _shutdown():
    client.close()
