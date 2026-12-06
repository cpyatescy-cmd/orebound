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


def load_event() -> dict:
    if not EVENT_PATH or not os.path.exists(EVENT_PATH):
        return {}
    with open(EVENT_PATH, "r", encoding="utf-8") as handle:
        return json.load(handle)


def label_names(issue: dict) -> set[str]:
    return {str(label.get("name", "")) for label in issue.get("labels", [])}


def strip_prefix(title: str) -> str:
    return re.sub(r"^\s*\[(?:bug|crash|feature)\]\s*", "", title, flags=re.I).strip()


def short_title(title: str, limit: int = 90) -> str:
    clean = re.sub(r"\s+", " ", strip_prefix(title)).strip()
    if not clean:
        return "reported behaviour"
    return clean if len(clean) <= limit else clean[: limit - 3] + "..."


def linked_feature_exists(issue_number: int) -> str:
    query = f'repo:{REPO} is:issue label:feature-request "Derived from #{issue_number}" in:body'
    status, data = api("GET", "/search/issues?" + urllib.parse.urlencode({"q": query, "per_page": 1}))
    if status == 200 and isinstance(data, dict) and data.get("items"):
        item = data["items"][0]
        return str(item.get("html_url", ""))
    return ""


def create_feature_request(issue: dict, kind: str) -> str:
    number = int(issue.get("number", 0))
    existing = linked_feature_exists(number)
    if existing:
        return existing
    title = f"[Feature] Harden: {short_title(issue.get('title', ''))}"
    body = "\n".join(
        [
            "## Missing capability",
            "",
            f"This request was generated from the {kind} report #{number}.",
            "The report is treated as evidence of a missing feature or missing guard rail,",
            "not only as a one-off defect.",
            "",
            f"Derived from #{number}",
            "",
            "## Suggested scope",
            "",
            "- [ ] Reproduce the reported path and capture the failing state",
            "- [ ] Add a regression check to the headless suite",
            "- [ ] Implement the missing capability or defensive guard",
            "- [ ] Update `README.md` / `docs/` for the new behaviour",
            "- [ ] Verify the fix on desktop and mobile controls",
            "",
            "## Source report",
            "",
            f"- Title: {issue.get('title', '')}",
            f"- Author association: {issue.get('author_association', 'NONE')}",
            f"- Link: {issue.get('html_url', '')}",
        ]
    )
    ensure_label("feature-request")
    ensure_label("needs-triage")
    status, data = api(
        "POST",
        f"/repos/{REPO}/issues",
        {
            "title": title,
            "body": body,
            "labels": ["feature-request", "needs-triage"],
        },
    )
    if status in (200, 201) and isinstance(data, dict):
        return str(data.get("html_url", ""))
    print(f"feature request creation failed: {status} {data}", file=sys.stderr)
    return ""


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
    title = str(issue.get("title", ""))
    lower = title.lower()

    if "feature-request" in labels or lower.startswith("[feature]"):
        add_labels(number, ["feature-request"])
        print(f"#{number} is a feature request")
        return 0

    kind = "crash" if ("crash" in labels or lower.startswith("[crash]")) else "bug"
    if "auto-triaged" in labels:
        print(f"#{number} already triaged")
        return 0

    add_labels(number, [kind, "needs-triage", "auto-triaged"])
    feature_url = create_feature_request(issue, kind)
    lines = [
        "### Automated triage",
        "",
        f"This report was classified as **{kind}**.",
        "It has been added to the feature-request backlog because a durable fix may need a",
        "missing capability or guard rail, not only a one-line patch.",
    ]
    if feature_url:
        lines += ["", f"- Linked feature request: {feature_url}"]
    lines += [
        "",
        "A maintainer can add the `autofix` label to ask the automated fixer to open a PR.",
        "Public reports never trigger automatic code changes without that review gate.",
    ]
    comment(number, "\n".join(lines))
    print(f"triaged #{number} as {kind}; feature={feature_url or 'n/a'}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
