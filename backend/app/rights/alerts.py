"""Internal alerts to the designated rights admin. Never sent to claimants and
never contain claimant details.

Every alert is stored in rights_alerts (shown in the rights admin page). It is
also delivered to whichever channels are configured:
  RIGHTS_ALERT_WEBHOOK_URL       JSON POST {"text": ...} (Slack/Discord/Teams style)
  RIGHTS_ALERT_EMAIL_TO          plus RIGHTS_SMTP_HOST, RIGHTS_SMTP_PORT,
                                 RIGHTS_SMTP_USER, RIGHTS_SMTP_PASSWORD, RIGHTS_SMTP_FROM
"""
from __future__ import annotations

import json
import logging
import os
import smtplib
import sqlite3
import threading
from email.message import EmailMessage
from typing import Optional

from app.rights import store

logger = logging.getLogger("bhaktidhara.rights.alerts")


def configured_channels() -> dict:
    return {
        "dashboard": True,
        "webhook": bool(os.getenv("RIGHTS_ALERT_WEBHOOK_URL")),
        "email": bool(os.getenv("RIGHTS_ALERT_EMAIL_TO") and os.getenv("RIGHTS_SMTP_HOST")),
    }


def _deliver(alert_id: int, level: str, message: str, db_path: str) -> None:
    results = {}
    url = os.getenv("RIGHTS_ALERT_WEBHOOK_URL", "").strip()
    if url:
        try:
            import requests

            resp = requests.post(url, json={"text": f"[BhaktiDhara rights][{level}] {message}"}, timeout=10)
            results["webhook"] = resp.status_code
        except Exception as exc:  # noqa: BLE001
            results["webhook"] = f"error: {type(exc).__name__}"
    to = os.getenv("RIGHTS_ALERT_EMAIL_TO", "").strip()
    host = os.getenv("RIGHTS_SMTP_HOST", "").strip()
    if to and host:
        try:
            msg = EmailMessage()
            msg["Subject"] = f"[BhaktiDhara rights] {'URGENT: ' if level == 'urgent' else ''}{message[:80]}"
            msg["From"] = os.getenv("RIGHTS_SMTP_FROM", "rights-alerts@bhaktidharaapp.in")
            msg["To"] = to
            msg.set_content(message + "\n\nOpen the rights admin page to review. This is an internal alert.")
            with smtplib.SMTP(host, int(os.getenv("RIGHTS_SMTP_PORT", "587")), timeout=15) as smtp:
                smtp.starttls()
                user = os.getenv("RIGHTS_SMTP_USER", "")
                if user:
                    smtp.login(user, os.getenv("RIGHTS_SMTP_PASSWORD", ""))
                smtp.send_message(msg)
            results["email"] = "sent"
        except Exception as exc:  # noqa: BLE001
            results["email"] = f"error: {type(exc).__name__}"
    if not results:
        return
    try:
        conn = store.connect(db_path)
        conn.execute("UPDATE rights_alerts SET delivery_json = ? WHERE id = ?", (json.dumps(results), alert_id))
        conn.commit()
        conn.close()
    except Exception:  # noqa: BLE001
        logger.exception("could not record alert delivery")


def raise_alert(
    conn: sqlite3.Connection,
    *,
    case_id: Optional[int],
    level: str,
    kind: str,
    message: str,
) -> int:
    cur = conn.execute(
        "INSERT INTO rights_alerts (created_at, case_id, level, kind, message) VALUES (?, ?, ?, ?, ?)",
        (store.iso(store.utc_now()), case_id, level, kind, message[:1000]),
    )
    alert_id = cur.lastrowid
    channels = configured_channels()
    if channels["webhook"] or channels["email"]:
        db_path = conn.execute("PRAGMA database_list").fetchone()[2]
        threading.Thread(target=_deliver, args=(alert_id, level, message, db_path), daemon=True).start()
    logger.warning("rights alert [%s] %s", level, message)
    return alert_id


def list_alerts(conn: sqlite3.Connection, include_acknowledged: bool = False) -> list:
    sql = "SELECT * FROM rights_alerts"
    if not include_acknowledged:
        sql += " WHERE acknowledged_at IS NULL"
    sql += " ORDER BY CASE level WHEN 'urgent' THEN 0 ELSE 1 END, created_at DESC LIMIT 200"
    return [dict(r) for r in conn.execute(sql).fetchall()]


def acknowledge(conn: sqlite3.Connection, alert_id: int, staff_id: int) -> bool:
    cur = conn.execute(
        "UPDATE rights_alerts SET acknowledged_by = ?, acknowledged_at = ? WHERE id = ? AND acknowledged_at IS NULL",
        (staff_id, store.iso(store.utc_now()), alert_id),
    )
    return bool(cur.rowcount)
