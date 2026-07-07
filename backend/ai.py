"""Gemini 3 Flash NLP helpers for Flow productivity app.

Uses emergentintegrations.llm.chat with the Emergent universal key.
Falls back to regex parsing when the LLM is unreachable so core
functionality always works offline.
"""
from __future__ import annotations
import json
import os
import re
import uuid
from datetime import datetime, timedelta, timezone
from typing import Any, Dict, List, Optional

from emergentintegrations.llm.chat import LlmChat, UserMessage

MODEL_PROVIDER = "gemini"
MODEL_NAME = "gemini-3-flash-preview"
EMERGENT_KEY = os.environ.get("EMERGENT_LLM_KEY", "")


def _chat(system: str) -> LlmChat:
    return LlmChat(
        api_key=EMERGENT_KEY,
        session_id=f"flow-{uuid.uuid4()}",
        system_message=system,
    ).with_model(MODEL_PROVIDER, MODEL_NAME)


def _extract_json(text: str) -> Optional[Any]:
    """Grab the first {...} or [...] block from an LLM response."""
    if not text:
        return None
    fenced = re.search(r"```(?:json)?\s*(.*?)```", text, re.DOTALL)
    if fenced:
        text = fenced.group(1)
    m = re.search(r"(\{.*\}|\[.*\])", text, re.DOTALL)
    raw = m.group(1) if m else text
    try:
        return json.loads(raw)
    except Exception:
        return None


# ---------- Regex fallback for natural language ----------
_PRIORITY_MAP = {
    "high": "high", "urgent": "high", "asap": "high", "critical": "high", "p1": "high",
    "medium": "medium", "normal": "medium", "med": "medium", "p2": "medium",
    "low": "low", "chill": "low", "later": "low", "p3": "low",
}


def _fallback_parse(text: str, now: Optional[datetime] = None) -> Dict[str, Any]:
    now = now or datetime.now(timezone.utc)
    lower = text.lower()

    priority = "medium"
    for kw, pr in _PRIORITY_MAP.items():
        if re.search(rf"\b{kw}\s*(priority)?\b", lower):
            priority = pr
            break

    tags = re.findall(r"#(\w+)", text)

    due_date = None
    if "today" in lower:
        due_date = now.date()
    elif "tomorrow" in lower or "tmrw" in lower:
        due_date = (now + timedelta(days=1)).date()
    elif "next week" in lower:
        due_date = (now + timedelta(days=7)).date()

    due_time = None
    tm = re.search(r"\b(\d{1,2})(?::(\d{2}))?\s*(am|pm)\b", lower)
    if tm:
        h = int(tm.group(1)) % 12
        if tm.group(3) == "pm":
            h += 12
        m = int(tm.group(2) or 0)
        due_time = f"{h:02d}:{m:02d}"
    else:
        tm2 = re.search(r"\b(\d{1,2}):(\d{2})\b", lower)
        if tm2:
            due_time = f"{int(tm2.group(1)):02d}:{int(tm2.group(2)):02d}"

    # Clean title
    title = text
    for kw in list(_PRIORITY_MAP.keys()) + ["priority", "today", "tomorrow", "tmrw", "next week"]:
        title = re.sub(rf"\b{kw}\b", "", title, flags=re.IGNORECASE)
    title = re.sub(r"#\w+", "", title)
    title = re.sub(r"\b\d{1,2}(:\d{2})?\s*(am|pm)?\b", "", title, flags=re.IGNORECASE)
    title = re.sub(r"\s+", " ", title).strip(" ,.-") or text.strip()

    return {
        "title": title,
        "description": None,
        "due_date": due_date.isoformat() if due_date else None,
        "due_time": due_time,
        "priority": priority,
        "category": None,
        "tags": tags,
        "reminder_at": None,
        "recurrence": "none",
    }


