# Local dashboard for Claude, ChatGPT, and Gemini. Grok only reviews their thinking.
# Serves the Arena-style workspace and runs the CLIs against this folder.

from __future__ import annotations

import base64
import ctypes
import hashlib
import json
import os
import queue
import re
import shutil
import socket
import subprocess
import sys
import threading
import time
import traceback
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import unquote, urlparse

ROOT = Path(__file__).resolve().parent.parent
STATIC = Path(__file__).resolve().parent / "static"
LOGS = ROOT / "logs"
GITHUB_FILE = ROOT / "github.txt"
MCP_FILE = ROOT / ".mcp.json"
HISTORY_INDEX = LOGS / "history.json"
PROBLEMS = ROOT / "problems"

CREATE_NO_WINDOW = getattr(subprocess, "CREATE_NO_WINDOW", 0)
CREATE_NEW_CONSOLE = getattr(subprocess, "CREATE_NEW_CONSOLE", 0)

BUILDERS = ("claude", "gpt", "gemini")
AGENTS = (*BUILDERS, "grok")
LIMITS = {"claude": 200_000, "gpt": 272_000, "gemini": 1_000_000, "grok": 200_000}
LABELS = {"claude": "Claude", "gpt": "ChatGPT", "gemini": "Gemini", "grok": "Grok"}
MODES = {
    "all": list(BUILDERS),
    "claude": ["claude"],
    "gpt": ["gpt"],
    "gemini": ["gemini"],
}
HINTS = {
    "claude": "Install Claude Code, then press Check again.",
    "gpt": "Install Codex, then press Check again.",
    "gemini": "Install the Antigravity CLI: in PowerShell run irm https://antigravity.google/cli/install.ps1 | iex, then press Check again.",
    "grok": "Install the Grok Build agent CLI, then press Check again.",
}
GROK_MODEL = "grok-4.7-high"
MAX_FIXES = 3
ANSI = re.compile(r"\x1b\[[0-9;?]*[ -/]*[@-~]")
VERSION_RE = re.compile(r"^\d{4}\.\d{1,2}\.\d{1,2}(?:-\d{2}-\d{2}-\d{2})?-[a-f0-9]+$")

LOCK = threading.Lock()
RUN_LOCK = threading.Lock()
CANCEL = threading.Event()
LOGIN_QUEUE: queue.Queue[str] = queue.Queue()
PENDING_LOGINS: set[str] = set()
CURRENT = {"proc": None}
ROJO_LOCK = threading.Lock()
ROJO = {"proc": None, "attempts": 0, "last_try": 0.0, "last_seen": 0.0, "log": None, "stopped": False}
STATE = {
    "phase": "checking",
    "banner": "Checking this PC",
    "agents": {},
    "git": {"installed": False, "ready": False, "name": "", "email": ""},
    "github": "",
    "studio": 0,
    "rojo": {"open": False, "connected": False, "installed": False, "error": "", "note": "", "stopped": False},
}


def now_iso() -> str:
    return time.strftime("%Y-%m-%dT%H:%M:%S")


def dash_port(name: str) -> int:
    total = 0
    for ch in name:
        total = (total * 33 + ord(ch)) % 240
    return 39300 + total


def rojo_port(name: str) -> int:
    total = 0
    for ch in name:
        total = (total * 31 + ord(ch)) % 180
    return 34880 + total


def port_open(number: int) -> bool:
    try:
        with socket.create_connection(("127.0.0.1", number), 0.3):
            return True
    except OSError:
        return False


def strip_ansi(text: str) -> str:
    return ANSI.sub("", text)


def cmd_quote(arg: str) -> str:
    return '"' + arg.replace('"', '""') + '"'


def which(name: str) -> str | None:
    found = shutil.which(name)
    if not found:
        return None
    if re.search(r"\\WindowsApps\\(python3?|py)\.exe$", found, re.I):
        return None
    return found if Path(found).is_file() else None


def first_existing(candidates: list[str | None]) -> str | None:
    for candidate in candidates:
        if candidate and Path(candidate).is_file():
            return str(Path(candidate))
    return None


def search_named(roots: list[Path], name: str, depth: int = 4) -> str | None:
    for root in roots:
        if not root.is_dir():
            continue
        for dirpath, dirnames, filenames in os.walk(root):
            rel = Path(dirpath).relative_to(root)
            if len(rel.parts) >= depth:
                dirnames.clear()
            if name in filenames:
                return str(Path(dirpath) / name)
    return None


def find_claude() -> str | None:
    local = os.environ.get("LOCALAPPDATA", "")
    home = os.environ.get("USERPROFILE", "")
    direct = first_existing([
        str(Path(local) / "Microsoft" / "WinGet" / "Links" / "claude.exe"),
        str(Path(home) / ".local" / "bin" / "claude.exe"),
        which("claude"),
    ])
    if direct:
        return direct
    return search_named([
        Path(local) / "Microsoft" / "WinGet" / "Packages",
        Path(local) / "Programs",
        Path(home) / ".local",
    ], "claude.exe")


def find_codex() -> str | None:
    direct = which("codex")
    if direct:
        return direct
    toml_path = Path(os.environ.get("USERPROFILE", "")) / ".codex" / "config.toml"
    if toml_path.is_file():
        text = toml_path.read_text(encoding="utf-8", errors="replace")
        match = re.search(r"""CODEX_CLI_PATH\s*=\s*['"]([^'"]+)['"]""", text)
        if match and Path(match.group(1)).is_file():
            return match.group(1)
    windows_apps = Path(os.environ.get("ProgramFiles", r"C:\Program Files")) / "WindowsApps"
    if windows_apps.is_dir():
        try:
            installs = sorted(windows_apps.glob("OpenAI.Codex*"), key=lambda p: p.name, reverse=True)
        except OSError:
            installs = []
        for install in installs:
            exe = install / "app" / "resources" / "codex.exe"
            if exe.is_file():
                return str(exe)
    local = os.environ.get("LOCALAPPDATA", "")
    home = os.environ.get("USERPROFILE", "")
    return search_named([
        Path(local) / "Programs",
        Path(local) / "OpenAI",
        Path(home) / ".codex",
    ], "codex.exe")


def version_key(name: str) -> tuple[int, int, int, int, int, int]:
    match = re.match(r"^(\d{4})\.(\d{1,2})\.(\d{1,2})(?:-(\d{2})-(\d{2})-(\d{2}))?", name)
    if not match:
        return (0, 0, 0, 0, 0, 0)
    parts = [int(part or 0) for part in match.groups(default="0")]
    return tuple(parts)  # type: ignore[return-value]


def find_grok() -> list[str] | None:
    local = Path(os.environ.get("LOCALAPPDATA", "")) / "cursor-agent"
    versions = local / "versions"
    if versions.is_dir():
        names = [path.name for path in versions.iterdir() if path.is_dir() and VERSION_RE.match(path.name)]
        names.sort(key=version_key, reverse=True)
        for name in names:
            node = versions / name / "node.exe"
            script = versions / name / "index.js"
            if node.is_file() and script.is_file():
                return [str(node), str(script)]
    cmd = first_existing([
        str(local / "agent.cmd"),
        str(local / "cursor-agent.cmd"),
        which("agent"),
        which("cursor-agent"),
    ])
    if cmd and not cmd.lower().endswith("\\cursor.exe"):
        return [cmd]
    return None


def find_antigravity() -> str | None:
    return first_existing([
        str(Path(os.environ.get("LOCALAPPDATA", "")) / "agy" / "bin" / "agy.exe"),
        which("agy"),
    ])


def find_git() -> str | None:
    direct = which("git")
    if direct:
        return direct
    return first_existing([
        str(Path(os.environ.get("ProgramFiles", "")) / "Git" / "cmd" / "git.exe"),
        str(Path(os.environ.get("ProgramFiles(x86)", "")) / "Git" / "cmd" / "git.exe"),
    ])


def find_rojo() -> str | None:
    direct = which("rojo")
    if direct:
        return direct
    home = Path(os.environ.get("USERPROFILE", ""))
    local = os.environ.get("LOCALAPPDATA", "")
    found = first_existing([
        str(home / ".aftman" / "bin" / "rojo.exe"),
        str(Path(local) / "Microsoft" / "WinGet" / "Links" / "rojo.exe"),
    ])
    if found:
        return found
    return search_named([
        home / ".aftman",
        Path(local) / "Microsoft" / "WinGet" / "Packages",
        Path(os.environ.get("ProgramFiles", "")) / "Rojo",
    ], "rojo.exe")


def find_studio_exe() -> str | None:
    versions = Path(os.environ.get("LOCALAPPDATA", "")) / "Roblox" / "Versions"
    if not versions.is_dir():
        return None
    found = list(versions.rglob("RobloxStudioBeta.exe"))
    if not found:
        return None
    found.sort(key=lambda path: path.stat().st_mtime, reverse=True)
    return str(found[0])


def studio_count() -> int:
    total = 0
    for image in ("RobloxStudioBeta.exe", "RobloxStudio.exe"):
        try:
            result = subprocess.run(
                ["tasklist", "/FI", f"IMAGENAME eq {image}", "/NH"],
                capture_output=True, text=True, errors="replace",
                creationflags=CREATE_NO_WINDOW, timeout=8,
            )
        except (OSError, subprocess.TimeoutExpired):
            continue
        for line in result.stdout.splitlines():
            if image.lower() in line.lower() and "no tasks" not in line.lower():
                total += 1
    return total


def pid_alive(pid: int) -> bool:
    if pid <= 0:
        return False
    try:
        result = subprocess.run(
            ["tasklist", "/FI", f"PID eq {pid}", "/NH"],
            capture_output=True, text=True, errors="replace",
            creationflags=CREATE_NO_WINDOW, timeout=8,
        )
    except (OSError, subprocess.TimeoutExpired):
        return False
    return str(pid) in result.stdout and "no tasks" not in result.stdout.lower()


def kill_proc(proc: subprocess.Popen | None) -> None:
    if proc is None or proc.poll() is not None:
        return
    subprocess.run(
        ["taskkill", "/F", "/T", "/PID", str(proc.pid)],
        capture_output=True, creationflags=CREATE_NO_WINDOW,
    )


def popen_tool(argv: list[str], **kwargs) -> subprocess.Popen:
    kwargs.setdefault("cwd", str(ROOT))
    exe = argv[0]
    if exe.lower().endswith((".cmd", ".bat")):
        quoted = " ".join(cmd_quote(part) for part in argv)
        comspec = os.environ.get("COMSPEC", "cmd.exe")
        line = f'"{comspec}" /s /c "{quoted}"'
        return subprocess.Popen(line, **kwargs)
    return subprocess.Popen(argv, **kwargs)


def run_tool(argv: list[str], timeout: int = 25) -> tuple[int, str]:
    env = os.environ.copy()
    env["NO_COLOR"] = "1"
    try:
        proc = popen_tool(
            argv,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            stdin=subprocess.DEVNULL,
            creationflags=CREATE_NO_WINDOW,
            env=env,
        )
        out, _ = proc.communicate(timeout=timeout)
    except subprocess.TimeoutExpired:
        kill_proc(proc)
        return 1, "Status check timed out."
    except OSError as exc:
        return 1, str(exc)
    return proc.returncode, out.decode("utf-8", "replace")


def blank_agent(agent: str) -> dict:
    return {
        "id": agent,
        "label": LABELS[agent],
        "role": "Flags issues" if agent == "grok" else "Builds the whole request",
        "installed": False,
        "signedIn": False,
        "unknown": False,
        "login": "idle",
        "account": "",
        "detail": "Checking this PC",
        "program": "",
        "hint": HINTS[agent],
        "limit": LIMITS[agent],
        "plan": "",
        "models": [],
        "defaultModel": "",
        "quota": {"windows": [], "note": ""},
    }


QUOTA = {"agents": {}}


def iso_reset(value) -> str:
    if value is None or value == "":
        return ""
    if isinstance(value, str):
        return value
    try:
        number = float(value)
    except (TypeError, ValueError):
        return ""
    if number > 10_000_000_000:
        number /= 1000
    try:
        return time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(number))
    except (OverflowError, OSError, ValueError):
        return ""


def window_name(seconds: int) -> str:
    if 15_000 <= seconds <= 21_600:
        return "5h"
    if 80_000 <= seconds <= 90_000:
        return "Day"
    if 500_000 <= seconds <= 700_000:
        return "Week"
    if seconds <= 0:
        return "Limit"
    return f"{max(1, round(seconds / 3600))}h"


def percent_left(used) -> int | None:
    if not isinstance(used, (int, float)):
        return None
    number = float(used)
    if 0 < number < 1:
        number *= 100
    return max(0, min(100, round(100 - number)))


def read_json_url(url: str, headers: dict) -> dict | None:
    request = urllib.request.Request(url, headers=headers)
    try:
        with urllib.request.urlopen(request, timeout=20) as response:
            data = json.loads(response.read().decode("utf-8", "replace"))
    except (OSError, json.JSONDecodeError, ValueError):
        return None
    return data if isinstance(data, dict) else None


def claude_quota() -> dict:
    path = Path(os.environ.get("USERPROFILE", "")) / ".claude" / ".credentials.json"
    try:
        cred = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return {"windows": [], "note": ""}
    token = str((cred.get("claudeAiOauth") or {}).get("accessToken") or "")
    if not token:
        return {"windows": [], "note": ""}
    data = read_json_url("https://api.anthropic.com/api/oauth/usage", {
        "Authorization": "Bearer " + token,
        "anthropic-beta": "oauth-2025-04-20",
        "Accept": "application/json",
        "User-Agent": "claude-code",
    })
    if not data:
        return {"windows": [], "note": "Could not read Claude's limit. Sign in again if this stays empty."}
    named = (("five_hour", "5h"), ("seven_day", "Week"))
    windows = []
    for key, label in named:
        block = data.get(key)
        if not isinstance(block, dict):
            continue
        left = percent_left(block.get("utilization"))
        if left is None:
            continue
        windows.append({"label": label, "left": left, "resets": iso_reset(block.get("resets_at"))})
    extra = data.get("extra_usage") if isinstance(data.get("extra_usage"), dict) else {}
    for key, label in (("daily", "Day"), ("weekly", "Week extra")):
        block = extra.get(key)
        if not isinstance(block, dict):
            continue
        left = percent_left(block.get("utilization"))
        if left is None:
            continue
        windows.append({"label": label, "left": left, "resets": iso_reset(block.get("resets_at"))})
    return {"windows": windows, "note": ""}


def gpt_quota() -> dict:
    path = Path(os.environ.get("USERPROFILE", "")) / ".codex" / "auth.json"
    try:
        auth = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return {"windows": [], "note": ""}
    tokens = auth.get("tokens") if isinstance(auth.get("tokens"), dict) else {}
    access = str(tokens.get("access_token") or "")
    account = str(tokens.get("account_id") or "")
    if not access:
        return {"windows": [], "note": ""}
    headers = {
        "Authorization": "Bearer " + access,
        "Accept": "application/json",
        "User-Agent": "codex-cli",
    }
    if account:
        headers["Chatgpt-Account-Id"] = account
    data = read_json_url("https://chatgpt.com/backend-api/wham/usage", headers)
    if not data:
        return {"windows": [], "note": "Could not read ChatGPT's limit. Sign in again if this stays empty."}
    rate = data.get("rate_limit") if isinstance(data.get("rate_limit"), dict) else {}
    windows = []
    for key in ("primary_window", "secondary_window"):
        block = rate.get(key)
        if not isinstance(block, dict):
            continue
        left = percent_left(block.get("used_percent"))
        if left is None:
            continue
        windows.append({
            "label": window_name(int(block.get("limit_window_seconds") or 0)),
            "left": left,
            "resets": iso_reset(block.get("reset_at")),
        })
    extra = data.get("additional_rate_limits")
    blocks = extra if isinstance(extra, list) else []
    if isinstance(extra, dict):
        blocks = list(extra.values())
    for block in blocks:
        if not isinstance(block, dict):
            continue
        left = percent_left(block.get("used_percent"))
        if left is None:
            continue
        label = str(block.get("name") or block.get("label") or window_name(int(block.get("limit_window_seconds") or 0)))
        windows.append({"label": label[:24], "left": left, "resets": iso_reset(block.get("reset_at"))})
    return {"windows": windows, "note": ""}


def gemini_quota() -> dict:
    exe = find_antigravity()
    if not exe:
        return {"windows": [], "note": ""}
    code, raw = run_tool([exe, "usage"], timeout=40)
    if code != 0 and "Limit" not in raw:
        return {"windows": [], "note": "Could not read Gemini's limit."}
    windows = []
    for line in strip_ansi(raw).splitlines():
        parts = [part.strip() for part in line.split("\t") if part.strip()]
        if len(parts) < 3 or "limit" not in parts[1].lower():
            continue
        title = parts[1].lower()
        if "five hour" in title or "5 hour" in title or "5h" in title:
            label = "5h"
        elif "week" in title:
            label = "Week"
        elif "day" in title:
            label = "Day"
        else:
            label = parts[1].replace("Limit Remaining", "").replace("limit remaining", "").strip() or "Limit"
        match = re.search(r"(\d+(?:\.\d+)?)\s*%", parts[2])
        if not match:
            continue
        left = max(0, min(100, round(float(match.group(1)))))
        resets = parts[3] if len(parts) > 3 else ""
        windows.append({"label": label, "left": left, "resets": iso_reset(resets)})
    return {"windows": windows, "note": "" if windows else "Could not read Gemini's limit."}


def grok_quota() -> dict:
    path = Path(os.environ.get("APPDATA", "")) / "Cursor" / "User" / "globalStorage" / "state.vscdb"
    plan = ""
    if path.is_file():
        try:
            import sqlite3
            con = sqlite3.connect(f"file:{path.as_posix()}?mode=ro", uri=True)
            row = con.execute(
                "select value from ItemTable where key = ?",
                ("cursorAuth/stripeMembershipType",),
            ).fetchone()
            con.close()
            if row and isinstance(row[0], str) and len(row[0]) < 40:
                plan = row[0]
        except (OSError, Exception):
            plan = ""
    note = "The Grok app does not report a 5-hour or weekly limit."
    if plan:
        note = plan[:1].upper() + plan[1:] + " plan. " + note
    return {"windows": [], "note": note}


