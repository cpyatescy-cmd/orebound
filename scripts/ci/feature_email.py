#!/usr/bin/env python3
"""Send the daily feature-request digest by email.

Environment:
- SMTP_HOST, SMTP_PORT (default 587), SMTP_USER, SMTP_PASSWORD
- SMTP_STARTTLS (default true)
- FEATURE_EMAIL_FROM, FEATURE_EMAIL_TO (comma separated)

If the mail settings are missing the script exits successfully without sending.
"""

from __future__ import annotations

import os
import smtplib
import ssl
import sys
from datetime import date
from email.mime.text import MIMEText
from pathlib import Path


def main() -> int:
    host = os.environ.get("SMTP_HOST", "").strip()
    to_raw = os.environ.get("FEATURE_EMAIL_TO", "").strip()
    from_addr = os.environ.get("FEATURE_EMAIL_FROM", "").strip() or os.environ.get("SMTP_USER", "").strip()
    if not host or not to_raw or not from_addr:
        print("Feature email skipped: SMTP_HOST, FEATURE_EMAIL_TO and FEATURE_EMAIL_FROM are not configured.")
        return 0
    tracker = Path("docs/FEATURE_REQUESTS.md")
    body = tracker.read_text(encoding="utf-8") if tracker.exists() else "No feature tracker found."
    recipients = [item.strip() for item in to_raw.split(",") if item.strip()]
    if not recipients:
        print("Feature email skipped: no recipients.")
        return 0
    message = MIMEText(body, "plain", "utf-8")
    message["Subject"] = f"Orebound feature tracker — {date.today().isoformat()}"
    message["From"] = from_addr
    message["To"] = ", ".join(recipients)
    port = int(os.environ.get("SMTP_PORT", "587"))
    starttls = os.environ.get("SMTP_STARTTLS", "true").lower() != "false"
    user = os.environ.get("SMTP_USER", "").strip()
    password = os.environ.get("SMTP_PASSWORD", "")
    try:
        with smtplib.SMTP(host, port, timeout=30) as server:
            if starttls:
                server.starttls(context=ssl.create_default_context())
            if user:
                server.login(user, password)
            server.sendmail(from_addr, recipients, message.as_string())
    except Exception as error:  # noqa: BLE001 - surface mail failures in the workflow
        print(f"Feature email failed: {error}", file=sys.stderr)
        return 1
    print(f"Feature email sent to {len(recipients)} recipient(s).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
