#!/usr/bin/env python3
"""Scheduled issue sweep.

Runs every 15 minutes:
1. processes open feature requests with feature_tracker.py;
2. refreshes and commits docs/FEATURE_REQUESTS.md;
3. attempts one open bug fix, commits it to main and closes the issue;
4. leaves the issue open with needs-manual when a fix cannot pass the suite.
"""

from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import autofix_issue  # noqa: E402
import copilot_sweep  # noqa: E402
import feature_list  # noqa: E402
import feature_tracker  # noqa: E402

API = "https://api.github.com"
TOKEN = os.environ.get("GITHUB_TOKEN", "")
REPO = os.environ.get("GITHUB_REPOSITORY", "")

SKIP_LABELS = {
    "needs-manual",
    "autofix-pr",
    "tracked",
    "already-implemented",
    "auto-fix-running",
    "feature-request",
}


def api(method: str, path: str, payload=None):
    data = None if payload is None else json.dumps(payload).encode("utf-8")
    request = urllib.request.Request(
        API + path,
        data=data,
        method=method,
        headers={
            "Accept": "application/vnd.github+json",
            "Authorization": f"Bearer {TOKEN}",
            "X-GitHub-Api-Version": "2022-11-28",
            "User-Agent": "Orebound-Sweep",
            "Content-Type": "application/json",
        },
    )
    try:
        with urllib.request.urlopen(request, timeout=30) as response:
            raw = response.read().decode("utf-8")
            return response.status, json.loads(raw) if raw else {}
    except urllib.error.HTTPError as error:
        return error.code, error.read().decode("utf-8", errors="replace")


def add_label(number: int, label: str):
    api("POST", f"/repos/{REPO}/issues/{number}/labels", {"labels": [label]})


def remove_label(number: int, label: str):
    api("DELETE", f"/repos/{REPO}/issues/{number}/labels/{label}")


def list_open_bugs() -> list[dict]:
    bugs = []
    page = 1
    while True:
        query = urllib.parse.urlencode({"state": "open", "per_page": 100, "page": page})
        status, batch = api("GET", f"/repos/{REPO}/issues?{query}")
        if status != 200 or not isinstance(batch, list):
            break
        for issue in batch:
            if "pull_request" in issue:
                continue
            labels = {str(label.get("name", "")) for label in issue.get("labels", [])}
            title = str(issue.get("title", "")).lower()
            is_bug = "bug" in labels or "crash" in labels or title.startswith(("[bug]", "[crash]"))
            if not is_bug or labels & SKIP_LABELS:
                continue
            bugs.append(issue)
        if len(batch) < 100:
            break
        page += 1
    bugs.sort(key=lambda item: int(item.get("number", 0)))
    return bugs


def run(args: list[str]) -> subprocess.CompletedProcess:
    return subprocess.run(
        args,
        text=True,
        capture_output=True,
        encoding="utf-8",
        errors="replace",
    )


def commit_tracker() -> bool:
    feature_list.main()
    changed = run(["git", "diff", "--quiet", "--", "docs/FEATURE_REQUESTS.md"])
    if changed.returncode == 0:
        print("feature tracker unchanged")
        return False
    run(["git", "config", "user.name", "github-actions[bot]"])
    run(["git", "config", "user.email", "41898282+github-actions[bot]@users.noreply.github.com"])
    run(["git", "add", "docs/FEATURE_REQUESTS.md"])
    committed = run(["git", "commit", "-m", "Update feature request tracker"])
    if committed.returncode != 0:
        print(committed.stderr)
        return False
    pushed = run(["git", "push", "origin", "HEAD:main"])
    if pushed.returncode != 0:
        print(pushed.stderr)
        return False
    return True


def main() -> int:
    if not TOKEN or not REPO:
        print("GITHUB_TOKEN and GITHUB_REPOSITORY are required", file=sys.stderr)
        return 1
    run(["git", "config", "user.name", "github-actions[bot]"])
    run(["git", "config", "user.email", "41898282+github-actions[bot]@users.noreply.github.com"])
    run(["git", "pull", "--rebase", "origin", "main"])
    shutil.rmtree(Path("scripts/ci/__pycache__"), ignore_errors=True)

    print("processing open feature requests")
    feature_tracker.run()
    commit_tracker()

    bugs = list_open_bugs()
    if not bugs:
        print("no open bug reports need attention")
        return 0
    issue = bugs[0]
    number = int(issue.get("number", 0))
    print(f"attempting bug #{number}: {issue.get('title', '')}")
    add_label(number, "auto-fix-running")
    try:
        provider = os.environ.get("AUTOFIX_PROVIDER", "copilot")
        if provider == "copilot":
            fixed = copilot_sweep.process_issue(issue, mode="commit")
        else:
            fixed = autofix_issue.process_issue(issue, mode="commit")
    finally:
        remove_label(number, "auto-fix-running")
    print(f"bug #{number}: {'fixed and closed' if fixed else 'left open for manual intervention'}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
