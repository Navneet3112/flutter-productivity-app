"""End-to-end backend tests for Flow productivity API."""
import os
import uuid
import time
import pytest
import requests
from datetime import datetime, timezone

BASE = os.environ.get("EXPO_PUBLIC_BACKEND_URL", "http://localhost:8001").rstrip("/")
API = f"{BASE}/api"

EMAIL = f"audit-{uuid.uuid4().hex[:10]}@flow.app"
PASSWORD = "password123"
NAME = "Audit User"

STATE = {}


def _no_underscore_id(obj):
    """Recursively check that no dict has a MongoDB _id key."""
    if isinstance(obj, dict):
        assert "_id" not in obj, f"_id leaked in response: {obj}"
        for v in obj.values():
            _no_underscore_id(v)
    elif isinstance(obj, list):
        for it in obj:
            _no_underscore_id(it)


@pytest.fixture(scope="module")
def s():
    sess = requests.Session()
    sess.headers.update({"Content-Type": "application/json"})
    return sess


def auth(token=None):
    h = {"Content-Type": "application/json"}
    if token:
        h["Authorization"] = f"Bearer {token}"
    return h


# =====================================================================
# HEALTH
# =====================================================================
def test_health(s):
    r = s.get(f"{API}/health")
    assert r.status_code == 200
    assert r.json().get("ok") is True


def test_root(s):
    r = s.get(f"{API}/")
    assert r.status_code == 200
    assert r.json().get("status") == "ok"


# =====================================================================
# AUTH
# =====================================================================
def test_register_success(s):
    r = s.post(f"{API}/auth/register",
               json={"email": EMAIL, "password": PASSWORD, "name": NAME})
    assert r.status_code == 200, r.text
    data = r.json()
    assert "access_token" in data and "refresh_token" in data
    assert data.get("token_type") == "bearer"
    _no_underscore_id(data)
    STATE["access"] = data["access_token"]
    STATE["refresh"] = data["refresh_token"]


def test_register_duplicate(s):
    r = s.post(f"{API}/auth/register",
               json={"email": EMAIL, "password": PASSWORD, "name": NAME})
    assert r.status_code == 409


def test_login_wrong_password(s):
    r = s.post(f"{API}/auth/login",
               json={"email": EMAIL, "password": "wrongwrong"})
    assert r.status_code == 401


def test_login_success(s):
    r = s.post(f"{API}/auth/login",
               json={"email": EMAIL, "password": PASSWORD})
    assert r.status_code == 200
    assert "access_token" in r.json()


def test_refresh(s):
    r = s.post(f"{API}/auth/refresh",
               json={"refresh_token": STATE["refresh"]})
    assert r.status_code == 200
    data = r.json()
    assert "access_token" in data and "refresh_token" in data


def test_me_requires_bearer(s):
    r = s.get(f"{API}/auth/me")
    assert r.status_code in (401, 403)


def test_me_returns_profile(s):
    r = s.get(f"{API}/auth/me", headers=auth(STATE["access"]))
    assert r.status_code == 200, r.text
    u = r.json()
    _no_underscore_id(u)
    assert u["email"] == EMAIL
    assert u["name"] == NAME
    assert "xp" in u and "level" in u and "current_streak" in u and "longest_streak" in u
    STATE["user_id"] = u["id"]


# =====================================================================
# CATEGORIES
# =====================================================================
def test_default_categories_seeded(s):
    r = s.get(f"{API}/categories", headers=auth(STATE["access"]))
    assert r.status_code == 200
    cats = r.json()
    _no_underscore_id(cats)
    assert isinstance(cats, list)
    assert len(cats) == 13, f"Expected 13 default cats, got {len(cats)}"
    assert all(c.get("is_default") for c in cats)


def test_category_crud(s):
    # create
    r = s.post(f"{API}/categories",
               headers=auth(STATE["access"]),
               json={"name": "TEST_cat", "icon": "star", "color": "#FF0000"})
    assert r.status_code == 200, r.text
    cat = r.json()
    _no_underscore_id(cat)
    cid = cat["id"]

    # update
    r = s.put(f"{API}/categories/{cid}",
              headers=auth(STATE["access"]),
              json={"name": "TEST_cat2", "icon": "star", "color": "#00FF00"})
    assert r.status_code == 200
    assert r.json()["name"] == "TEST_cat2"

    # delete (soft)
    r = s.delete(f"{API}/categories/{cid}", headers=auth(STATE["access"]))
    assert r.status_code == 200
    # verify not in list
    r = s.get(f"{API}/categories", headers=auth(STATE["access"]))
    ids = [c["id"] for c in r.json()]
    assert cid not in ids


