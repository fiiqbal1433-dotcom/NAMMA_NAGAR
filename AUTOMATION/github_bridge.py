"""Safeguarded GitHub-to-Antigravity automated task bridge.

Reads open tasks from the private repository fiiqbal1433-dotcom/NAMMA_NAGAR,
executes only explicitly allowlisted, owner-authored tasks (no arbitrary shell
commands, no credit-spending actions), prevents duplicate/loop execution via
AUTOMATION/logs/bridge_state.json, guards against dirty worktrees/locks, and
posts sanitized execution reports back to the originating GitHub issue.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

REPO = "fiiqbal1433-dotcom/NAMMA_NAGAR"
ALLOWED_OWNER = "fiiqbal1433-dotcom"
ROOT = Path(r"C:\NAMMA_NAGAR")
LOGS_DIR = ROOT / "AUTOMATION" / "logs"
LOCKS_DIR = ROOT / "AUTOMATION" / "locks"
STATE_FILE = LOGS_DIR / "bridge_state.json"
BRIDGE_LOCK = LOCKS_DIR / "github_bridge.lock"
REPORT_MARKER = "<!-- antigravity-bridge-report -->"

# Strict allowlist of non-destructive, non-billable local verification tasks.
ALLOWLISTED_ACTIONS = {
    "bridge_ping",
    "run_pytest",
    "run_openvino_cpu",
    "verify_godot_cli",
    "verify_blender_cli",
    "run_blender_script",
    "git_sync_ff",
}

TASK_PATTERN = re.compile(
    r"ANTIGRAVITY_TASK:\s*(?P<action>[a-zA-Z0-9_]+)(?:\s+ARGS:\s*(?P<args>\{[^\n\r]*\}))?"
)


def run_cmd(cmd: list[str], cwd: Path = ROOT, timeout: int = 120) -> tuple[int, str, str]:
    env = os.environ.copy()
    env["GIT_TERMINAL_PROMPT"] = "0"
    proc = subprocess.run(
        cmd,
        cwd=str(cwd),
        env=env,
        capture_output=True,
        text=True,
        timeout=timeout,
    )
    return proc.returncode, proc.stdout.strip(), proc.stderr.strip()


def load_state() -> dict:
    if STATE_FILE.is_file():
        return json.loads(STATE_FILE.read_text(encoding="utf-8"))
    return {"processed": {}}


def save_state(state: dict) -> None:
    LOGS_DIR.mkdir(parents=True, exist_ok=True)
    STATE_FILE.write_text(json.dumps(state, indent=2), encoding="utf-8")


def acquire_lock() -> None:
    LOCKS_DIR.mkdir(parents=True, exist_ok=True)
    if BRIDGE_LOCK.exists():
        raise RuntimeError(f"Bridge lock already active: {BRIDGE_LOCK}")
    other_locks = [p.name for p in LOCKS_DIR.glob("*.lock") if p != BRIDGE_LOCK]
    if other_locks:
        raise RuntimeError(f"Conflicting studio lock(s) active: {', '.join(other_locks)}")
    BRIDGE_LOCK.write_text(
        json.dumps({"owner": "AntigravityBridge", "pid": os.getpid(), "time": datetime.now(timezone.utc).isoformat()}),
        encoding="utf-8",
    )


def release_lock() -> None:
    if BRIDGE_LOCK.exists():
        BRIDGE_LOCK.unlink(missing_ok=True)


def sanitize_output(text: str, limit: int = 1200) -> str:
    # Redact any accidental bearer/token strings before posting to GitHub.
    redacted = re.sub(r"(Bearer\s+|gh[pousr]_|sk-[a-zA-Z0-9-]+|msy_)[A-Za-z0-9._-]+", r"\1[REDACTED]", text)
    if len(redacted) > limit:
        return redacted[:limit] + "\n... [truncated]"
    return redacted


def execute_allowlisted_action(action: str, args: dict) -> tuple[bool, str]:
    venv_py = str(ROOT / ".venv" / "Scripts" / "python.exe")
    pytest_exe = str(ROOT / ".venv" / "Scripts" / "pytest.exe")

    if action == "bridge_ping":
        code, out, err = run_cmd([pytest_exe, str(ROOT / "TESTS" / "test_studio_integration.py"), "-q"])
        return code == 0, f"bridge_ping pytest exit={code}\n{out}\n{err}".strip()

    if action == "run_pytest":
        code, out, err = run_cmd([pytest_exe, str(ROOT / "TESTS"), "-v"])
        return code == 0, f"pytest exit={code}\n{out}\n{err}".strip()

    if action == "run_openvino_cpu":
        model = str(ROOT / "TESTS" / "tmp" / "test_nav_mlp.onnx")
        code, out, err = run_cmd([venv_py, str(ROOT / "AUTOMATION" / "ai_inference_test.py"), "--model", model, "--runs", "50"])
        return code == 0, f"openvino_cpu exit={code}\n{out}\n{err}".strip()

    if action == "verify_godot_cli":
        code, out, err = run_cmd(["godot", "--headless", "--version"])
        return code == 0, f"godot_cli exit={code} output={out} {err}".strip()

    if action == "verify_blender_cli":
        code, out, err = run_cmd(["blender", "--background", "--version"])
        first_line = (out or err).splitlines()[0] if (out or err) else ""
        return code == 0, f"blender_cli exit={code} output={first_line}".strip()

    if action == "run_blender_script":
        rel = str(args.get("script", "")).strip()
        if not rel:
            return False, "Missing 'script' path in ARGS."
        target = (ROOT / rel).resolve()
        allowed_bases = [(ROOT / "ART" / "scripts").resolve(), (ROOT / "TESTS").resolve()]
        if not any(target == base or base in target.parents for base in allowed_bases) or target.suffix.lower() != ".py":
            return False, f"Rejected script outside ART/scripts or TESTS: {rel}"
        if not target.is_file():
            return False, f"Blender script not found: {target}"
        blend_out = str(ROOT / "TESTS" / "tmp" / f"{target.stem}.blend")
        glb_out = str(ROOT / "TESTS" / "tmp" / f"{target.stem}.glb")
        code, out, err = run_cmd(
            [
                "powershell",
                "-ExecutionPolicy",
                "Bypass",
                "-File",
                str(ROOT / "AUTOMATION" / "run_chatgpt_blender_script.ps1"),
                "-ScriptPath",
                str(target),
                "-BlendOut",
                blend_out,
                "-GlbOut",
                glb_out,
            ],
            timeout=180,
        )
        return code == 0, f"run_blender_script exit={code}\n{out}\n{err}".strip()

    if action == "git_sync_ff":
        code_st, st_out, _ = run_cmd(["git", "status", "--porcelain"])
        if code_st != 0 or st_out:
            return False, "Refused git_sync_ff: working tree is not clean."
        code, out, err = run_cmd(["git", "pull", "--ff-only", "origin", "main"])
        return code == 0, f"git pull --ff-only exit={code}\n{out}\n{err}".strip()

    return False, f"Action '{action}' is not in ALLOWLISTED_ACTIONS."


def extract_candidate_sources(issue: dict) -> list[dict]:
    items = [
        {
            "source_id": f"issue-{issue['number']}-body",
            "author": (issue.get("author") or {}).get("login", ""),
            "text": issue.get("body") or "",
        }
    ]
    for c in issue.get("comments") or []:
        items.append(
            {
                "source_id": f"issue-{issue['number']}-comment-{c.get('id', '')}",
                "author": (c.get("author") or {}).get("login", ""),
                "text": c.get("body") or "",
            }
        )
    return items


def post_issue_report(issue_num: int, status: str, action: str, source_id: str, payload_hash: str, details: str) -> None:
    body = (
        f"{REPORT_MARKER}\n"
        f"### Antigravity Bridge Execution Report\n\n"
        f"- **Status:** `{status}`\n"
        f"- **Action:** `{action}`\n"
        f"- **Source ID:** `{source_id}`\n"
        f"- **Payload SHA-256:** `{payload_hash[:16]}`\n"
        f"- **Timestamp (UTC):** `{datetime.now(timezone.utc).isoformat()}`\n\n"
        f"```text\n{sanitize_output(details)}\n```\n"
    )
    code, out, err = run_cmd(["gh", "issue", "comment", str(issue_num), "--repo", REPO, "--body", body])
    if code != 0:
        raise RuntimeError(f"Failed to post comment on issue #{issue_num}: {err or out}")


def main() -> int:
    parser = argparse.ArgumentParser(description="Poll GitHub issues for approved Antigravity bridge tasks.")
    parser.add_argument("--issue", type=int, default=None, help="Optional specific issue number to inspect")
    parser.add_argument("--max-tasks", type=int, default=2, help="Max tasks to execute per poll cycle")
    parser.add_argument("--dry-run", action="store_true", help="Inspect without executing or commenting")
    args = parser.parse_args()

    acquire_lock()
    try:
        state = load_state()
        processed = state.setdefault("processed", {})

        if args.issue is not None:
            cmd = ["gh", "issue", "view", str(args.issue), "--repo", REPO, "--json", "number,title,state,author,body,comments"]
            code, out, err = run_cmd(cmd)
            if code != 0:
                raise RuntimeError(f"gh issue view failed: {err or out}")
            issues = [json.loads(out)]
        else:
            cmd = ["gh", "issue", "list", "--repo", REPO, "--state", "open", "--limit", "10", "--json", "number,title,state,author,body,comments"]
            code, out, err = run_cmd(cmd)
            if code != 0:
                raise RuntimeError(f"gh issue list failed: {err or out}")
            issues = json.loads(out)

        executed_count = 0
        summary = {"checked_issues": len(issues), "executed": [], "skipped_duplicate": [], "rejected": []}

        for issue in issues:
            if issue.get("state") != "OPEN":
                continue
            for item in extract_candidate_sources(issue):
                text = item["text"]
                if REPORT_MARKER in text:
                    continue
                match = TASK_PATTERN.search(text)
                if not match:
                    continue

                action = match.group("action")
                raw_args = match.group("args") or "{}"
                payload_hash = hashlib.sha256(f"{item['source_id']}::{action}::{raw_args}".encode("utf-8")).hexdigest()
                dedupe_key = f"{item['source_id']}:{payload_hash}"

                if dedupe_key in processed:
                    summary["skipped_duplicate"].append(dedupe_key)
                    continue

                if item["author"] != ALLOWED_OWNER:
                    summary["rejected"].append({"source": item["source_id"], "reason": f"Untrusted author {item['author']}"})
                    continue

                if action not in ALLOWLISTED_ACTIONS:
                    msg = f"Rejected unallowlisted action '{action}'. Allowed: {sorted(ALLOWLISTED_ACTIONS)}"
                    processed[dedupe_key] = {"status": "REJECTED", "reason": msg, "time": datetime.now(timezone.utc).isoformat()}
                    save_state(state)
                    if not args.dry_run:
                        post_issue_report(issue["number"], "REJECTED", action, item["source_id"], payload_hash, msg)
                    summary["rejected"].append({"source": item["source_id"], "reason": msg})
                    continue

                if executed_count >= args.max_tasks:
                    break

                try:
                    parsed_args = json.loads(raw_args)
                except json.JSONDecodeError as exc:
                    parsed_args = {}
                    msg = f"Invalid JSON ARGS: {exc}"
                    processed[dedupe_key] = {"status": "REJECTED", "reason": msg}
                    save_state(state)
                    summary["rejected"].append({"source": item["source_id"], "reason": msg})
                    continue

                if args.dry_run:
                    summary["executed"].append({"issue": issue["number"], "action": action, "dry_run": True})
                    executed_count += 1
                    continue

                t0 = time.perf_counter()
                ok, details = execute_allowlisted_action(action, parsed_args)
                elapsed_ms = round((time.perf_counter() - t0) * 1000.0, 2)
                status = "SUCCESS" if ok else "FAILED"

                # Record BEFORE/WITH posting so failed runs never infinite-loop on subsequent polls.
                processed[dedupe_key] = {
                    "status": status,
                    "action": action,
                    "elapsed_ms": elapsed_ms,
                    "time": datetime.now(timezone.utc).isoformat(),
                }
                save_state(state)

                post_issue_report(
                    issue["number"],
                    status,
                    action,
                    item["source_id"],
                    payload_hash,
                    f"elapsed_ms={elapsed_ms}\n{details}",
                )
                summary["executed"].append({"issue": issue["number"], "action": action, "status": status, "elapsed_ms": elapsed_ms})
                executed_count += 1

        print("BRIDGE_POLL_RESULT:", json.dumps(summary))
        return 0
    finally:
        release_lock()


if __name__ == "__main__":
    raise SystemExit(main())