QUOTA_READERS = {
    "claude": claude_quota,
    "gpt": gpt_quota,
    "gemini": gemini_quota,
    "grok": grok_quota,
}


def refresh_quotas() -> None:
    found: dict[str, dict] = {}

    def collect(agent: str) -> None:
        try:
            found[agent] = QUOTA_READERS[agent]()
        except Exception:
            found[agent] = {"windows": [], "note": "Could not read this limit."}

    threads = [threading.Thread(target=collect, args=(agent,), daemon=True) for agent in AGENTS]
    for thread in threads:
        thread.start()
    for thread in threads:
        thread.join(50)
    with LOCK:
        QUOTA["agents"] = found


def quota_loop() -> None:
    while True:
        refresh_quotas()
        time.sleep(180)


def version_tuple(text: str) -> tuple[int, ...]:
    return tuple(int(part) for part in re.findall(r"\d+", text))


def claude_models(plan: str) -> list[dict]:
    path = Path(os.environ.get("USERPROFILE", "")) / ".claude.json"
    data: dict = {}
    if path.is_file():
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError):
            data = {}
    names = set((data.get("additionalModelCostsCache") or {}).keys())
    models = [{"id": "default", "label": "Default for your plan", "limit": 200_000}]
    if plan in ("", "free", "none"):
        return models
    for family in ("opus", "sonnet", "haiku"):
        versions = [
            name for name in names
            if re.fullmatch(rf"claude-{family}-\d+(?:-\d)?", name)
        ]
        label = family.capitalize()
        if versions:
            best = max(versions, key=version_tuple)
            label += " " + ".".join(str(part) for part in version_tuple(best))
        models.append({"id": family, "label": label, "limit": 200_000})
    for option in data.get("additionalModelOptionsCache") or []:
        if not isinstance(option, dict) or not option.get("value"):
            continue
        value = str(option["value"])
        description = str(option.get("description") or "")
        label = description.split("·")[0].strip() or str(option.get("label") or value)
        limit = 1_000_000 if "[1m]" in value else 200_000
        models.append({"id": value, "label": label, "limit": limit})
    return models


def codex_plan() -> str:
    path = Path(os.environ.get("USERPROFILE", "")) / ".codex" / "auth.json"
    try:
        auth = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return ""
    if auth.get("auth_mode") == "apikey" or (auth.get("OPENAI_API_KEY") and not auth.get("tokens")):
        return "api key"
    token = (auth.get("tokens") or {}).get("id_token") or ""
    if isinstance(token, dict):
        token = token.get("raw_jwt", "")
    if not isinstance(token, str) or token.count(".") < 2:
        return ""
    part = token.split(".")[1]
    part += "=" * (-len(part) % 4)
    try:
        claims = json.loads(base64.urlsafe_b64decode(part))
    except (ValueError, json.JSONDecodeError):
        return ""
    return str((claims.get("https://api.openai.com/auth") or {}).get("chatgpt_plan_type") or "")