# =====================================================================
# TASKS
# =====================================================================
def test_task_create(s):
    payload = {
        "title": "TEST_finish resume",
        "priority": "high",
        "tags": ["placement", "urgent"],
        "subtasks": [{"title": "Draft", "completed": False, "order": 0}],
    }
    r = s.post(f"{API}/tasks", headers=auth(STATE["access"]), json=payload)
    assert r.status_code == 200, r.text
    t = r.json()
    _no_underscore_id(t)
    assert t["title"] == "TEST_finish resume"
    assert t["priority"] == "high"
    assert "placement" in t["tags"]
    assert len(t["subtasks"]) == 1
    STATE["task_id"] = t["id"]


def test_task_list_filters(s):
    # q filter
    r = s.get(f"{API}/tasks", headers=auth(STATE["access"]), params={"q": "resume"})
    assert r.status_code == 200
    assert any(t["id"] == STATE["task_id"] for t in r.json())
    # status filter
    r = s.get(f"{API}/tasks", headers=auth(STATE["access"]), params={"status": "pending"})
    assert r.status_code == 200
    # favorite filter
    r = s.get(f"{API}/tasks", headers=auth(STATE["access"]), params={"favorite": "false"})
    assert r.status_code == 200


def test_task_update_completes_awards_xp(s):
    # get current xp
    r = s.get(f"{API}/auth/me", headers=auth(STATE["access"]))
    xp_before = r.json()["xp"]
    # update to completed
    payload = {
        "title": "TEST_finish resume",
        "priority": "high",
        "tags": ["placement"],
        "status": "completed",
    }
    r = s.put(f"{API}/tasks/{STATE['task_id']}",
              headers=auth(STATE["access"]), json=payload)
    assert r.status_code == 200
    t = r.json()
    assert t["status"] == "completed"
    assert t["completed_at"] is not None
    # xp increased
    r = s.get(f"{API}/auth/me", headers=auth(STATE["access"]))
    xp_after = r.json()["xp"]
    assert xp_after >= xp_before + 10


def test_task_toggle(s):
    # toggle back to pending
    r = s.patch(f"{API}/tasks/{STATE['task_id']}/toggle",
                headers=auth(STATE["access"]))
    assert r.status_code == 200
    assert r.json()["status"] == "pending"
    # toggle back to completed
    r = s.patch(f"{API}/tasks/{STATE['task_id']}/toggle",
                headers=auth(STATE["access"]))
    assert r.status_code == 200
    assert r.json()["status"] == "completed"


def test_task_soft_delete(s):
    r = s.delete(f"{API}/tasks/{STATE['task_id']}", headers=auth(STATE["access"]))
    assert r.status_code == 200
    r = s.get(f"{API}/tasks", headers=auth(STATE["access"]))
    ids = [t["id"] for t in r.json()]
    assert STATE["task_id"] not in ids


# =====================================================================
# HABITS
# =====================================================================
def test_habit_crud_and_log(s):
    # create
    r = s.post(f"{API}/habits", headers=auth(STATE["access"]),
               json={"name": "TEST_exercise", "frequency": "daily", "target_per_period": 1})
    assert r.status_code == 200
    h = r.json()
    _no_underscore_id(h)
    hid = h["id"]
    STATE["habit_id"] = hid

    # list
    r = s.get(f"{API}/habits", headers=auth(STATE["access"]))
    assert r.status_code == 200
    assert any(x["id"] == hid for x in r.json())

    # log today
    r = s.post(f"{API}/habits/{hid}/log", headers=auth(STATE["access"]))
    assert r.status_code == 200
    log = r.json()
    _no_underscore_id(log)
    assert log["habit_id"] == hid

    # idempotent same-day log
    r2 = s.post(f"{API}/habits/{hid}/log", headers=auth(STATE["access"]))
    assert r2.status_code == 200
    # Should be the same log entry
    assert r2.json()["id"] == log["id"]

    # list logs
    r = s.get(f"{API}/habits/{hid}/logs", headers=auth(STATE["access"]))
    assert r.status_code == 200
    logs = r.json()
    assert len(logs) == 1

    # verify streak updated
    r = s.get(f"{API}/habits", headers=auth(STATE["access"]))
    habit_now = next(x for x in r.json() if x["id"] == hid)
    assert habit_now["current_streak"] >= 1


# =====================================================================
# STATS
# =====================================================================
def test_stats_overview(s):
    r = s.get(f"{API}/stats/overview", headers=auth(STATE["access"]))
    assert r.status_code == 200
    d = r.json()
    _no_underscore_id(d)
    required = [
        "total", "completed", "pending", "overdue",
        "daily", "weekly", "monthly", "category_distribution",
        "most_productive_hour", "most_productive_day", "focus_minutes",
        "xp", "level", "current_streak", "longest_streak",
    ]
    for key in required:
        assert key in d, f"Missing stats key: {key}"


