import httpx
import json
import logging
import time
from datetime import datetime
from app.core.config import settings
from app.services import db_service

log = logging.getLogger("fintrack.llm")

_OLLAMA_TIMEOUT = 90.0


def process_message(transcript: str, history: list[dict]) -> dict:
    """Returns: {"reply": str, "saved_record": dict | None}"""
    records = db_service.get_all_records()[-100:]
    records_json = json.dumps(records, ensure_ascii=False, indent=2)
    current_datetime = datetime.now().strftime("%Y-%m-%d %H:%M")

    system_prompt = f"""You are a personal finance assistant. The user talks to you via voice.
Your job is to:
1. If the user mentions a financial transaction (spending or income), extract it and respond with a JSON block to save it.
2. If the user asks a question about their finances, answer it using the records provided.
3. For general conversation, respond naturally and helpfully.

Current financial records (use these to answer questions):
{records_json}

RESPONSE FORMAT RULES — follow exactly:
- If you need to SAVE a new transaction, respond ONLY with this exact format:
  ACTION:SAVE
  {{"amount": <number>, "currency": "<USD|EUR|TMT|RUB|TRY|other>", "type": "<income|expense>", "category": "<food|transport|entertainment|health|salary|other>", "reason": "<short description>"}}

- If you are answering a question or chatting, respond ONLY with:
  ACTION:REPLY
  <your short natural reply here, max 2-3 sentences>

Never mix formats. Never add extra explanation outside the format.
Today's date and time: {current_datetime}"""

    messages = [{"role": "system", "content": system_prompt}]
    for msg in history:
        role = msg.get("role", "")
        content = msg.get("content", "")
        if role in ("user", "assistant") and content:
            messages.append({"role": role, "content": content})
    messages.append({"role": "user", "content": transcript})

    log.info("ollama request: model=%s  messages=%d  url=%s", settings.OLLAMA_MODEL, len(messages), settings.OLLAMA_BASE_URL)
    t0 = time.perf_counter()
    try:
        response = httpx.post(
            f"{settings.OLLAMA_BASE_URL}/api/chat",
            json={"model": settings.OLLAMA_MODEL, "messages": messages, "stream": False},
            timeout=_OLLAMA_TIMEOUT,
        )
        response.raise_for_status()
    except httpx.ConnectError as exc:
        log.error("ollama UNREACHABLE at %s: %s", settings.OLLAMA_BASE_URL, exc)
        raise
    except httpx.TimeoutException as exc:
        log.error("ollama TIMEOUT after %.2fs: %s", time.perf_counter() - t0, exc)
        raise
    except httpx.HTTPStatusError as exc:
        log.error("ollama HTTP %d: %s", exc.response.status_code, exc.response.text[:200])
        raise

    elapsed = time.perf_counter() - t0
    body = response.json()
    raw = (body.get("message") or {}).get("content", "").strip()
    if not raw:
        log.error("ollama unexpected response shape: %r", body)
        raise ValueError(f"Unexpected Ollama response: {body}")
    log.info("ollama response in %.2fs — raw=%r", elapsed, raw[:120])

    return _parse_llm_response(raw)


def _parse_llm_response(raw: str) -> dict:
    if raw.startswith("ACTION:SAVE"):
        try:
            json_part = raw[len("ACTION:SAVE"):].strip()
            data = json.loads(json_part)
            saved = db_service.save_record(data)
            reply = (
                f"Got it! Saved {data.get('type', 'expense')} of "
                f"{data.get('amount')} {data.get('currency')} for {data.get('reason', '')}."
            ).strip()
            return {"reply": reply, "saved_record": saved}
        except ValueError as e:
            return {"reply": f"I understood a transaction but the data was incomplete: {e}", "saved_record": None}
        except Exception as e:
            return {"reply": f"I understood a transaction but couldn't save it: {e}", "saved_record": None}
    elif raw.startswith("ACTION:REPLY"):
        reply = raw[len("ACTION:REPLY"):].strip()
        return {"reply": reply, "saved_record": None}
    else:
        return {"reply": raw, "saved_record": None}