# ---------- LLM-powered ----------
async def parse_nlp(text: str, now: Optional[datetime] = None) -> Dict[str, Any]:
    now = now or datetime.now(timezone.utc)
    if not EMERGENT_KEY:
        return _fallback_parse(text, now)
    system = (
        "You parse a natural language task into JSON with keys: "
        "title, description, due_date (YYYY-MM-DD), due_time (HH:mm 24h), "
        "priority (low|medium|high), category, tags (array of strings without #), "
        "reminder_at (ISO 8601 or null), recurrence (none|daily|weekly|monthly|yearly|weekdays). "
        f"Assume today is {now.date().isoformat()} in UTC. "
        "Return ONLY the JSON object, no prose."
    )
    try:
        chat = _chat(system)
        resp = await chat.send_message(UserMessage(text=text))
        data = _extract_json(resp if isinstance(resp, str) else str(resp))
        if not isinstance(data, dict):
            return _fallback_parse(text, now)
        data.setdefault("priority", "medium")
        data.setdefault("tags", [])
        data.setdefault("recurrence", "none")
        data.setdefault("title", text.strip())
        return data
    except Exception:
        return _fallback_parse(text, now)


async def break_down_task(title: str, description: Optional[str]) -> List[str]:
    if not EMERGENT_KEY:
        return [f"Plan '{title}'", f"Work on '{title}'", f"Review '{title}'"]
    system = (
        "Break a task into 3-7 concrete, actionable subtasks. "
        "Return ONLY a JSON array of short strings."
    )
    prompt = f"Title: {title}\nDescription: {description or ''}"
    try:
        chat = _chat(system)
        resp = await chat.send_message(UserMessage(text=prompt))
        data = _extract_json(resp if isinstance(resp, str) else str(resp))
        if isinstance(data, list):
            return [str(x) for x in data][:10]
    except Exception:
        pass
    return [f"Plan '{title}'", f"Work on '{title}'", f"Review '{title}'"]


async def suggest_priorities(tasks: List[Dict[str, Any]]) -> Dict[str, Any]:
    ids = [t.get("id") for t in tasks if t.get("id")]
    if not EMERGENT_KEY or not tasks:
        return {"ordering": ids, "reasoning": "AI unavailable — kept original order."}
    system = (
        "You are a productivity coach. Given a JSON list of tasks with id, title, "
        "priority and due_date, return JSON: {\"ordering\":[ids in optimal order], "
        "\"reasoning\":\"short explanation\"}. Consider urgency, importance and effort. "
        "Return ONLY JSON."
    )
    try:
        chat = _chat(system)
        resp = await chat.send_message(UserMessage(text=json.dumps(tasks)))
        data = _extract_json(resp if isinstance(resp, str) else str(resp))
        if isinstance(data, dict) and isinstance(data.get("ordering"), list):
            return {
                "ordering": [str(x) for x in data["ordering"]],
                "reasoning": str(data.get("reasoning", "")),
            }
    except Exception:
        pass
    return {"ordering": ids, "reasoning": "AI unavailable — kept original order."}


async def productivity_insights(
    tasks: List[Dict[str, Any]], habits: List[Dict[str, Any]]
) -> Dict[str, Any]:
    if not EMERGENT_KEY:
        completed = sum(1 for t in tasks if t.get("status") == "completed")
        total = max(len(tasks), 1)
        score = int(completed * 100 / total)
        return {
            "insights": [
                f"You've completed {completed} of {total} tasks.",
                "Keep the momentum — small wins compound.",
            ],
            "productivity_score": score,
        }
    system = (
        "You are a productivity coach. Given JSON with recent tasks and habits, "
        "return JSON {\"insights\":[3 short actionable insights], "
        "\"productivity_score\": integer 0-100}. Return ONLY JSON."
    )
    payload = json.dumps({"tasks": tasks[:60], "habits": habits[:20]})
    try:
        chat = _chat(system)
        resp = await chat.send_message(UserMessage(text=payload))
        data = _extract_json(resp if isinstance(resp, str) else str(resp))
        if isinstance(data, dict):
            return {
                "insights": [str(x) for x in data.get("insights", [])][:5],
                "productivity_score": int(data.get("productivity_score", 50)),
            }
    except Exception:
        pass
    return {"insights": ["Focus on your top 3 tasks today."], "productivity_score": 50}