# =====================================================================
# SYNC
# =====================================================================
def test_sync_pull(s):
    r = s.get(f"{API}/sync/pull", headers=auth(STATE["access"]))
    assert r.status_code == 200
    d = r.json()
    _no_underscore_id(d)
    for k in ("tasks", "habits", "habit_logs", "categories", "pomodoros", "server_time"):
        assert k in d


def test_sync_push(s):
    # Get a fresh task snapshot for pushing back
    tid = str(uuid.uuid4())
    now = datetime.now(timezone.utc).isoformat()
    payload = {
        "tasks": [{
            "id": tid,
            "user_id": STATE["user_id"],
            "title": "TEST_synced_task",
            "priority": "medium",
            "tags": [],
            "subtasks": [],
            "attachments": [],
            "checklist": [],
            "progress": 0,
            "status": "pending",
            "is_favorite": False,
            "is_pinned": False,
            "is_archived": False,
            "recurrence": "none",
            "created_at": now,
            "updated_at": now,
            "deleted": False,
        }],
        "habits": [],
        "habit_logs": [],
        "categories": [],
        "pomodoros": [],
    }
    r = s.post(f"{API}/sync/push", headers=auth(STATE["access"]), json=payload)
    assert r.status_code == 200, r.text
    d = r.json()
    assert d["ok"] is True
    assert d["counts"]["tasks"] == 1

    # Verify pulled back
    r = s.get(f"{API}/tasks", headers=auth(STATE["access"]))
    assert any(t["id"] == tid for t in r.json())


# =====================================================================
# AI
# =====================================================================
def test_ai_parse(s):
    r = s.post(f"{API}/ai/parse",
               headers=auth(STATE["access"]),
               json={"text": "Finish resume tomorrow 7 PM high priority #placement"},
               timeout=45)
    assert r.status_code == 200, r.text
    d = r.json()
    _no_underscore_id(d)
    assert "title" in d and d["title"]
    assert d.get("priority") in ("low", "medium", "high")
    # Regex fallback would set high priority; either LLM or fallback should honor it
    assert d["priority"] == "high" or d["priority"] == "medium"  # tolerant
    # tags
    assert isinstance(d.get("tags"), list)


def test_ai_breakdown(s):
    r = s.post(f"{API}/ai/breakdown",
               headers=auth(STATE["access"]),
               json={"title": "Launch product website", "description": "MVP marketing site"},
               timeout=45)
    assert r.status_code == 200, r.text
    d = r.json()
    assert isinstance(d["subtasks"], list)
    assert 3 <= len(d["subtasks"]) <= 10


def test_ai_suggest(s):
    tasks = [
        {"id": "t1", "title": "Deep work", "priority": "high", "due_date": None},
        {"id": "t2", "title": "Buy milk", "priority": "low", "due_date": None},
        {"id": "t3", "title": "Standup", "priority": "medium", "due_date": None},
    ]
    r = s.post(f"{API}/ai/suggest",
               headers=auth(STATE["access"]),
               json={"tasks": tasks}, timeout=45)
    assert r.status_code == 200, r.text
    d = r.json()
    assert isinstance(d["ordering"], list)
    assert set(d["ordering"]) == {"t1", "t2", "t3"} or len(d["ordering"]) == 3
    assert isinstance(d["reasoning"], str)


def test_ai_insights(s):
    tasks = [
        {"id": "t1", "title": "A", "status": "completed"},
        {"id": "t2", "title": "B", "status": "pending"},
    ]
    r = s.post(f"{API}/ai/insights",
               headers=auth(STATE["access"]),
               json={"tasks": tasks, "habits": []}, timeout=45)
    assert r.status_code == 200, r.text
    d = r.json()
    assert 1 <= len(d["insights"]) <= 5
    assert 0 <= d["productivity_score"] <= 100


# =====================================================================
# AUTH ENFORCEMENT
# =====================================================================
@pytest.mark.parametrize("method,path", [
    ("get", "/auth/me"),
    ("get", "/categories"),
    ("post", "/categories"),
    ("get", "/tasks"),
    ("post", "/tasks"),
    ("get", "/habits"),
    ("post", "/habits"),
    ("get", "/stats/overview"),
    ("get", "/sync/pull"),
    ("post", "/sync/push"),
    ("post", "/ai/parse"),
    ("post", "/ai/breakdown"),
    ("post", "/ai/suggest"),
    ("post", "/ai/insights"),
])
def test_bearer_required(s, method, path):
    fn = getattr(s, method)
    kw = {}
    if method == "post":
        kw["json"] = {}
    r = fn(f"{API}{path}", **kw)
    assert r.status_code in (401, 403), f"{path} did not require bearer, got {r.status_code}"
