"""Pydantic models for Flow productivity app."""
from __future__ import annotations
from datetime import datetime, timezone
from typing import List, Optional, Literal, Dict, Any
from pydantic import BaseModel, EmailStr, Field
import uuid


def _uuid() -> str:
    return str(uuid.uuid4())


def _now() -> datetime:
    return datetime.now(timezone.utc)


# ---------- Auth ----------
class UserRegister(BaseModel):
    email: EmailStr
    password: str = Field(min_length=6, max_length=128)
    name: str = Field(min_length=1, max_length=80)


class UserLogin(BaseModel):
    email: EmailStr
    password: str


class TokenPair(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"


class RefreshRequest(BaseModel):
    refresh_token: str


class UserPublic(BaseModel):
    id: str
    email: EmailStr
    name: str
    created_at: datetime
    xp: int = 0
    level: int = 1
    current_streak: int = 0
    longest_streak: int = 0


# ---------- Category ----------
class CategoryIn(BaseModel):
    name: str
    icon: str = "folder"           # material icon name
    color: str = "#14B8C4"


class Category(CategoryIn):
    id: str = Field(default_factory=_uuid)
    user_id: str
    is_default: bool = False
    created_at: datetime = Field(default_factory=_now)
    updated_at: datetime = Field(default_factory=_now)
    deleted: bool = False


# ---------- Task ----------
Priority = Literal["low", "medium", "high"]
Status = Literal["pending", "in_progress", "completed", "cancelled", "archived"]
Recurrence = Literal["none", "daily", "weekly", "monthly", "yearly", "weekdays", "custom"]


class Subtask(BaseModel):
    id: str = Field(default_factory=_uuid)
    title: str
    completed: bool = False
    order: int = 0


class Attachment(BaseModel):
    id: str = Field(default_factory=_uuid)
    kind: Literal["image", "file", "link", "voice"] = "link"
    name: str
    data: Optional[str] = None      # base64 for images/audio
    url: Optional[str] = None       # for links
    mime: Optional[str] = None


class TaskIn(BaseModel):
    title: str
    description: Optional[str] = None
    notes: Optional[str] = None                 # rich text (markdown)
    category_id: Optional[str] = None
    priority: Priority = "medium"
    tags: List[str] = Field(default_factory=list)
    due_date: Optional[datetime] = None
    due_time: Optional[str] = None              # "HH:mm"
    reminder_at: Optional[datetime] = None
    recurrence: Recurrence = "none"
    recurrence_rule: Optional[str] = None
    estimated_minutes: Optional[int] = None
    actual_minutes: Optional[int] = None
    progress: int = 0                           # 0-100
    subtasks: List[Subtask] = Field(default_factory=list)
    attachments: List[Attachment] = Field(default_factory=list)
    checklist: List[Subtask] = Field(default_factory=list)
    location: Optional[str] = None
    status: Status = "pending"
    is_favorite: bool = False
    is_pinned: bool = False
    is_archived: bool = False
    color_label: Optional[str] = None


class Task(TaskIn):
    id: str = Field(default_factory=_uuid)
    user_id: str
    completed_at: Optional[datetime] = None
    created_at: datetime = Field(default_factory=_now)
    updated_at: datetime = Field(default_factory=_now)
    deleted: bool = False


# ---------- Habit ----------
HabitFrequency = Literal["daily", "weekly", "monthly"]


class HabitIn(BaseModel):
    name: str
    icon: str = "check_circle"
    color: str = "#4FD1C5"
    frequency: HabitFrequency = "daily"
    target_per_period: int = 1
    reminder_time: Optional[str] = None         # "HH:mm"
    category_id: Optional[str] = None
    notes: Optional[str] = None


class Habit(HabitIn):
    id: str = Field(default_factory=_uuid)
    user_id: str
    current_streak: int = 0
    longest_streak: int = 0
    created_at: datetime = Field(default_factory=_now)
    updated_at: datetime = Field(default_factory=_now)
    deleted: bool = False


class HabitLog(BaseModel):
    id: str = Field(default_factory=_uuid)
    habit_id: str
    user_id: str
    date: str                                    # "YYYY-MM-DD"
    count: int = 1
    note: Optional[str] = None
    created_at: datetime = Field(default_factory=_now)


# ---------- Pomodoro ----------
class PomodoroSession(BaseModel):
    id: str = Field(default_factory=_uuid)
    user_id: str
    task_id: Optional[str] = None
    mode: str = "25/5"
    focus_minutes: int
    break_minutes: int
    completed: bool = False
    started_at: datetime = Field(default_factory=_now)
    ended_at: Optional[datetime] = None


# ---------- Sync ----------
class SyncPushRequest(BaseModel):
    tasks: List[Task] = Field(default_factory=list)
    habits: List[Habit] = Field(default_factory=list)
    habit_logs: List[HabitLog] = Field(default_factory=list)
    categories: List[Category] = Field(default_factory=list)
    pomodoros: List[PomodoroSession] = Field(default_factory=list)


class SyncPullResponse(BaseModel):
    server_time: datetime
    tasks: List[Task]
    habits: List[Habit]
    habit_logs: List[HabitLog]
    categories: List[Category]
    pomodoros: List[PomodoroSession]


# ---------- AI ----------
class NlpParseRequest(BaseModel):
    text: str
    now: Optional[datetime] = None


class NlpParseResponse(BaseModel):
    title: str
    description: Optional[str] = None
    due_date: Optional[str] = None       # "YYYY-MM-DD"
    due_time: Optional[str] = None       # "HH:mm"
    priority: Priority = "medium"
    category: Optional[str] = None
    tags: List[str] = Field(default_factory=list)
    reminder_at: Optional[str] = None    # ISO
    recurrence: Recurrence = "none"


class BreakdownRequest(BaseModel):
    title: str
    description: Optional[str] = None


class BreakdownResponse(BaseModel):
    subtasks: List[str]


class SuggestPrioritiesRequest(BaseModel):
    tasks: List[Dict[str, Any]]


class SuggestPrioritiesResponse(BaseModel):
    ordering: List[str]                  # ordered list of task ids
    reasoning: str


class InsightsRequest(BaseModel):
    tasks: List[Dict[str, Any]]
    habits: List[Dict[str, Any]] = []


class InsightsResponse(BaseModel):
    insights: List[str]
    productivity_score: int              # 0-100
