"""Dispatch scheduled order reminders through the CIME API.

Intended to run from a Render Cron Job. Credentials are read only from the
process environment and are never printed.
"""
import os
from urllib.parse import urlparse

import httpx


def main() -> None:
    base = os.environ.get("CIME_API_BASE_URL", "").strip().rstrip("/")
    secret = os.environ.get("NOTIFICATION_DISPATCH_SECRET", "")
    parsed = urlparse(base)
    if parsed.scheme != "https" or not parsed.hostname or parsed.username or parsed.password:
        raise SystemExit("CIME_API_BASE_URL must be a public HTTPS URL.")
    if len(secret) < 32:
        raise SystemExit("NOTIFICATION_DISPATCH_SECRET must contain at least 32 characters.")

    response = httpx.post(
        f"{base}/api/v1/internal/notifications/dispatch",
        headers={"Authorization": f"Bearer {secret}"},
        timeout=30,
    )
    if response.status_code < 200 or response.status_code >= 300:
        raise SystemExit(f"Notification dispatch failed with HTTP {response.status_code}.")
    result = response.json()
    print(
        "Notification dispatch completed: "
        f"queued={result.get('queued', 0)}, "
        f"sent={result.get('sent', 0)}, "
        f"failed={result.get('failed', 0)}, "
        f"not_configured={result.get('not_configured', 0)}"
    )


if __name__ == "__main__":
    main()