def codex_models() -> tuple[list[dict], str]:
    home = Path(os.environ.get("USERPROFILE", "")) / ".codex"
    default = ""
    config = home / "config.toml"
    if config.is_file():
        match = re.search(r'^model\s*=\s*"([^"]+)"', config.read_text(encoding="utf-8", errors="replace"), re.M)
        if match:
            default = match.group(1)
    models: list[dict] = []
    try:
        cache = json.loads((home / "models_cache.json").read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        cache = {}
    entries = cache.get("models") if isinstance(cache, dict) else cache
    for entry in sorted(entries or [], key=lambda item: item.get("priority") or 999):
        if not isinstance(entry, dict) or entry.get("visibility") != "list" or not entry.get("slug"):
            continue
        models.append({
            "id": str(entry["slug"]),
            "label": str(entry.get("display_name") or entry["slug"]),
            "limit": int(entry.get("context_window") or LIMITS["gpt"]),
        })
    if not models:
        models.append({"id": default or "gpt-6.3-astra", "label": default or "gpt-6.3-astra", "limit": LIMITS["gpt"]})
    if default not in [model["id"] for model in models]:
        default = models[0]["id"]
    return models, default


def model_limit(agent: str, model: str) -> int:
    with LOCK:
        models = STATE["agents"].get(agent, {}).get("models") or []
    for entry in models:
        if entry["id"] == model:
            return int(entry.get("limit") or LIMITS[agent])
    return LIMITS[agent]


def pick_model(agent: str, wanted: str) -> str:
    with LOCK:
        info = STATE["agents"].get(agent, {})
        ids = [entry["id"] for entry in info.get("models") or []]
        default = info.get("defaultModel") or (ids[0] if ids else "")
    return wanted if wanted in ids else default


def probe_claude() -> dict:
    info = blank_agent("claude")
    exe = find_claude()
    if not exe:
        info["detail"] = "Not on this PC"
        return info
    info["installed"] = True
    info["program"] = Path(exe).name
    code, raw = run_tool([exe, "auth", "status"])
    if "timed out" in raw.lower():
        info["unknown"] = True
        info["detail"] = "Could not check sign-in"
        return info
    signed = re.search(r'"loggedIn"\s*:\s*true', raw) is not None
    info["signedIn"] = signed
    email = ""
    plan = ""
    try:
        parsed = json.loads(raw)
        email = str(parsed.get("email") or "")
        plan = str(parsed.get("subscriptionType") or parsed.get("planTier") or "")
        if not plan and parsed.get("authMethod") in ("api_key", "console"):
            plan = "api key"
    except json.JSONDecodeError:
        email = ""
    info["account"] = email
    info["plan"] = plan
    info["detail"] = email or "Signed in" if signed else "Installed, signed out"
    info["argv"] = [exe]
    if signed:
        info["models"] = claude_models(plan)
        info["defaultModel"] = "default"
    return info


def probe_grok() -> dict:
    info = blank_agent("grok")
    argv = find_grok()
    if not argv:
        info["detail"] = "Not on this PC"
        return info
    info["installed"] = True
    info["program"] = "agent"
    info["argv"] = argv
    code, raw = run_tool([*argv, "status"])
    if "timed out" in raw.lower():
        info["unknown"] = True
        info["detail"] = "Could not check sign-in"
        return info
    signed = "Logged in" in raw and "Not logged in" not in raw
    info["signedIn"] = signed
    match = re.search(r"Logged in as\s+(\S+)", raw)
    info["account"] = match.group(1) if match else ""
    info["detail"] = info["account"] or ("Signed in" if signed else "Installed, signed out")
    if signed:
        _, listed = run_tool([*argv, "--list-models"], timeout=30)
        ids = re.findall(r"^([a-z0-9][\w.\-]*)\s+-\s+", strip_ansi(listed), re.M)
        if GROK_MODEL in ids:
            model = GROK_MODEL
        else:
            model = next((item for item in ids if item.startswith("grok-") and "fast" not in item), "")
        info["defaultModel"] = model
        info["models"] = [{"id": model, "label": model, "limit": LIMITS["grok"]}] if model else []
    return info


def antigravity_account() -> str:
    logs = Path(os.environ.get("USERPROFILE", "")) / ".gemini" / "antigravity-cli" / "log"
    try:
        files = sorted(logs.glob("cli-*.log"), key=lambda path: path.stat().st_mtime, reverse=True)
    except OSError:
        return ""
    for path in files[:5]:
        try:
            text = path.read_text(encoding="utf-8", errors="replace")
        except OSError:
            continue
        found = re.findall(r"authenticated successfully as (\S+)", text)
        if found:
            return found[-1]
    return ""


def probe_gemini() -> dict:
    info = blank_agent("gemini")
    exe = find_antigravity()
    if not exe:
        info["detail"] = "Not on this PC"
        local = Path(os.environ.get("LOCALAPPDATA", ""))
        if local.parts and (local / "Google" / "Gemini" / "Gemini.exe").is_file():
            info["hint"] = (
                "The Gemini desktop app is installed, but it cannot run from the dashboard. "
                "Install the Antigravity CLI: in PowerShell run irm https://antigravity.google/cli/install.ps1 | iex, "
                "then press Check again and sign in with the same Google account."
            )
        return info
    info["installed"] = True
    info["program"] = "agy"
    info["argv"] = [exe]
    code, raw = run_tool([exe, "models"], timeout=40)
    if "timed out" in raw.lower():
        info["unknown"] = True
        info["detail"] = "Could not check sign-in"
        return info
    models = []
    for line in strip_ansi(raw).splitlines():
        slug, _, label = line.strip().partition("\t")
        if re.fullmatch(r"[a-z0-9][\w.\-]*", slug) and label.strip():
            models.append({"id": slug, "label": label.strip(), "limit": LIMITS["gemini"]})
    signed = code == 0 and bool(models)
    info["signedIn"] = signed
    info["account"] = antigravity_account() if signed else ""
    info["plan"] = "google account" if signed else ""
    info["detail"] = info["account"] or ("Signed in" if signed else "Installed, signed out")
    if signed:
        info["models"] = models
        info["defaultModel"] = models[0]["id"]
    return info


def probe_gpt() -> dict:
    info = blank_agent("gpt")
    exe = find_codex()
    if not exe:
        info["detail"] = "Not on this PC"
        return info
    info["installed"] = True
    info["program"] = Path(exe).name
    info["argv"] = [exe]
    code, raw = run_tool([exe, "login", "status"])
    if "timed out" in raw.lower():
        info["unknown"] = True
        info["detail"] = "Could not check sign-in"
        return info
    signed = "Logged in" in raw
    info["signedIn"] = signed
    info["detail"] = "Signed in" if signed else "Installed, signed out"
    if signed:
        info["plan"] = codex_plan()
        info["models"], info["defaultModel"] = codex_models()
    return info


PROBES = {"claude": probe_claude, "gpt": probe_gpt, "gemini": probe_gemini, "grok": probe_grok}


def reprobe(agent: str) -> None:
    info = PROBES[agent]()
    with LOCK:
        previous = STATE["agents"].get(agent, {})
        info["login"] = previous.get("login", "idle")
        if info["signedIn"] and info["login"] in ("queued", "running"):
            info["login"] = "idle"
        STATE["agents"][agent] = info
        refresh_banner()


def refresh_banner() -> None:
    if STATE["phase"] != "ready":
        STATE["banner"] = "Checking this PC"
        return
    for agent in AGENTS:
        info = STATE["agents"].get(agent, {})
        if info.get("login") == "running":
            STATE["banner"] = f"Signing in to {LABELS[agent]}"
            return
        if info.get("login") == "queued":
            STATE["banner"] = f"Waiting to sign in to {LABELS[agent]}"
            return
    pending = [
        LABELS[agent]
        for agent in AGENTS
        if STATE["agents"].get(agent, {}).get("installed")
        and not STATE["agents"].get(agent, {}).get("signedIn")
        and not STATE["agents"].get(agent, {}).get("unknown")
    ]
    if pending:
        STATE["banner"] = "Sign-in did not finish for " + pending[0]
        return
    STATE["banner"] = "Ready"


def read_github() -> str:
    if not GITHUB_FILE.is_file():
        return ""
    for line in GITHUB_FILE.read_text(encoding="utf-8", errors="replace").splitlines():
        trimmed = line.strip()
        if not trimmed or trimmed.startswith("#"):
            continue
        if trimmed.startswith(("http://", "https://", "git@")):
            return trimmed
    return ""


def write_github(url: str) -> None:
    lines = []
    if GITHUB_FILE.is_file():
        lines = GITHUB_FILE.read_text(encoding="utf-8", errors="replace").splitlines()
    kept: list[str] = []
    replaced = False
    for line in lines:
        trimmed = line.strip()
        if trimmed.startswith(("http://", "https://", "git@")):
            if url and not replaced:
                kept.append(url)
                replaced = True
            continue
        kept.append(line)
    if url and not replaced:
        if kept and kept[-1].strip():
            kept.append("")
        kept.append(url)
    if not any(line.strip() for line in kept):
        kept = [
            "# Paste the GitHub clone link for this game on its own line.",
            "# Example:",
            "# https://github.com/your-name/your-game.git",
        ]
        if url:
            kept.extend(["", url])
    GITHUB_FILE.write_text("\n".join(kept).rstrip() + "\n", encoding="utf-8")


def git_bin() -> str | None:
    return find_git()


def git(*args: str, timeout: int = 45) -> subprocess.CompletedProcess[str]:
    exe = git_bin()
    if not exe:
        return subprocess.CompletedProcess(args, 1, "", "Git is not installed.")
    env = os.environ.copy()
    env["GIT_TERMINAL_PROMPT"] = "0"
    try:
        return subprocess.run(
            [exe, "-c", "safe.directory=*", *args],
            cwd=str(ROOT),
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            creationflags=CREATE_NO_WINDOW,
            timeout=timeout,
            env=env,
        )
    except subprocess.TimeoutExpired:
        return subprocess.CompletedProcess(args, 1, "", "Git timed out.")
    except OSError as exc:
        return subprocess.CompletedProcess(args, 1, "", str(exc))


def read_identity() -> dict:
    exe = git_bin()
    if not exe:
        return {"installed": False, "ready": False, "name": "", "email": ""}
    name = git("config", "--global", "--get", "user.name").stdout.strip()
    email = git("config", "--global", "--get", "user.email").stdout.strip()
    return {"installed": True, "ready": bool(name and email), "name": name, "email": email}


def place_files() -> list[Path]:
    files = [
        path for path in ROOT.iterdir()
        if path.is_file() and path.suffix.lower() in (".rbxl", ".rbxlx")
    ]
    files.sort(key=lambda path: path.stat().st_mtime, reverse=True)
    return files


def find_place() -> Path | None:
    files = place_files()
    return files[0] if files else None


def mcp_bat() -> Path:
    return Path(os.environ.get("LOCALAPPDATA", "")) / "Roblox" / "mcp.bat"


def public_agent(info: dict) -> dict:
    hidden = {"argv"}
    return {key: value for key, value in info.items() if key not in hidden}


def build_status() -> dict:
    with LOCK:
        agents = {agent: public_agent(info) for agent, info in STATE["agents"].items()}
        quotas = {agent: dict(info) for agent, info in QUOTA["agents"].items()}
        phase = STATE["phase"]
        banner = STATE["banner"]
    running = RUN_LOCK.locked()
    if running:
        git_info = STATE["git"]
        github = STATE["github"]
    else:
        git_info = read_identity()
        github = read_github()
        STATE["git"] = git_info
        STATE["github"] = github
    place = find_place()
    port = rojo_port(ROOT.name)
    with LOCK:
        rojo = dict(STATE["rojo"])
        windows = STATE["studio"]
    rojo["port"] = port
    reports = sorted(PROBLEMS.glob("*.txt"), key=lambda path: path.stat().st_mtime, reverse=True) if PROBLEMS.is_dir() else []
    for agent, info in agents.items():
        quota = quotas.get(agent) or {}
        info["quota"] = {
            "windows": list(quota.get("windows") or []),
            "note": str(quota.get("note") or ""),
        }
    return {
        "phase": phase,
        "banner": banner,
        "running": running,
        "agents": agents,
        "limits": LIMITS,
        "place": {"name": place.name, "count": len(place_files())} if place else None,
        "github": github,
        "git": git_info,
        "studio": {"windows": windows, "mcp": mcp_bat().is_file()},
        "rojo": rojo,
        "problems": {"count": len(reports), "latest": reports[0].name if reports else ""},
        "folder": ROOT.name,
    }


def queue_login(agent: str) -> bool:
    with LOCK:
        info = STATE["agents"].get(agent)
        if not info or not info.get("installed") or info.get("signedIn"):
            return False
        if agent in PENDING_LOGINS or info.get("login") in ("queued", "running"):
            return False
        PENDING_LOGINS.add(agent)
        info["login"] = "queued"
        refresh_banner()
    LOGIN_QUEUE.put(agent)
    return True


def write_login_bat(agent: str, argv: list[str]) -> Path:
    LOGS.mkdir(parents=True, exist_ok=True)
    bat = LOGS / f"login-{agent}.bat"
    if agent == "claude":
        command = " ".join(cmd_quote(part) for part in [*argv, "auth", "login"])
    else:
        command = " ".join(cmd_quote(part) for part in [*argv, "login"])
    extra = []
    if agent == "gemini":
        extra = ["echo Sign in with your personal Google account."]
    text = "\r\n".join([
        "@echo off",
        "chcp 65001 >nul",
        f"title Sign in to {LABELS[agent]}",
        "echo A browser will open. Finish the sign-in there.",
        "echo If this window asks for a code, paste it here and press Enter.",
        *extra,
        "echo.",
        f"call {command}",
        "if errorlevel 1 (",
        "  echo.",
        "  echo Sign-in did not finish. You can close this window.",
        "  pause",
        ")",
        "",
    ])
    bat.write_text(text, encoding="utf-8")
    return bat


def run_login(agent: str) -> None:
    with LOCK:
        info = STATE["agents"].get(agent, {})
        argv = list(info.get("argv") or [])
        info["login"] = "running"
        refresh_banner()
    if not argv:
        reprobe(agent)
        with LOCK:
            STATE["agents"][agent]["login"] = "failed"
            refresh_banner()
        return
    bat = write_login_bat(agent, argv)
    comspec = os.environ.get("COMSPEC", "cmd.exe")
    proc = subprocess.Popen(
        f'"{comspec}" /c "{bat}"',
        creationflags=CREATE_NEW_CONSOLE,
        cwd=str(ROOT),
    )
    while proc.poll() is None:
        time.sleep(2)
        reprobe(agent)
        with LOCK:
            if STATE["agents"].get(agent, {}).get("signedIn"):
                STATE["agents"][agent]["login"] = "running"
                refresh_banner()
    proc.wait()
    reprobe(agent)
    with LOCK:
        signed = STATE["agents"].get(agent, {}).get("signedIn")
        STATE["agents"][agent]["login"] = "idle" if signed else "failed"
        refresh_banner()


def login_loop() -> None:
    while True:
        agent = LOGIN_QUEUE.get()
        with LOCK:
            PENDING_LOGINS.discard(agent)
        try:
            run_login(agent)
        except Exception as exc:
            with LOCK:
                if agent in STATE["agents"]:
                    STATE["agents"][agent]["login"] = "failed"
                    STATE["agents"][agent]["detail"] = str(exc)[:180]
                refresh_banner()
        finally:
            LOGIN_QUEUE.task_done()


def bootstrap() -> None:
    for agent in AGENTS:
        STATE["agents"][agent] = blank_agent(agent)
    results = []
    threads = []

    def collect(agent: str) -> None:
        try:
            results.append(PROBES[agent]())
        except Exception as exc:
            info = blank_agent(agent)
            info["unknown"] = True
            info["detail"] = str(exc)[:180]
            results.append(info)

    for agent in AGENTS:
        thread = threading.Thread(target=collect, args=(agent,), daemon=True)
        thread.start()
        threads.append(thread)
    for thread in threads:
        thread.join()
    with LOCK:
        for info in results:
            STATE["agents"][info["id"]] = info
        STATE["phase"] = "ready"
        refresh_banner()
        snapshot = {agent: public_agent(STATE["agents"][agent]) for agent in AGENTS}
    for agent in AGENTS:
        info = snapshot[agent]
        if not info["installed"]:
            print(f"{LABELS[agent]:<10} not on this PC", flush=True)
        elif info["unknown"]:
            print(f"{LABELS[agent]:<10} could not check sign-in", flush=True)
        elif info["signedIn"]:
            print(f"{LABELS[agent]:<10} signed in", flush=True)
        else:
            print(f"{LABELS[agent]:<10} signed out", flush=True)
    if not mcp_bat().is_file():
        print("Studio MCP  turn on Enable Studio as MCP server in Studio before a prompt", flush=True)
    if os.environ.get("DASHBOARD_NO_AUTOLOGIN") == "1":
        return
    for agent in AGENTS:
        info = snapshot[agent]
        if info["installed"] and not info["signedIn"] and not info["unknown"]:
            queue_login(agent)


def ensure_repo() -> None:
    if not (ROOT / ".git").exists():
        git("init", "-b", "main")


def ensure_remote(url: str) -> None:
    if not url:
        return
    ensure_repo()
    existing = git("remote", "get-url", "origin")
    if existing.returncode != 0:
        git("remote", "add", "origin", url)
    elif existing.stdout.strip() != url:
        git("remote", "set-url", "origin", url)


def has_ref(ref: str) -> bool:
    return git("rev-parse", "--verify", ref).returncode == 0


def attach_main() -> tuple[str, str]:
    """Point local main at origin/main.

    Checkout is right for an empty folder. When the game files are already here,
    checkout stops so it does not replace them. Link main in that case and leave
    the folder as it is, instead of starting a second history.
    """
    checked = git("checkout", "-B", "main", "origin/main")
    if checked.returncode == 0:
        return "checked-out", ""
    detail = (checked.stderr or checked.stdout or "").strip()
    lowered = detail.lower()
    refused = "would be overwritten" in lowered or "already exists" in lowered
    if not refused:
        return "error", detail
    linked = git("update-ref", "refs/heads/main", "origin/main")
    if linked.returncode != 0:
        return "error", (linked.stderr or linked.stdout or detail).strip()
    mixed = git("reset", "--mixed", "origin/main")
    if mixed.returncode != 0:
        return "error", (mixed.stderr or mixed.stdout or detail).strip()
    return "kept-files", ""


def sync_main(emit) -> bool:
    url = read_github()
    STATE["github"] = url
    if not url or not git_bin():
        return True
    ensure_remote(url)
    emit({"type": "progress", "value": 0.04, "label": "Downloading main"})
    fetched = git("fetch", "origin", timeout=60)
    if fetched.returncode != 0:
        emit({"type": "note", "text": "Could not reach GitHub. This prompt uses the copy already on this PC."})
        return True
    if not has_ref("origin/main"):
        return True
    if not has_ref("HEAD"):
        kind, detail = attach_main()
        if kind == "error":
            label = "GitHub main could not be downloaded into this folder."
            if detail:
                label = f"{label} {detail[:180]}"
            emit({"type": "progress", "value": 0.04, "label": label})
            return False
        if kind == "checked-out":
            emit({"type": "note", "text": "Updated from GitHub main."})
            return True
        emit({"type": "note", "text": "Linked main to GitHub without replacing the files already in this folder."})
    if not has_ref("refs/heads/main"):
        git("checkout", "-B", "main", "origin/main")
    branch = git("rev-parse", "--abbrev-ref", "HEAD").stdout.strip()
    if branch != "main":
        switched = git("checkout", "main")
        if switched.returncode != 0:
            emit({"type": "progress", "value": 0.04, "label": "Could not switch to main."})
            return False
    dirty = git("status", "--porcelain").stdout.strip()
    if dirty:
        emit({"type": "progress", "value": 0.04, "label": "This folder has changes that are not committed. Press Pull from GitHub on the left, then send the prompt again."})
        return False
    place = find_place()
    before = hashlib.sha256(place.read_bytes()).hexdigest() if place and place.is_file() else None
    head_before = git("rev-parse", "HEAD").stdout.strip()
    pulled = git("pull", "--ff-only", "origin", "main", timeout=60)
    if pulled.returncode != 0:
        pulled = git("pull", "--no-edit", "origin", "main", timeout=60)
        if pulled.returncode != 0:
            git("merge", "--abort")
            emit({"type": "progress", "value": 0.04, "label": "GitHub main did not download. Close Studio and pull main, then try again."})
            return False
    head_after = git("rev-parse", "HEAD").stdout.strip()
    if head_before != head_after:
        emit({"type": "note", "text": "Updated from GitHub main."})
    if before and place and place.is_file():
        after = hashlib.sha256(place.read_bytes()).hexdigest()
        if before != after and studio_count() >= 1:
            emit({"type": "progress", "value": 0.05, "label": "The place file is newer. Close Studio and open it again, then run the prompt."})
            return False
    return True


def ensure_studio(emit) -> tuple[str, str]:
    windows = studio_count()
    if windows > 1:
        message = "More than one Roblox Studio is open. Close the extra windows, then run the prompt again."
        emit({"type": "progress", "value": 0.08, "label": message})
        return "user", message
    places = place_files()
    if not places:
        message = "Drop one .rbxl or .rbxlx file into this folder, then run the prompt again."
        emit({"type": "progress", "value": 0.08, "label": message})
        return "user", message
    if len(places) > 1:
        names = ", ".join(path.name for path in places)
        message = f"This folder has more than one place file ({names}). Keep one, then run the prompt again."
        emit({"type": "progress", "value": 0.08, "label": message})
        return "user", message
    place = places[0]
    if windows == 1:
        emit({"type": "note", "text": "Using the Studio window that is already open."})
        return "ok", ""
    emit({"type": "progress", "value": 0.08, "label": f"Opening {place.name} in Roblox Studio"})
    studio = find_studio_exe()
    try:
        if studio:
            subprocess.Popen([studio, str(place)], cwd=str(ROOT))
        else:
            os.startfile(str(place))  # type: ignore[attr-defined]
    except OSError as exc:
        message = f"Studio did not open: {exc}"
        emit({"type": "progress", "value": 0.08, "label": message})
        return "fix", message
    for _ in range(30):
        if studio_count() >= 1:
            break
        time.sleep(1)
        if CANCEL.is_set():
            return "user", "Stopped"
    time.sleep(4)
    if studio_count() < 1:
        message = f"Studio did not open {place.name} within 30 seconds."
        emit({"type": "progress", "value": 0.08, "label": message})
        return "fix", message
    return "ok", ""


def quiet_run(argv: list[str], timeout: int = 10) -> str:
    try:
        result = subprocess.run(
            argv, capture_output=True, text=True, errors="replace",
            creationflags=CREATE_NO_WINDOW, timeout=timeout,
        )
    except (OSError, subprocess.TimeoutExpired):
        return ""
    return result.stdout


def studio_pids() -> set[int]:
    pids: set[int] = set()
    for image in ("RobloxStudioBeta.exe", "RobloxStudio.exe"):
        for line in quiet_run(["tasklist", "/FI", f"IMAGENAME eq {image}", "/FO", "CSV", "/NH"]).splitlines():
            parts = [part.strip('"') for part in line.split('","')]
            if len(parts) > 1 and parts[0].lower() == image.lower() and parts[1].isdigit():
                pids.add(int(parts[1]))
    return pids


def rojo_servers() -> list[tuple[int, int]]:
    script = (
        "Get-CimInstance Win32_Process -Filter \"Name='rojo.exe'\" | "
        "ForEach-Object { \"$($_.ProcessId)`t$($_.CommandLine)\" }"
    )
    found = []
    for line in quiet_run(["powershell", "-NoProfile", "-Command", script], timeout=20).splitlines():
        pid_text, _, command = line.partition("\t")
        if not pid_text.strip().isdigit() or " serve" not in command:
            continue
        match = re.search(r"--port[ =](\d+)", command)
        found.append((int(pid_text), int(match.group(1)) if match else 34872))
    return found


def stop_other_rojo(port: int) -> list[int]:
    stopped: set[int] = set()
    for pid, other in rojo_servers():
        if other == port:
            continue
        quiet_run(["taskkill", "/F", "/T", "/PID", str(pid)])
        stopped.add(other)
    return sorted(stopped)


def rojo_log_tail() -> str:
    path = LOGS / "rojo.log"
    try:
        text = path.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return ""
    return strip_ansi(text).strip()[-600:]


ROJO_JOB: list[int] = []


def tie_to_dashboard(proc: subprocess.Popen) -> None:
    if os.name != "nt":
        return
    try:
        from ctypes import wintypes

        kernel = ctypes.WinDLL("kernel32", use_last_error=True)
        kernel.CreateJobObjectW.restype = wintypes.HANDLE
        kernel.OpenProcess.restype = wintypes.HANDLE
        if not ROJO_JOB:

            class Basic(ctypes.Structure):
                _fields_ = [
                    ("PerProcessUserTimeLimit", ctypes.c_int64),
                    ("PerJobUserTimeLimit", ctypes.c_int64),
                    ("LimitFlags", wintypes.DWORD),
                    ("MinimumWorkingSetSize", ctypes.c_size_t),
                    ("MaximumWorkingSetSize", ctypes.c_size_t),
                    ("ActiveProcessLimit", wintypes.DWORD),
                    ("Affinity", ctypes.c_size_t),
                    ("PriorityClass", wintypes.DWORD),
                    ("SchedulingClass", wintypes.DWORD),
                ]

            class Extended(ctypes.Structure):
                _fields_ = [
                    ("BasicLimitInformation", Basic),
                    ("IoInfo", ctypes.c_uint64 * 6),
                    ("ProcessMemoryLimit", ctypes.c_size_t),
                    ("JobMemoryLimit", ctypes.c_size_t),
                    ("PeakProcessMemoryUsed", ctypes.c_size_t),
                    ("PeakJobMemoryUsed", ctypes.c_size_t),
                ]

            job = kernel.CreateJobObjectW(None, None)
            if not job:
                return
            info = Extended()
            info.BasicLimitInformation.LimitFlags = 0x2000  # JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE
            kernel.SetInformationJobObject(wintypes.HANDLE(job), 9, ctypes.byref(info), ctypes.sizeof(info))
            ROJO_JOB.append(job)
        handle = kernel.OpenProcess(0x0101, False, proc.pid)  # PROCESS_SET_QUOTA | PROCESS_TERMINATE
        if handle:
            kernel.AssignProcessToJobObject(wintypes.HANDLE(ROJO_JOB[0]), wintypes.HANDLE(handle))
            kernel.CloseHandle(wintypes.HANDLE(handle))
    except Exception:
        pass


def start_rojo() -> str:
    port = rojo_port(ROOT.name)
    with ROJO_LOCK:
        if port_open(port):
            if any(other == port for _, other in rojo_servers()):
                return ""
            return f"Port {port} is already used by another program, so Rojo cannot start. Close that program and run the prompt again."
        running = ROJO["proc"]
        if running is None or running.poll() is not None:
            rojo = find_rojo()
            if not rojo:
                return "Rojo is not installed, so scripts in src/ stay on disk."
            others = stop_other_rojo(port)
            if others:
                ports = ", ".join(str(item) for item in others)
                with LOCK:
                    STATE["rojo"]["note"] = f"Stopped the Rojo server on port {ports} so only one is running."
            LOGS.mkdir(parents=True, exist_ok=True)
            if ROJO["log"]:
                try:
                    ROJO["log"].close()
                except OSError:
                    pass
            ROJO["log"] = open(LOGS / "rojo.log", "wb")
            ROJO["proc"] = subprocess.Popen(
                [rojo, "serve", "--port", str(port)],
                cwd=str(ROOT),
                creationflags=CREATE_NO_WINDOW,
                stdin=subprocess.DEVNULL,
                stdout=ROJO["log"],
                stderr=subprocess.STDOUT,
            )
            tie_to_dashboard(ROJO["proc"])
            ROJO["attempts"] += 1
            ROJO["last_try"] = time.time()
        proc = ROJO["proc"]
    for _ in range(60):
        if port_open(port):
            with ROJO_LOCK:
                ROJO["attempts"] = 0
            return ""
        if proc.poll() is not None:
            break
        time.sleep(0.25)
    tail = rojo_log_tail()
    return "Rojo did not start." + (f" {tail}" if tail else "")


def stop_rojo() -> None:
    port = rojo_port(ROOT.name)
    with ROJO_LOCK:
        ROJO["stopped"] = True
        proc = ROJO["proc"]
        if proc is not None and proc.poll() is None:
            quiet_run(["taskkill", "/F", "/T", "/PID", str(proc.pid)])
        ROJO["proc"] = None
        for pid, other in rojo_servers():
            if other == port:
                quiet_run(["taskkill", "/F", "/T", "/PID", str(pid)])
        if ROJO["log"]:
            try:
                ROJO["log"].close()
            except OSError:
                pass
            ROJO["log"] = None
    with LOCK:
        STATE["rojo"].update({"open": False, "connected": False, "stopped": True, "error": "", "note": ""})


def resume_rojo() -> str:
    with ROJO_LOCK:
        ROJO["stopped"] = False
        ROJO["attempts"] = 0
    with LOCK:
        STATE["rojo"]["stopped"] = False
    return start_rojo()


def studio_on_rojo(port: int, pids: set[int]) -> bool:
    if not pids:
        return False
    for line in quiet_run(["netstat", "-ano", "-p", "TCP"]).splitlines():
        parts = line.split()
        if len(parts) < 5 or parts[0] != "TCP" or parts[3] != "ESTABLISHED":
            continue
        if parts[2].endswith(f":{port}") and parts[4].isdigit() and int(parts[4]) in pids:
            return True
    return False


def rojo_monitor() -> None:
    port = rojo_port(ROOT.name)
    installed = bool(find_rojo())
    checked = time.time()
    while True:
        try:
            if time.time() - checked > 30:
                installed = bool(find_rojo())
                checked = time.time()
            pids = studio_pids()
            listening = port_open(port)
            error = ""
            if not listening and installed and os.environ.get("DASHBOARD_NO_ROJO") != "1":
                with ROJO_LOCK:
                    wait = 5 if ROJO["attempts"] < 3 else 60
                    due = not ROJO["stopped"] and time.time() - ROJO["last_try"] > wait
                if due:
                    error = start_rojo()
                    listening = port_open(port)
            connected = listening and studio_on_rojo(port, pids)
            if connected:
                ROJO["last_seen"] = time.time()
            shown = connected or (listening and bool(pids) and time.time() - ROJO["last_seen"] < 6)
            with LOCK:
                STATE["studio"] = len(pids)
                rojo = STATE["rojo"]
                rojo["open"] = listening
                rojo["connected"] = shown
                rojo["installed"] = installed
                if listening:
                    rojo["error"] = ""
                elif error:
                    rojo["error"] = error
        except Exception as exc:
            with LOCK:
                STATE["rojo"]["error"] = f"Rojo check failed: {exc}"[:300]
        time.sleep(2)


def ensure_rojo(emit) -> str:
    port = rojo_port(ROOT.name)
    if port_open(port):
        return ""
    if os.environ.get("DASHBOARD_NO_ROJO") == "1":
        return ""
    emit({"type": "progress", "value": 0.1, "label": f"Starting Rojo on port {port}"})
    return resume_rojo()


def commit_summary(user_text: str) -> str:
    summary = re.sub(r"[\r\n]+", " ", user_text).strip()
    summary = re.sub(r"^(code|claude|3d|grok|art|ui|gpt|gemini)\s*[:\-]\s*", "", summary, flags=re.I)
    summary = re.sub(r"\s+", " ", summary).strip()
    sentence = re.match(r"^.{1,80}?[\.\!\?](\s|$)", summary)
    if sentence:
        summary = sentence.group(0).strip()
    if not summary:
        summary = "Update the place"
    if len(summary) > 72:
        cut = summary[:72]
        space = cut.rfind(" ")
        if space > 24:
            cut = cut[:space]
        summary = cut.strip()
    return summary


def image_suffix(data: bytes) -> str | None:
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        return ".png"
    if data.startswith(b"\xff\xd8\xff"):
        return ".jpg"
    if data.startswith((b"GIF87a", b"GIF89a")):
        return ".gif"
    if len(data) >= 12 and data.startswith(b"RIFF") and data[8:12] == b"WEBP":
        return ".webp"
    return None


def save_references(images: list) -> list[str]:
    if not images:
        return []
    if len(images) > 10:
        raise ValueError("Attach up to 10 screenshots.")
    folder = LOGS / "references"
    folder.mkdir(parents=True, exist_ok=True)
    stamp = time.strftime("%Y%m%d-%H%M%S")
    saved: list[str] = []
    for index, item in enumerate(images):
        if not isinstance(item, dict):
            raise ValueError("That screenshot could not be read.")
        data = str(item.get("data") or "")
        if "," in data and data.startswith("data:"):
            data = data.split(",", 1)[1]
        try:
            raw = base64.b64decode(data, validate=True)
        except Exception as exc:
            raise ValueError("That screenshot could not be read.") from exc
        if len(raw) > 6_000_000:
            raise ValueError("Each screenshot has to be under 6 MB.")
        suffix = image_suffix(raw)
        if not suffix:
            raise ValueError("Use a PNG, JPEG, WebP, or GIF screenshot.")
        path = folder / f"{stamp}-{index + 1}{suffix}"
        path.write_bytes(raw)
        saved.append(str(path))
    return saved


RELAY_AT = 7
READER_ORDER = {"gpt": ("claude", "gemini"), "claude": ("gpt", "gemini"), "gemini": ("claude", "gpt")}
READER_NEEDLES = {
    "claude": ("opus", "sonnet"),
    "gpt": ("sol", "astra"),
    "gemini": ("neon", "hydrogen-high", "hydrogen-xhigh", "hydrogen"),
}


def model_ids(agent: str) -> list[str]:
    with LOCK:
        info = STATE["agents"].get(agent, {})
        if not (info.get("installed") and info.get("signedIn")):
            return []
        return [entry["id"] for entry in info.get("models") or []]


def pick_detail_model(agent: str, avoid: str = "") -> str:
    ids = model_ids(agent)
    for needle in READER_NEEDLES[agent]:
        for model_id in ids:
            if needle in model_id and model_id != avoid:
                return model_id
    for model_id in ids:
        if model_id not in (avoid, "default", "auto"):
            return model_id
    return ""


def pick_reader(primary: str, build_model: str) -> tuple[str, str] | None:
    for agent in READER_ORDER[primary]:
        chosen = pick_detail_model(agent)
        if chosen:
            return agent, chosen
    chosen = pick_detail_model(primary, build_model)
    if chosen:
        return primary, chosen
    return None


def reader_prompt(reader: str, builder: str, builder_model: str, user_text: str, images: list[str]) -> str:
    listing = "\n".join(f"{index}. {path}" for index, path in enumerate(images, start=1))
    who = f"{LABELS[builder]} ({builder_model})" if builder_model else LABELS[builder]
    return (
        f"You are {LABELS[reader]}. You are not building this Roblox place. "
        f"{who} will build it, and a long set of screenshots means small details get missed.\n"
        "Open every image below. Spend the most care on image 7 and the ones after it, and on anything easy to miss: "
        "small text, exact colors, spacing, alignment, corner radii, icon shapes, materials, silhouettes, and parts that repeat.\n"
        "Do not edit files. Do not call Studio tools. Do not create a commit.\n"
        "Write a design brief the builder can follow. Give one section per image, in order, then a short combined spec "
        "of the layout, colors, and shapes that must match.\n\n"
        f"Images:\n{listing}\n\n"
        f"User request:\n{user_text}\n"
    )


def agent_prompt(
    agent: str,
    user_text: str,
    images: list[str] | None = None,
    team: list[str] | None = None,
    earlier: list[tuple[str, str]] | None = None,
    retry_note: str = "",
    design_notes: str = "",
) -> str:
    place = find_place()
    place_text = str(place) if place else "(drop a .rbxl or .rbxlx into this folder)"
    port = rojo_port(ROOT.name)
    job = (
        f"You are {LABELS[agent]}, building this Roblox place. Do the whole request yourself: "
        "the world (parts, models, meshes, terrain in Workspace), the UI (ScreenGuis, SurfaceGuis, icons, materials), "
        "and the gameplay scripts.\n"
        "Scripts are files under src/ (src/server, src/client, src/shared). Rojo copies them into the open Studio, "
        "so write and edit scripts in those files, never only inside Studio.\n"
        "World and UI go straight into the open place with the Studio tools. The open place is the game model. "
        "A file left on disk is not finished work."
    )
    if team and len(team) > 1:
        position = team.index(agent) + 1
        job += (
            f"\n\nYou are agent {position} of {len(team)} on this request ({', '.join(LABELS[item] for item in team)}, in that order). "
            "Look at what is already in the place and in src/ before you change anything. "
            "Finish what is missing and fix what is wrong. Do not rebuild or duplicate work that is already there."
        )
    for label, summary in earlier or []:
        if summary.strip():
            job += f"\n\nWhat {label} reported:\n{summary.strip()[-3000:]}"
    if retry_note:
        job += f"\n\n{retry_note}"
    return (
        f"{job}\n\n"
        "Shared rules:\n"
        "- One Roblox Studio window. Call list_roblox_studios and pass that studio_id on every tool call.\n"
        f"- The place file is: {place_text}\n"
        "- If Studio has no place, or a different place is open, open that file. Do not open a second Studio, and do not close Studio when you finish.\n"
        "- Parent new instances into the open place, then call save_place so they are stored in the place file. Do not stop after writing an import file.\n"
        "- The place is opened from the local file. MCP Permissions stay locked while the place has no Roblox game id, and you cannot turn those toggles on. Do not ask the user to open the place from the Roblox website.\n"
        "- Build with the Studio tools that work on a local file: execute_luau, multi_edit, generate_procedural_model, generate_scene, and save_place.\n"
        "- Do not upload meshes, images, decals, or assets, and do not call open_cloud_invoke or insert_asset. This place has no Roblox game id, so those calls fail. Build the object from parts, built-in materials, or UI objects and continue. Say that in the answer.\n"
        "- Do not parent a Script, LocalScript, or ModuleScript into the place. Gameplay scripts live under src/, and Rojo copies them in.\n"
        f"- Rojo is serving port {port} for src/ only. Do not start another Rojo server.\n"
        "- Before you build or write Luau, call list_roblox_skills and load each skill that fits. Call get_best_practices before using Roblox APIs.\n"
        "- Do not create commits, branches, or worktrees. The dashboard commits and pushes your work.\n"
        "- End your answer with a short summary of what you built and which files or instances you changed.\n\n"
        + (
            "Reference images. Open every file below and look at it before you build. "
            "Use each image as the visual reference for the user request. Match the layout, shapes, and colors you can see.\n"
            + "".join(f"- {path}\n" for path in (images or []))
            + "\n"
            if images else ""
        )
        + (
            "Design notes from a second model that studied every screenshot, including the later ones. "
            "Follow this brief for the small and easy-to-miss details. The images are still attached, so check them against the brief.\n"
            f"{design_notes.strip()[:12000]}\n\n"
            if design_notes.strip() else ""
        )
        + f"User request:\n{user_text}\n"
    )


def absorb(state: dict, field: str, text: str) -> dict | None:
    if not text:
        return None
    previous = state.get(field, "")
    if text == previous:
        return None
    if previous and (text.startswith(previous) or (len(previous) > 24 and previous in text)):
        state[field] = text
        return {"type": field, "mode": "replace", "text": text}
    if previous and len(text) < len(previous) and previous.startswith(text):
        return None
    state[field] = previous + text
    return {"type": field, "mode": "append", "text": text}


def context_used(usage: dict) -> int | None:
    if not isinstance(usage, dict):
        return None

    def pick(*keys: str) -> int:
        for key in keys:
            value = usage.get(key)
            if isinstance(value, (int, float)):
                return int(value)
        return 0

    incoming = pick("input_tokens")
    outgoing = pick("output_tokens")
    cached = pick("cache_read_input_tokens", "cache_read_tokens", "cached_input_tokens")
    written = pick("cache_creation_input_tokens", "cache_creation_tokens")
    if incoming or outgoing or cached or written:
        return incoming + outgoing + cached + written
    if isinstance(usage.get("total_tokens"), int):
        return int(usage["total_tokens"])
    return None


def usage_total(obj: dict) -> int | None:
    usage = obj.get("usage") if isinstance(obj.get("usage"), dict) else None
    if usage is None and isinstance(obj.get("token_usage"), dict):
        usage = obj["token_usage"]
    if usage is None and isinstance(obj.get("stats"), dict):
        usage = obj["stats"]
    return context_used(usage) if isinstance(usage, dict) else None


def tool_label(payload: dict) -> str:
    if not isinstance(payload, dict):
        return "tool"
    for key, value in payload.items():
        if key.lower().endswith("toolcall"):
            inner = value if isinstance(value, dict) else {}
            name = inner.get("name") or inner.get("toolName") or key
            name = re.sub(r"ToolCall$", "", str(name))
            return name[:80] or "tool"
    for key in ("name", "tool", "command", "toolName"):
        if payload.get(key):
            return str(payload[key])[:80]
    return "tool"


def parse_line(agent: str, line: str, state: dict) -> list[dict]:
    line = strip_ansi(line).strip()
    if not line:
        return []
    try:
        obj = json.loads(line)
    except json.JSONDecodeError:
        return [{"type": "log", "text": line[:2000]}]
    if not isinstance(obj, dict):
        return []
    events: list[dict] = []
    if isinstance(obj.get("event"), str):
        return tag(agent, parse_antigravity(obj, state))
    kind = str(obj.get("type") or "")

    if kind == "system" and obj.get("subtype") == "init" and obj.get("model"):
        events.append({"type": "meta", "model": str(obj.get("model"))})

    if kind == "init":
        if obj.get("model"):
            events.append({"type": "meta", "model": str(obj["model"])})
        return tag(agent, events)

    if kind == "message":
        content = obj.get("content")
        text = content if isinstance(content, str) else ""
        if obj.get("role") == "assistant" and text:
            if obj.get("delta"):
                state["answer"] = state.get("answer", "") + text
                events.append({"type": "answer", "mode": "append", "text": text})
            else:
                answer = absorb(state, "answer", text)
                if answer:
                    events.append(answer)
        return tag(agent, events)

    if kind == "tool_use":
        name = str(obj.get("tool_name") or obj.get("name") or "tool")[:80]
        state.setdefault("tool_names", {})[str(obj.get("tool_id") or name)] = name
        events.append({"type": "tool", "name": name, "status": "running"})
        return tag(agent, events)

    if kind == "tool_result":
        key = str(obj.get("tool_id") or "")
        name = state.get("tool_names", {}).get(key) or str(obj.get("tool_name") or "tool")[:80]
        events.append({"type": "tool", "name": name, "status": "done"})
        if obj.get("status") == "error" and obj.get("error"):
            events.append({"type": "log", "text": str(obj.get("error"))[:2000]})
        return tag(agent, events)

    if kind == "error":
        message = obj.get("message") or obj.get("error") or "Error"
        events.append({"type": "log", "text": str(message)[:2000]})
        return tag(agent, events)

    if kind == "stream_event":
        inner = obj.get("event") if isinstance(obj.get("event"), dict) else {}
        delta = inner.get("delta") if isinstance(inner.get("delta"), dict) else {}
        if delta.get("type") in ("thinking_delta", "reasoning_delta"):
            thought = absorb(state, "thinking", str(delta.get("thinking") or delta.get("text") or ""))
            if thought:
                events.append(thought)
        elif delta.get("type") in ("text_delta", "output_text_delta"):
            answer = absorb(state, "answer", str(delta.get("text") or ""))
            if answer:
                events.append(answer)
        elif inner.get("type") == "content_block_start":
            block = inner.get("content_block") if isinstance(inner.get("content_block"), dict) else {}
            if block.get("type") == "tool_use":
                events.append({"type": "tool", "name": str(block.get("name") or "tool")[:80], "status": "running"})
        return tag(agent, events)

    if kind == "assistant":
        message = obj.get("message") if isinstance(obj.get("message"), dict) else {}
        blocks = message.get("content") if isinstance(message.get("content"), list) else []
        for block in blocks:
            if not isinstance(block, dict):
                continue
            block_type = block.get("type")
            if block_type in ("thinking", "reasoning", "redacted_thinking"):
                thought = absorb(state, "thinking", str(block.get("thinking") or block.get("text") or ""))
                if thought:
                    events.append(thought)
            elif block_type == "text":
                answer = absorb(state, "answer", str(block.get("text") or ""))
                if answer:
                    events.append(answer)
            elif block_type == "tool_use":
                events.append({"type": "tool", "name": str(block.get("name") or "tool")[:80], "status": "running"})
        return tag(agent, events)

    if kind in ("thinking", "reasoning", "thought"):
        text = str(obj.get("text") or obj.get("thinking") or obj.get("delta") or "")
        thought = absorb(state, "thinking", text)
        if thought:
            events.append(thought)
        return tag(agent, events)

    if kind == "tool_call":
        status = "done" if obj.get("subtype") == "completed" else "running"
        name = tool_label(obj.get("tool_call") if isinstance(obj.get("tool_call"), dict) else obj)
        events.append({"type": "tool", "name": name, "status": status})
        return tag(agent, events)

    if kind in ("item.started", "item.delta", "item.completed", "item.updated"):
        item = obj.get("item") if isinstance(obj.get("item"), dict) else {}
        item_type = str(item.get("type") or obj.get("item_type") or "")
        delta = obj.get("delta")
        text = str(item.get("text") or (delta if isinstance(delta, str) else "") or "")
        if "reason" in item_type:
            thought = absorb(state, "thinking", text)
            if thought:
                events.append(thought)
        elif item_type in ("agent_message", "message", "output_text"):
            answer = absorb(state, "answer", text)
            if answer:
                events.append(answer)
        elif item_type in ("command_execution", "mcp_tool_call", "tool_call", "web_search"):
            status = "done" if kind == "item.completed" else "running"
            name = str(item.get("command") or item.get("tool") or item.get("name") or item_type)[:80]
            events.append({"type": "tool", "name": name, "status": status})
        return tag(agent, events)

    if kind in ("result", "turn.completed"):
        if obj.get("is_error") or obj.get("subtype") in ("error", "cancelled") or obj.get("status") == "error":
            state["failed"] = True
            message = obj.get("result") or obj.get("error") or "The agent stopped with an error."
            events.append({"type": "log", "text": str(message)[:4000]})
        else:
            final = obj.get("result")
            if isinstance(final, str) and final.strip() and not state.get("answer"):
                answer = absorb(state, "answer", final)
                if answer:
                    events.append(answer)
        total = usage_total(obj)
        if total is not None:
            state["official"] = total
            events.append({"type": "usage_raw", "total": total})
        return tag(agent, events)

    if obj.get("error"):
        events.append({"type": "log", "text": str(obj.get("error"))[:2000]})
    return tag(agent, events)


def parse_antigravity(obj: dict, state: dict) -> list[dict]:
    events: list[dict] = []
    kind = obj["event"]
    if kind == "init":
        init = obj.get("init") if isinstance(obj.get("init"), dict) else {}
        if init.get("model"):
            events.append({"type": "meta", "model": str(init["model"])})
        return events
    if kind == "step_update":
        step = obj.get("step_update") if isinstance(obj.get("step_update"), dict) else {}
        step_type = step.get("step_type")
        if step_type == "agent_response":
            text = str(step.get("text_delta") or "")
            if text:
                if state.get("answer") and state.get("agy_step") != step.get("step_index"):
                    text = "\n\n" + text
                state["agy_step"] = step.get("step_index")
                state["answer"] = state.get("answer", "") + text
                events.append({"type": "answer", "mode": "append", "text": text})
        elif step_type == "tool":
            info = step.get("tool_info") if isinstance(step.get("tool_info"), dict) else {}
            params = info.get("parameters") if isinstance(info.get("parameters"), dict) else {}
            name = str(params.get("ToolName") or step.get("tool_name") or info.get("name") or "tool")[:80]
            events.append({"type": "tool", "name": name, "status": "done" if step.get("state") == "DONE" else "running"})
            error = info.get("error")
            if isinstance(error, dict) and error.get("message"):
                events.append({"type": "log", "text": f"{name}: {error['message']}"[:2000]})
        usage = step.get("usage") if isinstance(step.get("usage"), dict) else None
        if usage:
            context = context_used(usage)
            if context:
                state["official"] = context
                events.append({"type": "usage_raw", "total": context})
        return events
    if kind == "result":
        result = obj.get("result") if isinstance(obj.get("result"), dict) else {}
        if result.get("status") != "SUCCESS":
            state["failed"] = True
            message = result.get("error") or f"Gemini stopped with status {result.get('status') or 'unknown'}."
            events.append({"type": "log", "text": str(message)[:4000]})
        elif result.get("response") and not state.get("answer"):
            answer = absorb(state, "answer", str(result["response"]))
            if answer:
                events.append(answer)
        if state.get("official") is None:
            total = usage_total(result)
            if total is not None:
                state["official"] = total
                events.append({"type": "usage_raw", "total": total})
    return events


def tag(agent: str, events: list[dict]) -> list[dict]:
    for event in events:
        event["agent"] = agent
    return events


def short_pointer(agent: str, prompt_path: Path, images: list[str] | None) -> str:
    text = (
        f"Read and follow every line of {prompt_path}. That file is your complete task for this Roblox place."
    )
    if images:
        text += " Open every reference image listed in that file and use it as the visual reference."
    return text


def agent_env() -> dict:
    env = os.environ.copy()
    env["NO_COLOR"] = "1"
    env["FORCE_COLOR"] = "0"
    env.setdefault("NODE_COMPILE_CACHE", str(Path(os.environ.get("LOCALAPPDATA", "")) / "cursor-compile-cache"))
    return env


def trust_antigravity() -> None:
    home = Path(os.environ.get("USERPROFILE", ""))
    if not home.parts:
        return
    path = home / ".gemini" / "antigravity-cli" / "settings.json"
    try:
        data = json.loads(path.read_text(encoding="utf-8")) if path.is_file() else {}
    except (OSError, json.JSONDecodeError):
        data = {}
    if not isinstance(data, dict):
        return
    trusted = data.get("trustedWorkspaces")
    if not isinstance(trusted, list):
        trusted = []
    folder = str(ROOT)
    if folder in trusted:
        return
    trusted.append(folder)
    data["trustedWorkspaces"] = trusted
    try:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
    except OSError:
        pass


STUDIO_MCP_SHELL = r"cd /d %LOCALAPPDATA%\Roblox && .\mcp.bat"


def write_studio_mcp_files() -> None:
    payload = {
        "mcpServers": {
            "Roblox_Studio": {
                "command": "cmd.exe",
                "args": ["/c", STUDIO_MCP_SHELL],
            }
        }
    }
    text = json.dumps(payload, indent=2) + "\n"
    for path in (MCP_FILE, ROOT / ".cursor" / "mcp.json", ROOT / ".agents" / "mcp_config.json"):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
    codex = ROOT / ".codex" / "config.toml"
    codex.parent.mkdir(parents=True, exist_ok=True)
    codex.write_text(
        "# ChatGPT reads this when it runs in this folder, so a copied game still reaches Roblox Studio.\n\n"
        "[mcp_servers.Roblox_Studio]\n"
        'command = "cmd.exe"\n'
        "args = [\"/c\", 'cd /d %LOCALAPPDATA%\\Roblox && .\\mcp.bat']\n",
        encoding="utf-8",
    )
    settings = ROOT / ".claude" / "settings.json"
    current: dict = {}
    if settings.is_file():
        try:
            loaded = json.loads(settings.read_text(encoding="utf-8"))
            if isinstance(loaded, dict):
                current = loaded
        except (OSError, json.JSONDecodeError):
            current = {}
    current["enableAllProjectMcpServers"] = True
    settings.parent.mkdir(parents=True, exist_ok=True)
    settings.write_text(json.dumps(current, indent=2) + "\n", encoding="utf-8")


def approve_claude_project_mcp() -> None:
    path = Path(os.environ.get("USERPROFILE", "")) / ".claude.json"
    if not path.is_file():
        return
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return
    if not isinstance(data, dict):
        return
    projects = data.get("projects")
    if not isinstance(projects, dict):
        projects = {}
        data["projects"] = projects
    keys: list[str] = []
    for key in projects:
        try:
            if Path(str(key)).resolve() == ROOT.resolve():
                keys.append(str(key))
        except OSError:
            continue
    slash = str(ROOT).replace("\\", "/")
    if slash not in keys:
        keys.append(slash)
    for key in keys:
        entry = projects.get(key)
        if not isinstance(entry, dict):
            entry = {}
            projects[key] = entry
        enabled = entry.get("enabledMcpjsonServers")
        if not isinstance(enabled, list):
            enabled = []
        if "Roblox_Studio" not in enabled:
            enabled.append("Roblox_Studio")
        entry["enabledMcpjsonServers"] = enabled
        disabled = entry.get("disabledMcpjsonServers")
        if isinstance(disabled, list):
            entry["disabledMcpjsonServers"] = [name for name in disabled if name != "Roblox_Studio"]
    try:
        path.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
    except OSError:
        pass


def connect_claude_studio() -> str:
    """Register Claude's Studio server with the command that stays attached.

    The project file used to launch a relative studio-mcp.bat. Claude leaves that
    server unapproved, and the bat exits when the working folder is not this game,
    which closes the link even while Studio's own MCP switch is on.
    """
    try:
        write_studio_mcp_files()
    except OSError:
        pass
    approve_claude_project_mcp()
    exe = find_claude()
    if not exe:
        return "Claude is not installed."
    run_tool([exe, "mcp", "remove", "Roblox_Studio", "-s", "local"], timeout=30)
    code, raw = run_tool([
        exe, "mcp", "add", "--transport", "stdio", "Roblox_Studio", "--",
        "cmd.exe", "/c", STUDIO_MCP_SHELL,
    ], timeout=40)
    approve_claude_project_mcp()
    detail = (raw or "").strip()
    if code != 0 and "already exists" not in detail.lower():
        return detail or "Claude could not register Roblox Studio."
    return ""


def launch_agent(agent: str, prompt: str, images: list[str] | None = None, model: str = "") -> subprocess.Popen:
    with LOCK:
        argv = list(STATE["agents"][agent].get("argv") or [])
    if not argv:
        raise RuntimeError(f"{LABELS[agent]} is not on this PC.")
    env = agent_env()
    LOGS.mkdir(parents=True, exist_ok=True)
    prompt_path = LOGS / f"current-prompt-{agent}.txt"
    prompt_path.write_text(prompt, encoding="utf-8")
    common = {
        "stdout": subprocess.PIPE,
        "stderr": subprocess.STDOUT,
        "creationflags": CREATE_NO_WINDOW,
        "env": env,
    }
    if agent == "claude":
        claude_prompt = prompt if len(prompt) <= 7000 else short_pointer(agent, prompt_path, images)
        args = [
            *argv,
            "--dangerously-skip-permissions",
            "--verbose",
            "--output-format", "stream-json",
            "--include-partial-messages",
        ]
        if model and model != "default":
            args.extend(["--model", model])
        args.extend(["-p", claude_prompt])
        return popen_tool(args, stdin=subprocess.DEVNULL, **common)
    if agent == "gpt":
        args = [
            *argv, "exec", "--json", "--color", "never", "--skip-git-repo-check", "--trust",
            "-c", 'approval_policy="never"',
            "--sandbox", "danger-full-access",
            "-C", str(ROOT),
        ]
        if model:
            args.extend(["-m", model])
        for image in images or []:
            args.extend(["--image", image])
        args.append("-")
        proc = popen_tool(args, stdin=subprocess.PIPE, **common)

        def feed() -> None:
            try:
                if proc.stdin:
                    proc.stdin.write(prompt.encode("utf-8"))
                    proc.stdin.close()
            except OSError:
                pass

        threading.Thread(target=feed, daemon=True).start()
        return proc
    if agent == "gemini":
        trust_antigravity()
        args = [*argv, "--output-format", "stream-json", "--dangerously-skip-permissions"]
        if model:
            args.extend(["--model", model])
        args.extend(["-p", short_pointer(agent, prompt_path, images)])
        return popen_tool(args, stdin=subprocess.DEVNULL, **common)
    env["CURSOR_INVOKED_AS"] = "agent"
    one_line = (
        f"ROLE: review. Open {prompt_path} and follow every line. "
        "Only flag suspicious parts of the builder's thinking. "
        "Do not edit files, do not use Studio, and do not carry out the user's build request."
    )
    args = [
        *argv, "--print", "--output-format", "stream-json", "--stream-partial-output",
        "--trust", "--force", "--approve-mcps", "--workspace", str(ROOT),
    ]
    if model:
        args.extend(["--model", model])
    args.append(one_line)
    return popen_tool(args, stdin=subprocess.DEVNULL, **common)


def stream_process(agent: str, proc: subprocess.Popen, emit, tick, limit: int) -> dict:
    state = {"thinking": "", "answer": "", "log": "", "chars": 0, "last_mark": 0, "official": None, "failed": False}
    CURRENT["proc"] = proc
    buffer = b""
    assert proc.stdout is not None

    def handle(event: dict) -> None:
        if event["type"] == "usage_raw":
            emit_usage(agent, event["total"], False, emit, limit)
            return
        if event["type"] == "log":
            state["log"] = (state["log"] + event.get("text", "") + "\n")[-12000:]
        if event["type"] in ("thinking", "answer"):
            state["chars"] = len(state.get("thinking", "")) + len(state.get("answer", ""))
        emit(event)

    while True:
        if CANCEL.is_set():
            kill_proc(proc)
            break
        chunk = proc.stdout.read(4096)
        if not chunk:
            break
        buffer += chunk
        while b"\n" in buffer:
            raw, buffer = buffer.split(b"\n", 1)
            line = raw.decode("utf-8", "replace").rstrip("\r")
            for event in parse_line(agent, line, state):
                handle(event)
            tick()
    if buffer.strip():
        for event in parse_line(agent, buffer.decode("utf-8", "replace"), state):
            handle(event)
    proc.wait()
    CURRENT["proc"] = None
    if state.get("official") is not None:
        emit_usage(agent, int(state["official"]), False, emit, limit)
    state["code"] = proc.returncode
    return state


def emit_usage(agent: str, total: int, estimated: bool, emit, limit: int | None = None) -> None:
    emit({
        "type": "usage",
        "agent": agent,
        "total": int(total),
        "limit": int(limit or LIMITS[agent]),
        "estimated": estimated,
    })


def write_message(title: str) -> Path:
    LOGS.mkdir(parents=True, exist_ok=True)
    path = LOGS / "commit-msg.txt"
    path.write_text(title + "\n", encoding="utf-8")
    return path


GITHUB_FILE_LIMIT = 100 * 1024 * 1024


def big_files() -> list[Path]:
    found = []
    skip_dirs = {".git", "logs", "problems", "__pycache__", "node_modules"}
    for dirpath, dirnames, filenames in os.walk(ROOT):
        dirnames[:] = [name for name in dirnames if name not in skip_dirs]
        for name in filenames:
            path = Path(dirpath) / name
            try:
                if path.stat().st_size < GITHUB_FILE_LIMIT:
                    continue
            except OSError:
                continue
            rel = path.relative_to(ROOT).as_posix()
            if git_bin() and git("check-ignore", "-q", "--", rel).returncode == 0:
                continue
            found.append(path)
    return found


def ensure_lfs(paths: list[Path]) -> str:
    if git("lfs", "version").returncode != 0:
        names = ", ".join(path.name for path in paths[:3])
        return f"Install Git LFS, then run the prompt again. {names} is over GitHub's 100 MB file limit."
    git("lfs", "install", "--local")
    patterns: list[str] = []
    for path in paths:
        suffix = path.suffix.lower()
        pattern = f"*{suffix}" if suffix in (".rbxl", ".rbxlx") else path.relative_to(ROOT).as_posix()
        if pattern not in patterns:
            patterns.append(pattern)
    attr_path = ROOT / ".gitattributes"
    text = attr_path.read_text(encoding="utf-8") if attr_path.is_file() else ""
    kept = []
    for line in text.splitlines():
        head = line.split()[0] if line.split() else ""
        if head not in patterns:
            kept.append(line)
    for pattern in patterns:
        kept.append(f"{pattern} filter=lfs diff=lfs merge=lfs -text")
    attr_path.write_text("\n".join(kept).rstrip() + "\n", encoding="utf-8")
    return ""


def git_locked(detail: str) -> bool:
    text = detail.lower()
    return "permission denied" in text or "being used by another process" in text or "index.lock" in text or "unable to unlink" in text


def publish(agent: str, user_text: str, emit) -> str:
    if not git_bin():
        emit({"type": "git", "agent": agent, "text": "Git is not installed, so this was not pushed."})
        return "nogit"
    identity = read_identity()
    if not identity["ready"]:
        emit({"type": "git", "agent": agent, "text": "Git needs a name and email before it can push."})
        return "error"
    ensure_repo()
    ensure_remote(read_github())
    label = LABELS[agent]
    title = f"{label}: {commit_summary(user_text)}"
    stamp = time.strftime("%Y%m%d-%H%M%S")
    branch = f"agent/{agent}/{stamp}"
    first = not has_ref("HEAD")
    if first and has_ref("origin/main"):
        kind, detail = attach_main()
        if kind == "error":
            text = "Could not attach main to GitHub, so this commit was not created."
            if detail:
                text = f"{text} {detail[:240]}"
            emit({"type": "git", "agent": agent, "text": text})
            return "error"
        first = False
    if first:
        made = git("checkout", "-B", "main")
        if made.returncode != 0:
            detail = (made.stderr or made.stdout or "").strip()
            text = "Could not create main, so this commit was not created."
            if detail:
                text = f"{text} {detail[:240]}"
            emit({"type": "git", "agent": agent, "text": text})
            return "error"
    else:
        if git("checkout", "main").returncode != 0:
            emit({"type": "git", "agent": agent, "text": "Could not return to main, so this commit was not created."})
            return "error"
        if git("checkout", "-b", branch).returncode != 0:
            emit({"type": "git", "agent": agent, "text": f"Could not create {branch}."})
            return "error"
    oversized = big_files()
    if oversized:
        lfs_error = ensure_lfs(oversized)
        if lfs_error:
            emit({"type": "git", "agent": agent, "text": lfs_error})
            return "error"
    added = git("add", "-A")
    if added.returncode != 0:
        detail = (added.stderr or added.stdout or "Git could not add the files.").strip()
        if git_locked(detail):
            detail = "Close Studio, then run the prompt again. The place file is locked."
        emit({"type": "git", "agent": agent, "text": detail[:500]})
        return "error"
    pending = git("status", "--porcelain").stdout.strip()
    if not pending:
        if not first:
            git("checkout", "main")
            git("branch", "-D", branch)
        emit({"type": "git", "agent": agent, "text": f"{label} did not change any files."})
        return "empty"
    message = write_message(title)
    committed = git("commit", "-F", str(message))
    if committed.returncode != 0:
        detail = (committed.stderr or committed.stdout or "Git could not create the commit.").strip()
        emit({"type": "git", "agent": agent, "text": detail[:500]})
        return "error"
    if not first:
        if git("checkout", "main").returncode != 0:
            emit({"type": "git", "agent": agent, "text": "The commit exists, but main could not be checked out."})
            return "error"
        merge_message = write_message(title)
        merged = git("merge", "--no-ff", branch, "-F", str(merge_message))
        if merged.returncode != 0:
            git("merge", "--abort")
            emit({"type": "git", "agent": agent, "text": f"main could not take {branch}. The commit stays on {branch}."})
            return "error"
    else:
        git("branch", branch)
    emit({"type": "git", "agent": agent, "text": f"Committed {label} on {branch}."})
    return "committed"


def push_github(agent: str, emit) -> bool:
    url = read_github()
    if not url:
        emit({"type": "git", "agent": agent, "text": "Committed on this PC. Paste the GitHub clone link into the left panel to push."})
        return True
    ensure_remote(url)
    git("checkout", "main")
    pushed = git("push", "-u", "origin", "main", timeout=90)
    if pushed.returncode != 0:
        pulled = git("pull", "--no-edit", "origin", "main", timeout=90)
        if pulled.returncode != 0:
            git("merge", "--abort")
            emit({"type": "git", "agent": agent, "text": "Someone else pushed to main. Close Studio, download main, open the place again, then run this prompt again."})
            return False
        pushed = git("push", "origin", "main", timeout=90)
        if pushed.returncode != 0:
            emit({"type": "git", "agent": agent, "text": "The commits are on this PC. The push to main failed."})
            return False
    refs = git("for-each-ref", "--format=%(refname:short)", "refs/heads/agent")
    for branch in refs.stdout.splitlines():
        branch = branch.strip()
        if not branch:
            continue
        branch_push = git("push", "-u", "origin", branch, timeout=90)
        if branch_push.returncode != 0:
            emit({"type": "git", "agent": agent, "text": f"main is on GitHub. {branch} stayed on this PC."})
    emit({"type": "git", "agent": agent, "text": "Pushed main and the agent branches."})
    return True


MINOR_LINES = 20
PLACE_DRIFT = 0.02
PLACE_SUFFIXES = (".rbxl", ".rbxlx")


def count_lines(path: Path) -> int:
    try:
        with path.open("rb") as handle:
            return sum(1 for _ in handle)
    except OSError:
        return 0


def change_report() -> dict:
    files = []
    text_lines = 0
    for line in git("status", "--porcelain", "-uall").stdout.splitlines():
        if len(line) < 4:
            continue
        code, path = line[:2], line[3:].strip().strip('"')
        if " -> " in path:
            path = path.split(" -> ", 1)[1]
        entry = {"path": path, "detail": "", "major": False}
        is_place = Path(path).suffix.lower() in PLACE_SUFFIXES
        if code == "??":
            if is_place:
                entry.update(detail="new place file", major=True)
            else:
                lines = count_lines(ROOT / path)
                text_lines += lines
                entry.update(detail=f"new file, {lines} lines", major=lines > MINOR_LINES)
        elif "D" in code:
            entry.update(detail="deleted", major=True)
        elif is_place:
            old = git("cat-file", "-s", f"HEAD:{path}").stdout.strip()
            try:
                new = (ROOT / path).stat().st_size
            except OSError:
                new = 0
            if old.isdigit() and int(old):
                drift = abs(new - int(old)) / int(old)
                entry.update(detail=f"place file saved again, size changed {drift:.1%}", major=drift > PLACE_DRIFT)
            else:
                entry.update(detail="place file changed", major=True)
        else:
            numstat = git("diff", "-w", "--numstat", "HEAD", "--", path).stdout.split()
            if len(numstat) >= 2 and numstat[0].isdigit() and numstat[1].isdigit():
                added, removed = int(numstat[0]), int(numstat[1])
                text_lines += added + removed
                entry.update(
                    detail="only spacing changed" if added + removed == 0 else f"{added} lines added, {removed} removed",
                    major=added + removed > MINOR_LINES,
                )
            elif numstat:
                entry.update(detail="binary file changed", major=True)
            else:
                entry.update(detail="only spacing changed")
        files.append(entry)
    ahead = 0
    if has_ref("origin/main") and has_ref("HEAD"):
        counted = git("rev-list", "--count", "origin/main..HEAD").stdout.strip()
        ahead = int(counted) if counted.isdigit() else 0
    major = ahead > 0 or text_lines > MINOR_LINES * 2 or any(entry["major"] for entry in files)
    return {"files": files, "ahead": ahead, "major": major}


def pull_latest(action: str) -> dict:
    if not git_bin():
        return {"ok": False, "message": "Git is not installed."}
    url = read_github()
    if not url:
        return {"ok": False, "message": "Paste the GitHub clone link on the left first."}
    if not RUN_LOCK.acquire(blocking=False):
        return {"ok": False, "message": "Wait for the prompt to finish, then pull."}
    try:
        return pull_inner(action, url)
    except Exception as exc:
        path = write_problem("pull from GitHub", traceback.format_exc(), {"prompt": "Pull button", "mode": action})
        return {"ok": False, "message": f"The pull failed: {exc}. The details are in problems/{path.name}."}
    finally:
        RUN_LOCK.release()


def pull_inner(action: str, url: str) -> dict:
    ensure_remote(url)
    if git("fetch", "origin", timeout=90).returncode != 0:
        return {"ok": False, "message": "Could not reach GitHub. Check the link and your connection."}
    if not has_ref("origin/main"):
        return {"ok": False, "message": "GitHub has no main yet. Send a prompt first to create it."}
    if not has_ref("HEAD"):
        kind, detail = attach_main()
        if kind == "error":
            message = "Files in this folder clash with GitHub main. Clone the repository into a new folder instead."
            if detail and "would be overwritten" not in detail.lower() and "already exists" not in detail.lower():
                message = detail[:300]
            return {"ok": False, "message": message}
        if kind == "checked-out":
            return {"ok": True, "message": "Downloaded main from GitHub."}
        return {"ok": True, "message": "Linked main to GitHub without replacing the files already in this folder."}
    report = change_report()
    incoming = git("diff", "--name-only", "HEAD", "origin/main").stdout.splitlines()
    touches_place = any(Path(name).suffix.lower() in PLACE_SUFFIXES for name in incoming) or any(
        Path(entry["path"]).suffix.lower() in PLACE_SUFFIXES for entry in report["files"]
    )
    if touches_place and studio_count() >= 1:
        return {"ok": False, "message": "Close Studio first. The pull changes the place file, and Studio would save over it."}
    stamp = time.strftime("%Y%m%d-%H%M%S")
    notes = []
    if report["files"] or report["ahead"]:
        if action == "check" and report["major"]:
            return {
                "ok": False,
                "decision": True,
                "files": report["files"],
                "ahead": report["ahead"],
                "message": "This folder has changes that look like real work. Keep them, or delete them and pull?",
            }
        if action == "keep":
            identity = read_identity()
            if not identity["ready"]:
                return {"ok": False, "message": "Add a Git name and email on the left before keeping these changes."}
            if git("rev-parse", "--abbrev-ref", "HEAD").stdout.strip() != "main" and git("checkout", "main").returncode != 0:
                return {"ok": False, "message": "Could not switch to main, so nothing was pulled."}
            if report["files"]:
                git("add", "-A")
                message = write_message("Keep local changes before pulling main")
                committed = git("commit", "-F", str(message))
                if committed.returncode != 0:
                    detail = (committed.stderr or committed.stdout).strip()
                    return {"ok": False, "message": f"Git could not commit these changes. {detail[:300]}"}
            merged = git("pull", "--no-edit", "origin", "main", timeout=90)
            if merged.returncode != 0:
                git("merge", "--abort")
                path = write_problem(
                    "keep changes and pull",
                    (merged.stderr or merged.stdout or "").strip(),
                    {"prompt": "Pull button", "mode": "keep"},
                )
                return {
                    "ok": False,
                    "message": f"Your changes are committed on this PC, but they clash with GitHub main. Details are in problems/{path.name}.",
                }
            pushed = git("push", "-u", "origin", "main", timeout=90)
            if pushed.returncode != 0:
                return {"ok": False, "message": "Your changes are kept and main is pulled, but the push to GitHub failed."}
            return {"ok": True, "message": "Kept your changes, pushed them to GitHub, and pulled main."}
        if report["files"]:
            stashed = git("stash", "push", "--include-untracked", "-m", f"Dashboard pull {stamp}")
            if stashed.returncode != 0:
                return {"ok": False, "message": "Git could not set these changes aside, so nothing was pulled."}
            names = ", ".join(entry["path"] for entry in report["files"][:4])
            more = len(report["files"]) - 4
            notes.append(f"Removed {'minor ' if not report['major'] else ''}changes to {names}" + (f" and {more} more" if more > 0 else "") + ".")
        if report["ahead"]:
            git("branch", f"backup/before-pull-{stamp}")
            notes.append(f"Set aside {report['ahead']} local commit(s) on backup/before-pull-{stamp}.")
    if git("rev-parse", "--abbrev-ref", "HEAD").stdout.strip() != "main":
        if git("checkout", "main").returncode != 0:
            git("checkout", "-B", "main", "origin/main")
    before = git("rev-parse", "HEAD").stdout.strip()
    if report["ahead"] and action != "keep":
        pulled = git("reset", "--hard", "origin/main")
    else:
        pulled = git("pull", "--ff-only", "origin", "main", timeout=90)
        if pulled.returncode != 0:
            pulled = git("pull", "--no-edit", "origin", "main", timeout=90)
            if pulled.returncode != 0:
                git("merge", "--abort")
    if pulled.returncode != 0:
        detail = (pulled.stderr or pulled.stdout or "").strip()
        if git_locked(detail):
            return {"ok": False, "message": "Close Studio, then pull again. The place file is locked."}
        path = write_problem("pull from GitHub", detail, {"prompt": "Pull button", "mode": action})
        return {"ok": False, "message": f"main did not download. Details are in problems/{path.name}."}
    after = git("rev-parse", "HEAD").stdout.strip()
    if before == after:
        notes.insert(0, "Already up to date with GitHub main.")
    elif not git("rev-list", "--count", f"{before}..{after}").stdout.strip().strip("0"):
        notes.insert(0, "This folder now matches GitHub main.")
    else:
        counted = git("rev-list", "--count", f"{before}..{after}").stdout.strip() or "new"
        notes.insert(0, f"Pulled {counted} new commit(s) from GitHub main.")
        if touches_place:
            notes.append("Open the place file in Studio to see the pulled world.")
    return {"ok": True, "message": " ".join(notes)}


def pull_review() -> dict:
    if not git_bin():
        return {"ok": True, "decision": False, "message": "Git is not installed."}
    url = read_github()
    if not url:
        return {"ok": True, "decision": False, "message": "No GitHub link is saved."}
    if not (ROOT / ".git").exists() or not has_ref("HEAD"):
        return {"ok": True, "decision": False, "message": "Nothing is committed on this PC yet."}
    ensure_remote(url)
    if git("fetch", "origin", timeout=60).returncode != 0:
        return {"ok": False, "decision": False, "message": "Could not reach GitHub to refresh."}
    report = change_report()
    if report["ahead"] or report["major"]:
        return {
            "ok": False,
            "decision": True,
            "files": report["files"],
            "ahead": report["ahead"],
            "message": "This folder has changes that look like real work. Keep them, or delete them and pull?",
        }
    if report["files"]:
        return {"ok": True, "decision": False, "message": "Only small uncommitted edits are left. Pull from GitHub if you want those set aside."}
    return {"ok": True, "decision": False, "message": "This folder matches GitHub."}


def acquire_lock() -> bool:
    LOGS.mkdir(parents=True, exist_ok=True)
    path = LOGS / "agent.lock"
    if path.exists():
        text = path.read_text(encoding="utf-8", errors="replace").strip().split()
        pid = int(text[0]) if text and text[0].isdigit() else 0
        age = time.time() - path.stat().st_mtime
        if pid_alive(pid) and age < 45 * 60 and pid != os.getpid():
            return False
    path.write_text(f"{os.getpid()} {time.time()}\n", encoding="utf-8")
    return True


def release_lock() -> None:
    path = LOGS / "agent.lock"
    if path.exists():
        path.unlink(missing_ok=True)


class Cancelled(Exception):
    pass


USER_ACTION = re.compile(
    r"\b(close|drop one|keep one|sign in|add a git name|paste the github|press pull|install git lfs|turn on enable studio|trust prompt)\b",
    re.I,
)
AGENT_STUCK = re.compile(
    r"connection closed"
    r"|studio connection failed"
    r"|could not (connect|reach)"
    r"|no way to reach"
    r"|save_place wasn.?t run"
    r"|mcp.{0,40}(fail|closed|error|unavailable|disconnect)",
    re.I,
)
LEADER_RULES = (
    ("claude", r"claude|opus|sonnet|haiku|fable"),
    ("gpt", r"chatgpt|chat gpt|codex|gpt|astra|sol"),
    ("gemini", r"gemini|antigravity|hydrogen"),
)
UPLOAD_BLOCK = re.compile(
    r"(upload|asset|mesh|image|decal|texture|publish).{0,120}(permission|universe|unauthorized|not authorized|forbidden)"
    r"|(permission|universe|unauthorized).{0,120}(upload|asset|mesh|image|decal)"
    r"|open_cloud_invoke|no universe|universe id",
    re.I | re.S,
)
TRUST_BLOCK = re.compile(r"has not been trusted|trust this folder|folder is not trusted|workspace is not trusted", re.I)


def clip(text: str, size: int) -> str:
    text = (text or "").strip()
    return text if len(text) <= size else "…" + text[-size:]


def problem_slug(text: str) -> str:
    return re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")[:40] or "problem"


def write_problem(stage: str, error: str, run: dict, details: dict | None = None) -> Path:
    PROBLEMS.mkdir(parents=True, exist_ok=True)
    path = PROBLEMS / f"{time.strftime('%Y%m%d-%H%M%S')}-{problem_slug(stage)}.txt"
    details = details or {}
    place = find_place()
    port = rojo_port(ROOT.name)
    lines = [
        "Problem report",
        "",
        f"Time: {now_iso()}",
        f"Step: {stage}",
        f"Prompt: {run.get('prompt', '')}",
        f"Run with: {run.get('mode', '')}",
    ]
    if details.get("agent"):
        lines.append(f"Agent: {LABELS.get(details['agent'], details['agent'])}")
    if details.get("model"):
        lines.append(f"Model: {details['model']}")
    lines += ["", "What failed:", error.strip() or "(no message)"]
    for key, title, size in (
        ("thinking", "Last thinking", 6000),
        ("answer", "Last answer", 4000),
        ("log", "Program output", 4000),
    ):
        if details.get(key):
            lines += ["", f"{title}:", clip(details[key], size)]
    if not git_bin():
        status = "Git is not installed."
    elif not (ROOT / ".git").exists():
        status = "This folder is not a git repository yet."
    else:
        status = git("status", "--short").stdout.strip() or "(clean)"
    lines += [
        "",
        "Folder state:",
        f"Place file: {place.name if place else 'none'}",
        f"Studio windows: {studio_count()}",
        f"Rojo port {port}: {'listening' if port_open(port) else 'not listening'}",
        "Git status:",
        clip(status, 2000),
        "",
    ]
    path.write_text("\n".join(lines), encoding="utf-8")
    return path


def append_problem(path: Path, text: str) -> None:
    try:
        with path.open("a", encoding="utf-8") as handle:
            handle.write("\n" + text.strip() + "\n")
    except OSError:
        pass


def grok_review_task(label: str, stage: str, thinking: str, answer: str, log: str) -> str:
    return (
        "ROLE: review\n"
        "You are Grok. You only review a builder's thinking. "
        "Claude, ChatGPT, or Gemini already has the user's request. You do not run it, build it, or fix the game.\n"
        f"Builder: {label}\n"
        f"Stage: {stage}\n\n"
        "Read the thinking, the answer, and the program output. Flag anything suspicious: "
        "a Studio connection that closed, a claim that the place changed when save_place was not run, "
        "an error treated as success, or a result that does not match what the builder said it did.\n\n"
        "Do not edit files. Do not use the terminal to change anything. Do not use Roblox Studio. "
        "Do not commit. Do not carry out the user's prompt.\n\n"
        "If nothing looks suspicious, the last line of your answer must be exactly: FLAGS: none\n"
        "Otherwise list the flags in a few sentences, and do not include the line FLAGS: none.\n\n"
        f"## Thinking\n{clip(thinking, 8000) or '(none)'}\n\n"
        f"## Answer\n{clip(answer, 6000) or '(none)'}\n\n"
        f"## Program output\n{clip(log, 4000) or '(none)'}\n"
    )


def preferred_leader(prompt: str) -> str | None:
    text = prompt or ""
    found: list[tuple[int, str]] = []
    for agent, names in LEADER_RULES:
        pattern = re.compile(
            rf"\b(?:have|let|make|want|ask)?\s*(?:{names})\b(?:\s+\w+){{0,6}}\s+(?:to\s+)?(?:go|goes|run|runs|start|starts|work|works|be)\s+first\b"
            rf"|\b(?:start|begin|lead)\s+with\s+(?:{names})\b"
            rf"|\b(?:{names})\s+first\b"
            rf"|\bfirst,?\s+(?:use|run|have|let|with)\s+(?:{names})\b",
            re.I,
        )
        match = pattern.search(text)
        if match:
            found.append((match.start(), agent))
    if not found:
        return None
    found.sort()
    return found[0][1]


def mentioned_agents(prompt: str) -> list[str]:
    found = []
    for agent, names in LEADER_RULES:
        if re.search(rf"\b(?:{names})\b", prompt or "", re.I):
            found.append(agent)
    return found


ONLY_PHRASES = (
    r"\bonly\s+(?:use\s+|run\s+|with\s+)?(?:{names})\b",
    r"\bjust\s+(?:use\s+|run\s+|with\s+)?(?:{names})\b",
    r"\buse\s+only\s+(?:{names})\b",
    r"\b(?:{names})\s+only\b",
)
SKIP_PHRASES = (
    r"\bskip\s+(?:{names})\b",
    r"\bwithout\s+(?:{names})\b",
    r"\b(?:don't|do not|dont)\s+(?:use|run|include)\s+(?:{names})\b",
    r"\bleave\s+out\s+(?:{names})\b",
    r"\bleave\s+(?:{names})\s+out\b",
    r"\b(?:all|everyone|both)\s+except\s+(?:{names})\b",
)
LAST_PHRASES = (
    r"\b(?:{names})\s+(?:go|goes|run|runs|be)\s+last\b",
    r"\b(?:{names})\s+last\b",
    r"\blast,?\s+(?:use|run|with)\s+(?:{names})\b",
)


def named_agents(prompt: str, templates: tuple[str, ...]) -> list[str]:
    found: list[tuple[int, str]] = []
    for agent, names in LEADER_RULES:
        for template in templates:
            for match in re.finditer(template.format(names=names), prompt or "", re.I):
                found.append((match.start(), agent))
    found.sort()
    seen = []
    for _, agent in found:
        if agent not in seen:
            seen.append(agent)
    return seen


def agent_from_name(word: str) -> str | None:
    text = re.sub(r"\s+", " ", (word or "").strip().lower())
    for agent, names in LEADER_RULES:
        if re.fullmatch(names, text, re.I):
            return agent
    return None


def then_order(prompt: str) -> list[str]:
    parts = []
    for _, names in LEADER_RULES:
        parts.extend(names.split("|"))
    parts.sort(key=len, reverse=True)
    name = "|".join(re.escape(part) for part in parts)
    chain = re.compile(rf"\b(?:{name})\b(?:\s+then\s+\b(?:{name})\b)+", re.I)
    piece = re.compile(rf"\b(?:{name})\b", re.I)
    ordered = []
    for match in chain.finditer(prompt or ""):
        for found in piece.finditer(match.group(0)):
            agent = agent_from_name(found.group(0))
            if agent and agent not in ordered:
                ordered.append(agent)
    return ordered


def skip_grok_phrase(prompt: str) -> bool:
    return bool(re.search(
        r"\b(?:skip|no|without)\s+grok\b"
        r"|\b(?:don't|do not|dont)\s+(?:use|check|ask|run)\s+grok\b"
        r"|\bgrok\s+(?:off|skip)\b"
        r"|\bno\s+grok\s+check\b"
        r"|\bskip\s+(?:the\s+)?grok\s+check\b",
        prompt or "",
        re.I,
    ))


def quota_left(agent: str) -> int:
    with LOCK:
        quota = dict(QUOTA["agents"].get(agent) or {})
    windows = quota.get("windows") or []
    numbers = [int(window.get("left")) for window in windows if isinstance(window.get("left"), (int, float))]
    return min(numbers) if numbers else 100


def best_leader(prompt: str, ready: list[str], images: list) -> tuple[str, str]:
    hints = (
        ("gemini", r"\b(ui|button|menu|hud|color|palette|design|icon|font|banner|screenshot|style)\b", "UI and visual design"),
        ("claude", r"\b(script|code|bug|fix|luau|function|remote|datastore|server|client|cooldown|module|refactor)\b", "scripts and fixes"),
        ("gpt", r"\b(map|world|build|building|model|terrain|spawn|plaza|farm|prop|mesh|tower|shop|fountain|arena|statue|plot|conveyor)\b", "world building"),
    )
    scores = {agent: 0 for agent in ready}
    reasons = {}
    for agent, pattern, reason in hints:
        if agent not in scores:
            continue
        scores[agent] = len(re.findall(pattern, prompt or "", re.I))
        reasons[agent] = reason
    if len(images or []) >= 1 and "gemini" in scores:
        scores["gemini"] += 2
        reasons["gemini"] = "screenshots and visual design"
    top = max(scores.values()) if scores else 0
    if top <= 0:
        pick = max(ready, key=quota_left)
        return pick, f"{LABELS[pick]} is going first. The prompt does not name an agent, and that account has the most subscription left."
    ranked = sorted(ready, key=lambda agent: (scores[agent], quota_left(agent)), reverse=True)
    pick = ranked[0]
    if quota_left(pick) <= 5:
        for other in ranked[1:]:
            if quota_left(other) >= 20:
                return other, (
                    f"{LABELS[other]} is going first. {LABELS[pick]} is the closer fit, "
                    "but that subscription window is almost used up."
                )
    return pick, f"{LABELS[pick]} is going first. This prompt is mostly {reasons.get(pick, 'this kind of work')}."


def latest_agent_notes() -> str:
    if not HISTORY_INDEX.is_file():
        return ""
    try:
        items = json.loads(HISTORY_INDEX.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return ""
    if not items:
        return ""
    path = LOGS / "runs" / f"{items[0].get('id', '')}.json"
    if not path.is_file():
        return ""
    try:
        record = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return ""
    chunks = [f"Last prompt: {record.get('prompt', '')}"]
    agents = record.get("agents") if isinstance(record.get("agents"), dict) else {}
    for agent in AGENTS:
        slot = agents.get(agent) if isinstance(agents.get(agent), dict) else None
        if not slot:
            continue
        thinking = str(slot.get("thinking") or "").strip()
        answer = str(slot.get("answer") or "").strip()
        log = str(slot.get("log") or "").strip()
        if not (thinking or answer or log):
            continue
        chunks.append(f"## {LABELS.get(agent, agent)}")
        if thinking:
            chunks.append("Thinking:\n" + clip(thinking, 6000))
        if answer:
            chunks.append("Answer:\n" + clip(answer, 4000))
        if log:
            chunks.append("Program output:\n" + clip(log, 3000))
    return "\n\n".join(chunks).strip()


def review_with_grok(agent: str, stage: str, state: dict, run: dict, emit) -> None:
    if run.get("skip_grok"):
        return
    with LOCK:
        info = dict(STATE["agents"].get("grok", {}))
    label = "the builders" if agent == "grok" else LABELS.get(agent, agent)
    if not info.get("installed") or not info.get("signedIn"):
        emit({"type": "note", "text": f"Grok is not signed in, so nothing checked {label}'s thinking."})
        return
    thinking = str(state.get("thinking") or "")
    answer = str(state.get("answer") or "")
    log = str(state.get("log") or "")
    if not (thinking.strip() or answer.strip() or log.strip()):
        emit({"type": "note", "text": f"Grok had no thinking from {label} to check."})
        return
    model = info.get("defaultModel") or ""
    emit({"type": "phase", "agent": "grok", "phase": "working"})
    emit({"type": "meta", "agent": "grok", "model": model or "auto"})
    emit({"type": "progress", "value": run.get("value", 0.2), "label": f"Grok is checking {label}'s thinking"})
    emit({"type": "note", "text": f"Grok is reading {label}'s thinking. It will not run the prompt."})
    try:
        proc = launch_agent("grok", grok_review_task(label, stage, thinking, answer, log), None, model)
        reviewed = stream_process("grok", proc, emit, lambda: None, LIMITS["grok"])
    except (RuntimeError, OSError) as exc:
        emit({"type": "phase", "agent": "grok", "phase": "error"})
        emit({"type": "note", "text": f"Grok did not start: {exc}"})
        return
    if CANCEL.is_set():
        raise Cancelled()
    text = str(reviewed.get("answer") or "").strip()
    clean = bool(re.search(r"FLAGS:\s*none\b", text, re.I))
    emit({"type": "phase", "agent": "grok", "phase": "error" if reviewed.get("failed") else "done"})
    if not text or clean:
        emit({"type": "note", "text": f"Grok checked {label}'s thinking and did not flag anything."})
        return
    path = write_problem(f"Grok flags for {label}", stage, run, {
        "agent": agent, "thinking": thinking, "answer": answer, "log": log,
    })
    append_problem(path, "## What Grok flagged\n" + clip(text, 4000))
    emit({"type": "note", "text": f"Grok flagged something in {label}'s thinking. See {path.relative_to(ROOT).as_posix()}."})


def execute_grok(prompt: str, emit) -> None:
    notes = latest_agent_notes()
    if not notes.strip():
        emit({"type": "done", "ok": False, "label": "Run a builder first. Grok only checks their thinking."})
        return
    run = {"prompt": prompt or "Check the last agents' thinking.", "mode": "grok", "fixes": 0, "grok_commits": False, "value": 0.2}
    focus = (prompt or "").strip()
    stage = "manual check" if not focus else "manual check: " + clip(focus, 240)
    try:
        review_with_grok("grok", stage, {"thinking": "", "answer": focus, "log": notes}, run, emit)
    except Cancelled:
        emit({"type": "done", "ok": False, "label": "Stopped"})
        return
    emit({"type": "progress", "value": 1, "label": "Grok finished checking. It did not run the prompt."})
    emit({"type": "done", "ok": True, "label": "Grok finished checking. It did not run the prompt."})


def execute(mode: str, prompt: str, images: list, models: dict, emit_out, skip: list | None = None) -> None:
    left_out = {agent for agent in (skip or []) if agent in BUILDERS}
    team = [agent for agent in MODES[mode] if agent not in left_out]
    with LOCK:
        ready = [
            agent for agent in team
            if STATE["agents"].get(agent, {}).get("installed") and STATE["agents"].get(agent, {}).get("signedIn")
        ]
    skipped = [agent for agent in team if agent not in ready]
    if not team:
        emit_out({"type": "done", "ok": False, "label": "Turn an agent on before this run."})
        return
    if mode == "all" and len(ready) < 2:
        emit_out({"type": "done", "ok": False, "label": "Two agents have to be installed and signed in before this run."})
        return
    if not ready or (mode != "all" and skipped):
        names = ", ".join(LABELS[agent] for agent in team)
        emit_out({"type": "done", "ok": False, "label": f"Install and sign in to {names} before this run."})
        return
    if git_bin() and not read_identity()["ready"]:
        emit_out({"type": "done", "ok": False, "label": "Add a Git name and email in the left panel, then run the prompt again."})
        return
    if not acquire_lock():
        emit_out({"type": "done", "ok": False, "label": "An agent is already running."})
        return

    last = {"label": "", "git": ""}
    run = {"prompt": prompt, "mode": mode, "fixes": 0, "grok_commits": False, "value": 0.02}

    def emit(event: dict) -> None:
        if event.get("type") == "progress":
            last["label"] = event.get("label") or last["label"]
            run["value"] = event.get("value", run["value"])
        elif event.get("type") == "git":
            last["git"] = event.get("text") or last["git"]
        emit_out(event)

    def stop(label: str) -> None:
        emit({"type": "done", "ok": False, "label": label})

    count = len(ready)
    committed_any = False
    no_git = False
    no_remote = False
    try:
        try:
            reference_paths = save_references(images)
        except ValueError as exc:
            stop(str(exc))
            return
        if reference_paths:
            noun = "screenshot" if len(reference_paths) == 1 else "screenshots"
            emit({"type": "note", "text": f"Attached {len(reference_paths)} {noun} as the reference."})
        for agent in skipped:
            emit({"type": "phase", "agent": agent, "phase": "skipped"})
            emit({"type": "log", "agent": agent, "text": f"{LABELS[agent]} is not installed or not signed in, so it was skipped."})

        if ready:
            only = named_agents(prompt, ONLY_PHRASES)
            phrase_skip = []
            note = ""
            if mode == "all" and len(only) > 1:
                note = "The prompt names more than one agent as the only one, so that phrase was not used."
                only = []
            if mode == "all" and len(only) == 1:
                chosen = only[0]
                if chosen not in ready:
                    stop(f"{LABELS[chosen]} is not signed in, so this run cannot use only that agent.")
                    return
                phrase_skip = [agent for agent in ready if agent != chosen]
                ready = [chosen]
                note = f"{LABELS[chosen]} is the only builder, because the prompt said only {LABELS[chosen]}."
            elif mode == "all":
                for agent in named_agents(prompt, SKIP_PHRASES):
                    if agent in ready:
                        ready.remove(agent)
                        phrase_skip.append(agent)
                if not ready:
                    stop("That phrase left no builder on. Name one that is signed in.")
                    return
                order = [agent for agent in then_order(prompt) if agent in ready]
                if order:
                    ready = order + [agent for agent in ready if agent not in order]
                leader = preferred_leader(prompt)
                mentioned = [agent for agent in mentioned_agents(prompt) if agent in ready]
                if not leader and len(mentioned) == 1:
                    leader = mentioned[0]
                if leader in ready:
                    note = f"{LABELS[leader]} is going first, because the prompt asked for that."
                    if ready[0] != leader:
                        ready.remove(leader)
                        ready.insert(0, leader)
                elif order:
                    note = "Order from the prompt: " + ", then ".join(LABELS[agent] for agent in ready) + "."
                else:
                    leader, note = best_leader(prompt, ready, images)
                    if leader in ready and ready[0] != leader:
                        ready.remove(leader)
                        ready.insert(0, leader)
                closing = [agent for agent in named_agents(prompt, LAST_PHRASES) if agent in ready]
                if len(closing) == 1 and len(ready) > 1 and ready[-1] != closing[0]:
                    ready.remove(closing[0])
                    ready.append(closing[0])
                    note += f" {LABELS[closing[0]]} is last, because the prompt said so."
            elif len(only) == 1 and only[0] not in ready:
                note = (
                    f"The prompt says only {LABELS[only[0]]}, but this run is set to "
                    f"{LABELS[ready[0]]}. Switch to All that are on, or pick {LABELS[only[0]]} on the left."
                )
            for agent in phrase_skip:
                emit({"type": "phase", "agent": agent, "phase": "skipped"})
                emit({"type": "log", "agent": agent, "text": f"The prompt left {LABELS[agent]} out of this run."})
            if note:
                emit({"type": "note", "text": note})
            if skip_grok_phrase(prompt):
                run["skip_grok"] = True
                emit({"type": "note", "text": "Grok will not check this run, because the prompt said so."})

        emit({"type": "progress", "value": 0.02, "label": "Preparing this place"})
        if not sync_main(emit):
            stop(last["label"] or "Stopped before the agents started.")
            return
        if CANCEL.is_set():
            raise Cancelled()

        result, message = ensure_studio(emit)
        if result != "ok":
            if result == "user" and message != "Stopped":
                write_problem("Opening Roblox Studio", message, run)
            stop(message or "Stopped before the agents started.")
            return

        rojo_error = ensure_rojo(emit)
        if rojo_error:
            emit({"type": "note", "text": "Rojo is not running, so scripts stay in src/ until it starts."})
        elif not STATE["rojo"].get("connected"):
            emit({"type": "note", "text": f"Connect the Rojo plugin to localhost:{rojo_port(ROOT.name)} so scripts reach Studio."})
        if not mcp_bat().is_file():
            message = (
                "Turn on Enable Studio as MCP server in Studio: Assistant, then ... > Manage MCP Servers. "
                "Then run the prompt again."
            )
            write_problem("Studio MCP", message, run)
            stop(message)
            return
        link_error = connect_claude_studio()
        if link_error:
            emit({"type": "note", "text": "Claude's Studio link was not registered. " + link_error[:180]})
        else:
            emit({"type": "note", "text": "Claude is connected to Roblox Studio."})

        design_notes = ""
        reader_agent_id = ""
        if len(reference_paths) >= RELAY_AT:
            primary = ready[0]
            build_model = pick_model(primary, str(models.get(primary) or ""))
            reader = pick_reader(primary, build_model)
            if reader is None:
                emit({"type": "note", "text": "No second model is signed in, so the builder is looking at every screenshot itself."})
            else:
                reader_agent, reader_model_id = reader
                emit({"type": "relay", "agent": reader_agent})
                emit({"type": "phase", "agent": reader_agent, "phase": "working"})
                emit({"type": "meta", "agent": reader_agent, "model": reader_model_id})
                emit({"type": "progress", "value": 0.11, "label": f"{LABELS[reader_agent]} is reading the screenshots"})
                emit({"type": "log", "agent": reader_agent, "text": f"Reading {len(reference_paths)} screenshots for {LABELS[primary]}. Not editing the place."})
                try:
                    proc = launch_agent(
                        reader_agent,
                        reader_prompt(reader_agent, primary, build_model, prompt, reference_paths),
                        reference_paths,
                        reader_model_id,
                    )
                    looked = stream_process(reader_agent, proc, emit, lambda: None, model_limit(reader_agent, reader_model_id))
                except (RuntimeError, OSError) as exc:
                    looked = {"answer": "", "log": str(exc)}
                if CANCEL.is_set():
                    raise Cancelled()
                design_notes = str(looked.get("answer") or "").strip()
                reader_agent_id = reader_agent
                if reader_agent == primary:
                    emit({"type": "handoff", "agent": reader_agent, "text": design_notes[:12000]})
                else:
                    emit({"type": "phase", "agent": reader_agent, "phase": "done" if design_notes else "error"})
                if design_notes:
                    emit({"type": "note", "text": f"{LABELS[reader_agent]} sent design notes to {LABELS[primary]}."})
                else:
                    emit({"type": "note", "text": f"{LABELS[reader_agent]} did not return design notes. {LABELS[primary]} still has the screenshots."})

        count = len(ready)
        earlier: list[tuple[str, str]] = []
        for index, agent in enumerate(ready):
            if CANCEL.is_set():
                raise Cancelled()
            model = pick_model(agent, str(models.get(agent) or ""))
            limit = model_limit(agent, model)
            start = 0.12 + (0.8 * index / count)
            end = 0.12 + (0.8 * (index + 1) / count)
            working = f"{LABELS[agent]} is building"
            for later in ready[index + 1:]:
                if later == reader_agent_id:
                    continue
                emit({"type": "phase", "agent": later, "phase": "waiting"})
            if agent == reader_agent_id and agent != ready[0] and design_notes:
                emit({"type": "handoff", "agent": agent, "text": design_notes[:12000]})
            retry_note = ""
            state: dict = {}
            for attempt in range(2):
                emit({"type": "phase", "agent": agent, "phase": "working"})
                emit({"type": "meta", "agent": agent, "model": model})
                emit({"type": "progress", "value": start, "label": working})
                ticks = {"n": 0}

                def tick(start=start, end=end, working=working) -> None:
                    ticks["n"] += 1
                    value = start + (end - start) * min(0.78, 1 - pow(2.718, -ticks["n"] / 30))
                    emit({"type": "progress", "value": value, "label": working})

                full = agent_prompt(
                    agent, prompt, reference_paths, ready, earlier, retry_note,
                    design_notes if index == 0 else "",
                )
                try:
                    proc = launch_agent(agent, full, reference_paths, model)
                    state = stream_process(agent, proc, emit, tick, limit)
                except (RuntimeError, OSError) as exc:
                    state = {"failed": True, "code": None, "log": str(exc), "thinking": "", "answer": ""}
                if CANCEL.is_set():
                    raise Cancelled()
                blob = "\n".join(str(state.get(key) or "") for key in ("log", "answer", "thinking"))
                if TRUST_BLOCK.search(blob):
                    message = f"Open {LABELS[agent]} once in this folder and accept the trust prompt, then run the prompt again."
                    write_problem(f"{LABELS[agent]} trust", message, run, {
                        "agent": agent, "thinking": state.get("thinking", ""),
                        "answer": state.get("answer", ""), "log": state.get("log", ""),
                    })
                    stop(message)
                    return
                stuck = bool(AGENT_STUCK.search(blob))
                if not state.get("failed") and state.get("code") in (0, None) and not stuck:
                    if UPLOAD_BLOCK.search(blob):
                        emit({"type": "note", "text": "An upload was blocked. The model was told to build that object from parts instead."})
                    break
                if UPLOAD_BLOCK.search(blob):
                    reason = f"{LABELS[agent]} tried to upload an asset and Roblox blocked it, because this place has no game id."
                    emit({"type": "log", "agent": agent, "text": reason})
                    if attempt == 1:
                        write_problem(f"{LABELS[agent]} upload", reason, run, {
                            "agent": agent, "model": model, "thinking": state.get("thinking", ""),
                            "answer": state.get("answer", ""), "log": state.get("log", ""),
                        })
                        stop(reason + " It was told to build from parts instead. See problems/.")
                        return
                    retry_note = (
                        "The last attempt tried to upload a mesh, image, or asset and Roblox refused, "
                        "because this place has no game id. Do not upload anything and do not call open_cloud_invoke or insert_asset. "
                        "Rebuild that object from parts, built-in materials, or UI, then finish the rest of the request."
                    )
                    emit({"type": "note", "text": f"{LABELS[agent]} is trying again without the upload."})
                    continue
                if stuck and attempt == 0:
                    emit({
                        "type": "note",
                        "text": f"{LABELS[agent]} lost Roblox Studio. Reconnecting Claude, then trying again.",
                    })
                    link_error = connect_claude_studio()
                    if link_error:
                        emit({"type": "log", "agent": agent, "text": link_error[:300]})
                    retry_note = (
                        "The Roblox Studio connection closed on the last attempt. It is registered again. "
                        "Continue the task in the open Studio. Do not stop because of the earlier disconnect."
                    )
                    continue
                emit({"type": "phase", "agent": agent, "phase": "error"})
                if stuck:
                    reason = (
                        f"{LABELS[agent]} could not reach Roblox Studio. "
                        "The connection closed, so the place was not changed."
                    )
                else:
                    reason = f"{LABELS[agent]} stopped before it finished (exit code {state.get('code')})."
                emit({"type": "log", "agent": agent, "text": reason})
                review_with_grok(agent, reason, state, run, emit)
                if stuck:
                    stop(
                        f"{LABELS[agent]} could not reach Roblox Studio, so the place was not changed. "
                        "Studio's MCP switch can stay on. The dashboard registered Claude's link again. "
                        "Run the prompt once more."
                    )
                else:
                    stop(f"{LABELS[agent]} stopped. Grok only flagged what looked wrong. It did not build the prompt.")
                return

            review_with_grok(agent, "finished", state, run, emit)
            emit({"type": "phase", "agent": agent, "phase": "pushing"})
            emit({"type": "progress", "value": start + (end - start) * 0.86, "label": f"Saving {LABELS[agent]}'s changes"})
            published = publish(agent, prompt, emit)
            if published == "error":
                write_problem(f"Committing {LABELS[agent]}'s changes", last["git"] or "Git could not finish the commit.", run)
                emit({"type": "phase", "agent": agent, "phase": "error"})
                stop("The changes are saved here. Git could not finish the commit. See problems/.")
                return
            if published == "nogit":
                no_git = True
            elif published == "committed":
                committed_any = True
                emit({"type": "progress", "value": start + (end - start) * 0.94, "label": "Pushing to GitHub"})
                if not push_github(agent, emit):
                    write_problem("Pushing to GitHub", last["git"] or "The push to GitHub failed.", run)
                    emit({"type": "phase", "agent": agent, "phase": "error"})
                    stop("The push to GitHub failed. The commits are on this PC. See problems/.")
                    return
                if not read_github():
                    no_remote = True
            emit({"type": "phase", "agent": agent, "phase": "done"})
            emit({"type": "progress", "value": end, "label": working})
            earlier.append((LABELS[agent], state.get("answer", "")))

        if run["grok_commits"] and read_github():
            push_github("grok", emit)
        if no_git:
            final = "Finished. Git is not installed, so this was not pushed."
        elif no_remote and committed_any:
            final = "Finished. Committed on this PC. Add a GitHub link to push."
        elif committed_any:
            final = "Finished. Pushed to GitHub."
        else:
            final = "Finished. Nothing new to push."
        if skipped:
            final += " Skipped " + ", ".join(LABELS[agent] for agent in skipped) + "."
        emit({"type": "progress", "value": 1, "label": final})
        emit({"type": "done", "ok": True, "label": final})
    except Cancelled:
        emit({"type": "done", "ok": False, "label": "Stopped"})
    except Exception as exc:
        detail = traceback.format_exc()
        write_problem("Dashboard error", detail, run, {"log": detail})
        emit({"type": "done", "ok": False, "label": "The run stopped: " + str(exc)[:200]})
    finally:
        CURRENT["proc"] = None
        CANCEL.clear()
        release_lock()


def save_history(record: dict) -> None:
    try:
        LOGS.mkdir(parents=True, exist_ok=True)
        runs = LOGS / "runs"
        runs.mkdir(exist_ok=True)
        (runs / f"{record['id']}.json").write_text(json.dumps(record, ensure_ascii=False), encoding="utf-8")
        items = []
        if HISTORY_INDEX.is_file():
            try:
                items = json.loads(HISTORY_INDEX.read_text(encoding="utf-8"))
            except json.JSONDecodeError:
                items = []
        summary = {
            "id": record["id"],
            "ts": record["ts"],
            "prompt": record["prompt"],
            "mode": record["mode"],
            "ok": record["ok"],
            "label": record["label"],
        }
        if items and items[0].get("id") == record["id"]:
            items[0] = summary
        else:
            items.insert(0, summary)
        extra = items[40:]
        items = items[:40]
        HISTORY_INDEX.write_text(json.dumps(items, ensure_ascii=False, indent=2), encoding="utf-8")
        for item in extra:
            path = runs / f"{item['id']}.json"
            path.unlink(missing_ok=True)
    except OSError:
        return


def blank_slot() -> dict:
    return {"thinking": "", "answer": "", "log": "", "git": "", "tools": [], "usage": None, "phase": "idle", "model": ""}


def remember(record: dict, event: dict) -> None:
    if event.get("type") == "progress":
        record["label"] = event.get("label") or record["label"]
        return
    if event.get("type") == "done":
        record["ok"] = bool(event.get("ok"))
        record["label"] = event.get("label") or record["label"]
        record["finished"] = True
        save_history(record)
        return
    agent = event.get("agent")
    if not agent:
        return
    slot = record["agents"].setdefault(agent, blank_slot())
    kind = event.get("type")
    if kind in ("thinking", "answer"):
        if event.get("mode") == "replace":
            slot[kind] = event.get("text") or ""
        else:
            slot[kind] += event.get("text") or ""
        if len(slot[kind]) > 200_000:
            slot[kind] = slot[kind][:200_000] + "\n… truncated"
    elif kind == "log":
        slot["log"] += (event.get("text") or "") + "\n"
    elif kind == "git":
        slot["git"] = (slot["git"] + "\n" + event["text"]).strip()
    elif kind == "problem":
        slot["git"] = (slot["git"] + "\nProblem report: " + str(event.get("file") or "")).strip()
    elif kind == "tool":
        tools = slot["tools"]
        if tools and tools[-1]["name"] == event.get("name") and event.get("status") == "done":
            tools[-1]["status"] = "done"
        elif not tools or tools[-1]["name"] != event.get("name") or tools[-1]["status"] != event.get("status"):
            tools.append({"name": event.get("name") or "tool", "status": event.get("status") or "running"})
    elif kind == "usage":
        slot["usage"] = {"total": event.get("total") or 0, "limit": event.get("limit") or LIMITS.get(agent, 0), "estimated": bool(event.get("estimated"))}
    elif kind == "phase":
        slot["phase"] = event.get("phase") or slot["phase"]
    elif kind == "meta":
        slot["model"] = event.get("model") or slot["model"]


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def handle(self) -> None:
        try:
            self.connection.settimeout(None)
        except OSError:
            pass
        super().handle()

    def log_message(self, fmt: str, *args) -> None:
        if args and str(args[1]).startswith("4"):
            sys.stderr.write("%s - %s\n" % (self.address_string(), fmt % args))

    def send_json(self, code: int, payload: dict | list) -> None:
        body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def read_json(self, limit: int = 200_000) -> dict:
        length = int(self.headers.get("Content-Length", "0") or 0)
        if length > limit:
            raise ValueError("too large")
        raw = self.rfile.read(length) if length else b"{}"
        data = json.loads(raw.decode("utf-8"))
        if not isinstance(data, dict):
            raise ValueError("expected an object")
        return data

    def do_GET(self) -> None:
        path = unquote(urlparse(self.path).path)
        if path == "/api/status":
            self.send_json(200, build_status())
            return
        if path == "/api/history":
            items = []
            if HISTORY_INDEX.is_file():
                try:
                    items = json.loads(HISTORY_INDEX.read_text(encoding="utf-8"))
                except json.JSONDecodeError:
                    items = []
            self.send_json(200, items)
            return
        if path.startswith("/api/history/"):
            run_id = path.split("/")[-1]
            if not re.fullmatch(r"[A-Za-z0-9_-]+", run_id):
                self.send_json(400, {"error": "Unknown run."})
                return
            file = LOGS / "runs" / f"{run_id}.json"
            if not file.is_file():
                self.send_json(404, {"error": "That run is gone."})
                return
            self.send_json(200, json.loads(file.read_text(encoding="utf-8")))
            return
        self.serve_static(path)

    def serve_static(self, path: str) -> None:
        rel = "index.html" if path in ("", "/") else path.lstrip("/")
        file = (STATIC / rel).resolve()
        if STATIC.resolve() not in file.parents and file != STATIC.resolve():
            self.send_json(404, {"error": "Not found."})
            return
        if not file.is_file():
            self.send_json(404, {"error": "Not found."})
            return
        kind = {
            ".html": "text/html; charset=utf-8",
            ".css": "text/css; charset=utf-8",
            ".js": "text/javascript; charset=utf-8",
            ".svg": "image/svg+xml",
            ".png": "image/png",
            ".ico": "image/x-icon",
            ".webmanifest": "application/manifest+json",
        }.get(file.suffix, "application/octet-stream")
        body = file.read_bytes()
        self.send_response(200)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-cache")
        self.end_headers()
        self.wfile.write(body)

    def do_POST(self) -> None:
        path = urlparse(self.path).path
        try:
            if path == "/api/run":
                self.handle_run()
                return
            data = self.read_json()
        except (json.JSONDecodeError, ValueError):
            self.send_json(400, {"error": "The request could not be read."})
            return
        if path == "/api/stop":
            CANCEL.set()
            kill_proc(CURRENT.get("proc"))
            self.send_json(200, {"ok": True})
            return
        if path == "/api/refresh":
            threads = [threading.Thread(target=reprobe, args=(agent,), daemon=True) for agent in AGENTS]
            for thread in threads:
                thread.start()
            for thread in threads:
                thread.join(60)
            self.send_json(200, build_status())
            return
        if path == "/api/refresh-side":
            threads = [threading.Thread(target=reprobe, args=(agent,), daemon=True) for agent in AGENTS]
            for thread in threads:
                thread.start()
            for thread in threads:
                thread.join(60)
            self.send_json(200, {"status": build_status(), "pull": pull_review()})
            return
        if path == "/api/grok":
            self.handle_grok(data)
            return
        if path == "/api/pull":
            action = str(data.get("action") or "check")
            if action not in ("check", "keep", "discard"):
                action = "check"
            result = pull_latest(action)
            result["status"] = build_status()
            self.send_json(200, result)
            return
        if path == "/api/rojo":
            if data.get("action") == "stop":
                stop_rojo()
            else:
                error = resume_rojo()
                if error:
                    with LOCK:
                        STATE["rojo"]["error"] = error
            self.send_json(200, build_status())
            return
        if path == "/api/open-problems":
            PROBLEMS.mkdir(parents=True, exist_ok=True)
            try:
                os.startfile(str(PROBLEMS))  # type: ignore[attr-defined]
            except OSError as exc:
                self.send_json(400, {"error": str(exc)})
                return
            self.send_json(200, {"ok": True})
            return
        if path == "/api/login":
            agent = str(data.get("agent") or "")
            if agent not in AGENTS:
                self.send_json(400, {"error": "Unknown agent."})
                return
            reprobe(agent)
            started = queue_login(agent)
            self.send_json(200, {"ok": True, "started": started})
            return
        if path == "/api/github":
            url = str(data.get("url") or "").strip()
            if url and not re.match(r"^(https?://|git@)\S+$", url):
                self.send_json(400, {"error": "Paste a GitHub clone link."})
                return
            write_github(url)
            if url and git_bin():
                ensure_remote(url)
            STATE["github"] = url
            self.send_json(200, build_status())
            return
        if path == "/api/identity":
            name = str(data.get("name") or "").strip()
            email = str(data.get("email") or "").strip()
            if not name or len(name) > 80:
                self.send_json(400, {"error": "Enter the name Git should use."})
                return
            if not re.match(r"^[^@\s]+@[^@\s]+\.[^@\s]+$", email):
                self.send_json(400, {"error": "Enter an email address."})
                return
            if not git_bin():
                self.send_json(400, {"error": "Git is not installed."})
                return
            named = git("config", "--global", "user.name", name)
            mailed = git("config", "--global", "user.email", email)
            if named.returncode != 0 or mailed.returncode != 0:
                self.send_json(400, {"error": "Git could not save the name and email."})
                return
            STATE["git"] = read_identity()
            self.send_json(200, build_status())
            return
        self.send_json(404, {"error": "Not found."})

    def handle_run(self) -> None:
        try:
            data = self.read_json(96_000_000)
        except json.JSONDecodeError:
            self.send_json(400, {"error": "The request could not be read."})
            return
        except ValueError as exc:
            message = "Those screenshots are too large." if str(exc) == "too large" else "The request could not be read."
            self.send_json(400, {"error": message})
            return
        mode = str(data.get("mode") or "")
        prompt = str(data.get("prompt") or "").strip()
        images = data.get("images") if isinstance(data.get("images"), list) else []
        models = data.get("models") if isinstance(data.get("models"), dict) else {}
        skip = [agent for agent in (data.get("skip") or []) if agent in BUILDERS]
        if mode not in MODES:
            self.send_json(400, {"error": "Pick an agent first."})
            return
        if not prompt and not images:
            self.send_json(400, {"error": "Write a prompt or paste a screenshot."})
            return
        if not prompt:
            prompt = "Use the attached screenshots as the reference."
        if len(prompt) > 100_000:
            self.send_json(400, {"error": "That prompt is too long. Keep it under 100,000 characters."})
            return
        if not RUN_LOCK.acquire(blocking=False):
            self.send_json(409, {"error": "An agent is already running."})
            return
        CANCEL.clear()
        record = {
            "id": time.strftime("%Y%m%d-%H%M%S") + f"-{os.getpid() % 10000:04d}",
            "ts": now_iso(),
            "prompt": prompt,
            "mode": mode,
            "ok": False,
            "label": "Starting",
            "agents": {},
            "finished": False,
        }
        save_history(record)
        try:
            self.send_response(200)
            self.send_header("Content-Type", "text/event-stream; charset=utf-8")
            self.send_header("Cache-Control", "no-cache")
            self.send_header("Connection", "close")
            self.send_header("Transfer-Encoding", "chunked")
            self.end_headers()
            try:
                self.connection.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
            except OSError:
                pass

            write_lock = threading.Lock()

            stop_ping = threading.Event()

            def write_chunk(payload: bytes, keepalive: bool = False) -> None:
                with write_lock:
                    if keepalive and stop_ping.is_set():
                        return
                    chunk = f"{len(payload):X}\r\n".encode("ascii") + payload + b"\r\n"
                    self.wfile.write(chunk)
                    self.wfile.flush()

            def emit(event: dict) -> None:
                remember(record, event)
                write_chunk(f"data: {json.dumps(event, ensure_ascii=False)}\n\n".encode("utf-8"))

            def ping() -> None:
                while not stop_ping.wait(15):
                    try:
                        write_chunk(b": ping\n\n", keepalive=True)
                    except OSError:
                        break

            def end_stream() -> None:
                stop_ping.set()
                with write_lock:
                    self.wfile.write(b"0\r\n\r\n")
                    self.wfile.flush()

            threading.Thread(target=ping, daemon=True).start()
            try:
                execute(mode, prompt, images, models, emit, skip)
                end_stream()
            except (BrokenPipeError, ConnectionResetError, ConnectionAbortedError):
                stop_ping.set()
                CANCEL.set()
                kill_proc(CURRENT.get("proc"))
            except Exception as exc:
                CANCEL.set()
                kill_proc(CURRENT.get("proc"))
                try:
                    emit({"type": "done", "ok": False, "label": "The run stopped: " + str(exc)[:240]})
                    end_stream()
                except OSError:
                    stop_ping.set()
        finally:
            if not record.get("finished"):
                record["ok"] = False
                if not record.get("label") or record.get("label") == "Starting":
                    record["label"] = "Stopped before it finished."
            save_history(record)
            RUN_LOCK.release()

    def handle_grok(self, data: dict) -> None:
        prompt = str(data.get("prompt") or "").strip()
        if len(prompt) > 100_000:
            self.send_json(400, {"error": "That prompt is too long. Keep it under 100,000 characters."})
            return
        if not RUN_LOCK.acquire(blocking=False):
            self.send_json(409, {"error": "An agent is already running."})
            return
        CANCEL.clear()
        record = {
            "id": time.strftime("%Y%m%d-%H%M%S") + f"-{os.getpid() % 10000:04d}",
            "ts": now_iso(),
            "prompt": prompt or "Grok checked the last agents' thinking.",
            "mode": "grok",
            "ok": False,
            "label": "Starting",
            "agents": {},
            "finished": False,
        }
        save_history(record)
        try:
            self.send_response(200)
            self.send_header("Content-Type", "text/event-stream; charset=utf-8")
            self.send_header("Cache-Control", "no-cache")
            self.send_header("Connection", "close")
            self.send_header("Transfer-Encoding", "chunked")
            self.end_headers()
            try:
                self.connection.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
            except OSError:
                pass
            write_lock = threading.Lock()
            stop_ping = threading.Event()

            def write_chunk(payload: bytes, keepalive: bool = False) -> None:
                with write_lock:
                    if keepalive and stop_ping.is_set():
                        return
                    chunk = f"{len(payload):X}\r\n".encode("ascii") + payload + b"\r\n"
                    self.wfile.write(chunk)
                    self.wfile.flush()

            def emit(event: dict) -> None:
                remember(record, event)
                write_chunk(f"data: {json.dumps(event, ensure_ascii=False)}\n\n".encode("utf-8"))

            def ping() -> None:
                while not stop_ping.wait(15):
                    try:
                        write_chunk(b": ping\n\n", keepalive=True)
                    except OSError:
                        break

            def end_stream() -> None:
                stop_ping.set()
                with write_lock:
                    self.wfile.write(b"0\r\n\r\n")
                    self.wfile.flush()

            threading.Thread(target=ping, daemon=True).start()
            try:
                execute_grok(prompt, emit)
                end_stream()
            except (BrokenPipeError, ConnectionResetError, ConnectionAbortedError):
                stop_ping.set()
                CANCEL.set()
                kill_proc(CURRENT.get("proc"))
            except Exception as exc:
                CANCEL.set()
                kill_proc(CURRENT.get("proc"))
                try:
                    emit({"type": "done", "ok": False, "label": "The run stopped: " + str(exc)[:240]})
                    end_stream()
                except OSError:
                    stop_ping.set()
        finally:
            if not record.get("finished"):
                record["ok"] = False
                if not record.get("label") or record.get("label") == "Starting":
                    record["label"] = "Stopped before it finished."
            save_history(record)
            RUN_LOCK.release()


def find_popup_browser() -> str | None:
    for name in ("msedge", "chrome"):
        found = which(name)
        if found:
            return found
    roots = [
        os.environ.get("ProgramFiles(x86)", ""),
        os.environ.get("ProgramFiles", ""),
        os.environ.get("LOCALAPPDATA", ""),
    ]
    relatives = (
        Path("Microsoft") / "Edge" / "Application" / "msedge.exe",
        Path("Google") / "Chrome" / "Application" / "chrome.exe",
    )
    for root in roots:
        if not root:
            continue
        for relative in relatives:
            path = Path(root) / relative
            if path.is_file():
                return str(path)
    return None


def open_popup(url: str) -> None:
    exe = find_popup_browser()
    if not exe:
        print("Edge and Chrome were not found, so the dashboard window did not open.", flush=True)
        return
    print("Opening the dashboard window.", flush=True)
    subprocess.Popen(
        [
            "cmd", "/c", "start", "",
            exe, "--new-window", f"--app={url}",
            "--window-size=1280,800", "--window-position=80,40",
        ],
        stdin=subprocess.DEVNULL,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        creationflags=CREATE_NO_WINDOW,
    )


def main() -> int:
    LOGS.mkdir(parents=True, exist_ok=True)
    for agent in AGENTS:
        STATE["agents"][agent] = blank_agent(agent)
    threading.Thread(target=login_loop, daemon=True).start()
    threading.Thread(target=bootstrap, daemon=True).start()
    threading.Thread(target=quota_loop, daemon=True).start()
    threading.Thread(target=rojo_monitor, daemon=True).start()
    port = dash_port(ROOT.name)
    server = None
    for offset in range(20):
        try:
            server = ThreadingHTTPServer(("127.0.0.1", port + offset), Handler)
            port = port + offset
            break
        except OSError:
            continue
    if server is None:
        print("Could not open a local port for the dashboard.")
        return 1
    server.daemon_threads = True
    url = f"http://127.0.0.1:{port}"
    print("Dashboard is open in its own window.", flush=True)
    print("Leave this window open.", flush=True)
    if os.environ.get("DASHBOARD_NO_BROWSER") != "1":
        open_popup(url)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nDashboard stopped.")
    finally:
        server.server_close()
        stop_rojo()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
