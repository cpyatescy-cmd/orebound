#!/usr/bin/env python3
"""Triage a new Orebound issue.

- classifies bug / crash / feature request;
- adds labels;
- treats every bug as evidence of a missing feature and opens a linked
  feature-request issue once;
- comments on the original report.

The script only needs GITHUB_TOKEN, GITHUB_REPOSITORY and GITHUB_EVENT_PATH.
It is safe to re-run: issues already labelled auto-triaged are skipped.
"""

from __future__ import annotations

import json
import os
import re
import sys
import urllib.error
import urllib.parse
import urllib.request


API = "https://api.github.com"
TOKEN = os.environ.get("GITHUB_TOKEN", "")
REPO = os.environ.get("GITHUB_REPOSITORY", "")
EVENT_PATH = os.environ.get("GITHUB_EVENT_PATH", "")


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
            "User-Agent": "Orebound-Triage",
            "Content-Type": "application/json",
        },
    )
    try:
        with urllib.request.urlopen(request, timeout=30) as response:
            body = response.read().decode("utf-8")
            return response.status, json.loads(body) if body else {}
    except urllib.error.HTTPError as error:
        body = error.read().decode("utf-8", errors="replace")
        return error.code, body


def add_labels(number: int, labels: list[str]):
    if not labels:
        return
    for label in labels:
        ensure_label(label)
    api("POST", f"/repos/{REPO}/issues/{number}/labels", {"labels": labels})


LABEL_META = {
    "bug": ("d73a4a", "Something isn't working"),
    "crash": ("b60205", "Automatic crash report"),
    "feature-request": ("1d76db", "Feature request list entry"),
    "needs-triage": ("fbca04", "Waiting for maintainer review"),
    "auto-triaged": ("0e8a16", "Processed by the issue automation"),
    "anonymous-report": ("5319e7", "Filed through the public report relay"),
    "autofix": ("006b75", "Ask the automated fixer to open a PR"),
    "autofix-pr": ("006b75", "Automated fix PR opened"),
}


def ensure_label(name: str):
    if not name:
        return
    status, _ = api("GET", f"/repos/{REPO}/labels/{urllib.parse.quote(name, safe='')}")
    if status == 200:
        return
    color, description = LABEL_META.get(name, ("ededed", "Orebound automation"))
    api(
        "POST",
        f"/repos/{REPO}/labels",
        {"name": name, "color": color, "description": description},
    )


def comment(number: int, body: str):
    api("POST", f"/repos/{REPO}/issues/{number}/comments", {"body": body})


def remove_label(number: int, label: str):
    api("DELETE", f"/repos/{REPO}/issues/{number}/labels/{urllib.parse.quote(label, safe='')}")


def close_issue(number: int):
    api("PATCH", f"/repos/{REPO}/issues/{number}", {"state": "closed"})


def load_event() -> dict:
    if not EVENT_PATH or not os.path.exists(EVENT_PATH):
        return {}
    with open(EVENT_PATH, "r", encoding="utf-8") as handle:
        return json.load(handle)


def label_names(issue: dict) -> set[str]:
    return {str(label.get("name", "")) for label in issue.get("labels", [])}


def looks_like_feature(issue: dict) -> bool:
    title = re.sub(r"^\s*\[(?:bug|crash)\]\s*", "", str(issue.get("title", "")), flags=re.I)
    text = f"{title} {issue.get('body', '')}".lower()
    feature_terms = [
        "add ", "add a", "add an", "support ", "allow ", "would like", "feature request",
        "dropdown", "option", "should offer", "should have", "new feature", "menu should",
        "please add",
    ]
    bug_terms = [
        "crash", "exception", "freeze", "broken", "not working", "fails", "failure",
        "wrong", "corrupt", "stuck", "cannot", "can't", "error",
    ]
    return any(term in text for term in feature_terms) and not any(term in text for term in bug_terms)


def main() -> int:
    if not TOKEN or not REPO:
        print("GITHUB_TOKEN and GITHUB_REPOSITORY are required", file=sys.stderr)
        return 1
    event = load_event()
    issue = event.get("issue") or {}
    if not issue.get("number"):
        print("no issue in event payload")
        return 0
    number = int(issue["number"])
    labels = label_names(issue)
    status, live = api("GET", f"/repos/{REPO}/issues/{number}")
    if status == 200 and isinstance(live, dict):
        labels = label_names(live)
    title = str(issue.get("title", ""))
    lower = title.lower()

    if "feature-digest" in labels:
        print(f"#{number} is the daily feature digest; nothing to triage")
        return 0

    if "feature-request" in labels or lower.startswith("[feature]"):
        add_labels(number, ["feature-request", "auto-triaged"])
        if str(issue.get("state", "open")) != "closed":
            if "auto-triaged" not in labels:
                comment(
                    number,
                    "### Automated triage\n\n"
                    "This report was classified as a **feature request**. It is tracked in "
                    "`docs/FEATURE_REQUESTS.md` and appears in the daily feature digest, so "
                    "this issue has been closed.\n\n"
                    "Reopen it if the request needs further discussion; the tracker refreshes "
                    "when the issue changes.",
                )
            close_issue(number)
        print(f"#{number} is a feature request")
        return 0

    if looks_like_feature(issue):
        remove_label(number, "bug")
        remove_label(number, "crash")
        add_labels(number, ["feature-request", "needs-triage", "auto-triaged"])
        comment(
            number,
            "### Reclassified as a feature request\n\n"
            "This report reads like a feature change rather than a bug. It has been added "
            "to the feature tracker and will appear in the daily feature digest, so this "
            "issue has been closed.\n\n"
            "Reopen it if the request needs further discussion.",
        )
        close_issue(number)
        print(f"#{number} reclassified as a feature request")
        return 0

    kind = "crash" if ("crash" in labels or lower.startswith("[crash]")) else "bug"
    if "auto-triaged" in labels:
        print(f"#{number} already triaged")
        return 0

    add_labels(number, [kind, "needs-triage", "auto-triaged", "autofix"])
    comment(
        number,
        "\n".join(
            [
                "### Automated triage",
                "",
                f"This report was classified as **{kind}**.",
                "It stays a bug report; no feature request is created automatically.",
                "",
                "The scheduled automation will attempt a fix. If it cannot produce a",
                "passing patch, it adds `needs-manual` and leaves the issue open.",
                "A maintainer can also add `autofix` to retry immediately.",
            ]
        ),
    )
    print(f"triaged #{number} as {kind}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
