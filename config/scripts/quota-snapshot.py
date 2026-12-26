#!/usr/bin/env python3
"""Query subscription quotas and write ~/.config/opencode/quota-status.json.

Sources (no secrets are written to the output or printed):
- OpenCode Go: `opencode-cli api GET /api/experimental/usage/limits`
- Zhipu GLM Coding Plan: GET https://open.bigmodel.cn/api/monitor/usage/quota/limit
- Kimi Code: GET https://api.kimi.com/coding/v1/usages
- MiniMax Token Plan: GET https://api.minimaxi.com/v1/api/openplatform/coding_plan/remains
- Alibaba Token Plan: `bl usage token-plan --output json` (requires `bl auth login --oauth`)
"""

from __future__ import annotations

import glob
import json
import os
import shutil
import subprocess
import time
import urllib.error
import urllib.request

HOME = os.path.expanduser("~")
CONFIG_DIR = os.path.join(HOME, ".config", "opencode")
OUT_PATH = os.path.join(CONFIG_DIR, "quota-status.json")
CLI = "/Applications/OpenCode.app/Contents/Resources/opencode-cli"
BL_PROFILE = os.environ.get("QUOTA_BL_PROFILE", "personal")


def _node_version_key(path: str) -> tuple[int, ...]:
    """Sort key for nvm paths like .../node/v22.9.0/bin/bl."""
    version = path.split("/node/", 1)[1].split("/", 1)[0] if "/node/" in path else ""
    parts = []
    for piece in version.lstrip("v").split("."):
        digits = "".join(ch for ch in piece if ch.isdigit())
        parts.append(int(digits) if digits else 0)
    return tuple(parts or (0,))


def find_bl() -> str | None:
    """Locate the Bailian CLI without hardcoding a machine-specific path.

    Order: PATH -> $NVM_BIN -> nvm-managed Node bins (newest first) -> common bin dirs.
    """
    found = shutil.which("bl")
    if found:
        return found
    candidates: list[str] = []
    nvm_bin = os.environ.get("NVM_BIN")
    if nvm_bin:
        candidates.append(os.path.join(nvm_bin, "bl"))
    nvm_matches = glob.glob(os.path.join(HOME, ".nvm", "versions", "node", "*", "bin", "bl"))
    candidates.extend(sorted(nvm_matches, key=_node_version_key, reverse=True))
    candidates.append(os.path.join(HOME, ".local", "bin", "bl"))
    candidates.extend(["/opt/homebrew/bin/bl", "/usr/local/bin/bl"])
    for candidate in candidates:
        if os.access(candidate, os.X_OK):
            return candidate
    return None


def run(cmd: list[str], timeout: int = 25) -> subprocess.CompletedProcess[str]:
    return subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)


def read_keys() -> dict[str, str]:
    keys: dict[str, str] = {}
    try:
        proc = run([CLI, "auth", "export"], timeout=15)
        if proc.returncode == 0:
            for item in json.loads(proc.stdout):
                integ = item.get("integrationID")
                key = (item.get("value") or {}).get("key")
                if integ and isinstance(key, str) and key:
                    keys[integ] = key
    except Exception:
        pass
    return keys


