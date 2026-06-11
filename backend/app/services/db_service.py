import json
import logging
import os
import tempfile
import threading
import uuid
from datetime import datetime
from app.core.config import settings

log = logging.getLogger("fintrack.db")

_lock = threading.Lock()

_REQUIRED_FIELDS = {"amount", "currency", "type", "category", "reason"}


def _read_db() -> dict:
    try:
        with open(settings.DB_PATH, "r", encoding="utf-8") as f:
            return json.load(f)
    except (FileNotFoundError, json.JSONDecodeError):
        return {"records": []}


def _write_db(data: dict) -> None:
    # atomic write: dump to temp file then replace — survives crashes/SIGTERM
    db_path = os.path.abspath(settings.DB_PATH)
    dir_name = os.path.dirname(db_path)
    os.makedirs(dir_name, exist_ok=True)
    with tempfile.NamedTemporaryFile(
        "w", dir=dir_name, delete=False, suffix=".tmp", encoding="utf-8"
    ) as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
        temp_path = f.name
    os.replace(temp_path, db_path)


def get_all_records() -> list[dict]:
    with _lock:
        records = _read_db().get("records", [])
    log.info("get_all_records: returned %d records", len(records))
    return records


_VALID_TYPES = {"income", "expense"}
_VALID_CURRENCIES = {"USD", "EUR", "TMT", "RUB", "TRY"}


def _validate_record(record: dict) -> None:
    missing = _REQUIRED_FIELDS - record.keys()
    if missing:
        raise ValueError(f"LLM response missing required fields: {missing}")

    try:
        amount = float(record["amount"])
    except (TypeError, ValueError):
        raise ValueError(f"Invalid amount value: {record['amount']!r}")
    if amount <= 0:
        raise ValueError(f"Amount must be positive, got: {amount}")

    if not record["currency"]:
        raise ValueError("Currency must not be empty")

    if record["type"] not in _VALID_TYPES:
        raise ValueError(f"Invalid type {record['type']!r}, must be one of {_VALID_TYPES}")

    if not record["category"]:
        raise ValueError("Category must not be empty")

    if not str(record["reason"]).strip():
        raise ValueError("Reason must not be empty")


def save_record(record: dict) -> dict:
    _validate_record(record)

    with _lock:
        data = _read_db()
        record["id"] = str(uuid.uuid4())
        record.setdefault("date", datetime.now().isoformat())
        data["records"].append(record)
        _write_db(data)
        log.info("save_record: saved id=%s  amount=%s %s  type=%s", record["id"], record["amount"], record["currency"], record["type"])
        return record