def http_json(url: str, key: str, timeout: int = 20) -> dict:
    req = urllib.request.Request(
        url,
        headers={"Authorization": f"Bearer {key}", "Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return json.loads(resp.read().decode("utf-8", "ignore"))


def query_go() -> dict:
    try:
        proc = run([CLI, "api", "GET", "/api/experimental/usage/limits"], timeout=20)
        if proc.returncode != 0:
            return {"ok": False, "error": "opencode-cli api failed"}
        data = json.loads(proc.stdout).get("data") or {}
        go = data.get("go") or {}
        return {
            "ok": True,
            "workspace": (data.get("workspace") or {}).get("name"),
            "rolling": go.get("rolling"),
            "weekly": go.get("weekly"),
            "monthly": go.get("monthly"),
            "budgets": data.get("budgets") or [],
        }
    except Exception as exc:  # noqa: BLE001
        return {"ok": False, "error": type(exc).__name__}


def query_zhipu(keys: dict[str, str]) -> dict:
    key = keys.get("zhipuai-coding-plan")
    if not key:
        return {"ok": False, "error": "no key"}
    try:
        data = http_json("https://open.bigmodel.cn/api/monitor/usage/quota/limit", key)
        limits = (data.get("data") or {}).get("limits") or []
        five = next(
            (
                x
                for x in limits
                if x.get("type") in ("TOKENS_LIMIT", "CREDIT_LIMIT")
                and x.get("unit") == 3
                and x.get("number") == 5
            ),
            None,
        )
        week = next(
            (
                x
                for x in limits
                if x.get("type") in ("TOKENS_LIMIT", "CREDIT_LIMIT")
                and x.get("unit") == 6
                and x.get("number") == 1
            ),
            None,
        )
        tool = next((x for x in limits if x.get("type") == "TIME_LIMIT"), None)
        out: dict = {
            "ok": True,
            "level": (data.get("data") or {}).get("level"),
            "fiveHourUsedPct": five.get("percentage") if five else None,
            "fiveHourResetsAt": five.get("nextResetTime") if five else None,
            "weeklyUsedPct": week.get("percentage") if week else None,
            "weeklyResetsAt": week.get("nextResetTime") if week else None,
        }
        if tool:
            out["toolQuota"] = {
                "usage": tool.get("usage"),
                "currentValue": tool.get("currentValue"),
                "remaining": tool.get("remaining"),
                "percentage": tool.get("percentage"),
                "resetsAt": tool.get("nextResetTime"),
            }
        return out
    except Exception as exc:  # noqa: BLE001
        return {"ok": False, "error": type(exc).__name__}


def query_kimi(keys: dict[str, str]) -> dict:
    key = keys.get("kimi-code-plan-cn")
    if not key:
        return {"ok": False, "error": "no key"}
    try:
        data = http_json("https://api.kimi.com/coding/v1/usages", key)
        usages = data.get("usages") or {}
        five = usages.get("limit_5h") or {}
        month_code = usages.get("limit_month_code") or {}
        month_total = usages.get("limit_month_total") or {}
        booster = ((data.get("booster_wallet") or {}).get("balance") or {})
        return {
            "ok": True,
            "fiveHourUsed": five.get("used_ratio"),
            "fiveHourResetsAt": five.get("reset_time"),
            "monthCodeUsed": month_code.get("used_ratio"),
            "monthCodeResetsAt": month_code.get("reset_time"),
            "monthTotalUsed": month_total.get("used_ratio"),
            "monthTotalResetsAt": month_total.get("reset_time"),
            "boostBalanceCents": ((booster.get("combinedMoneyLeft") or {}).get("priceInCents")),
        }
    except Exception as exc:  # noqa: BLE001
        return {"ok": False, "error": type(exc).__name__}


def query_minimax(keys: dict[str, str]) -> dict:
    key = keys.get("minimax-cn-coding-plan")
    if not key:
        return {"ok": False, "error": "no key"}
    try:
        data = http_json(
            "https://api.minimaxi.com/v1/api/openplatform/coding_plan/remains", key
        )
        remains = (data.get("model_remains") or [{}])[0]
        return {
            "ok": True,
            "model": remains.get("model_name"),
            "fiveHourRemainingPct": remains.get("current_interval_remaining_percent"),
            "fiveHourStatus": remains.get("current_interval_status"),
            "weeklyRemainingPct": remains.get("current_weekly_remaining_percent"),
            "weeklyStatus": remains.get("current_weekly_status"),
            "weeklyResetsAt": remains.get("weekly_end_time"),
        }
    except Exception as exc:  # noqa: BLE001
        return {"ok": False, "error": type(exc).__name__}


def heuristic_alibaba_used_pct(node: object) -> float | None:
    """Best-effort extraction of a used percentage from `bl usage token-plan` JSON."""
    if isinstance(node, dict):
        for k, v in node.items():
            lk = k.lower()
            if isinstance(v, (int, float)) and (
                "used" in lk and ("percent" in lk or "ratio" in lk or "pct" in lk)
            ):
                value = float(v)
                if "ratio" in lk and value <= 1:
                    value *= 100
                return value
            got = heuristic_alibaba_used_pct(v)
            if got is not None:
                return got
    elif isinstance(node, list):
        for x in node:
            got = heuristic_alibaba_used_pct(x)
            if got is not None:
                return got
    return None


def query_alibaba() -> dict:
    bl = find_bl()
    if not bl:
        return {"ok": False, "error": "bl cli not found"}
    try:
        env = os.environ.copy()
        env["PATH"] = os.path.dirname(bl) + os.pathsep + env.get("PATH", "")
        proc = subprocess.run(
            [bl, "usage", "token-plan", "--output", "json", "--config", BL_PROFILE],
            capture_output=True,
            text=True,
            timeout=25,
            env=env,
        )
        if proc.returncode != 0:
            msg = (proc.stderr or proc.stdout or "").strip().splitlines()
            first = msg[0][:120] if msg else "bl failed"
            if "No console access token" in first or "Not authenticated" in first:
                first = f"profile '{BL_PROFILE}' not logged in: run `bl auth login --oauth --config {BL_PROFILE}`"
            return {"ok": False, "error": first}
        raw = proc.stdout.strip()
        start = raw.find("{")
        if start < 0:
            return {"ok": False, "error": "no json output"}
        # bl may print an update warning JSON after the payload; only decode the first object.
        payload, _ = json.JSONDecoder().raw_decode(raw[start:])
        pct = payload.get("per1MonthPercentage")
        used = float(pct) * 100 if isinstance(pct, (int, float)) else heuristic_alibaba_used_pct(payload)
        return {
            "ok": payload.get("hasQuotaData") is not False,
            "hasQuotaData": payload.get("hasQuotaData"),
            "usedPct": used,
            "resetsAt": payload.get("per1MonthResetTime"),
            "raw": payload,
        }
    except Exception as exc:  # noqa: BLE001
        return {"ok": False, "error": type(exc).__name__}


def main() -> None:
    keys = read_keys()
    snapshot = {
        "fetchedAt": int(time.time() * 1000),
        "providers": {
            "opencode-go": query_go(),
            "zhipu": query_zhipu(keys),
            "kimi": query_kimi(keys),
            "minimax": query_minimax(keys),
            "alibaba": query_alibaba(),
        },
    }
    tmp = OUT_PATH + ".tmp"
    with open(tmp, "w", encoding="utf-8") as fh:
        json.dump(snapshot, fh, ensure_ascii=False, indent=2)
    os.replace(tmp, OUT_PATH)


if __name__ == "__main__":
    main()
