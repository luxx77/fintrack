import asyncio
import json
import logging
import time
import httpx
from fastapi import APIRouter, File, Form, HTTPException, UploadFile
from app.models.schemas import ChatResponse
from app.services import transcription_service, llm_service

router = APIRouter()
log = logging.getLogger("fintrack.chat")

_TOTAL_TIMEOUT = 180.0  # whisper-medium on CPU ~30-50s + llama3.1:8b ~30-60s


@router.post("/chat/voice", response_model=ChatResponse)
async def voice_chat(
    audio: UploadFile = File(...),
    history: str = Form(default="[]"),
) -> ChatResponse:
    file_bytes = await audio.read()
    log.info("voice_chat: received %d bytes, filename=%s", len(file_bytes), audio.filename)

    if not file_bytes:
        log.warning("voice_chat: empty audio file rejected")
        raise HTTPException(status_code=400, detail="Empty audio file")

    try:
        history_list = json.loads(history)
        if not isinstance(history_list, list):
            history_list = []
    except (json.JSONDecodeError, ValueError):
        history_list = []
    log.info("voice_chat: history has %d messages", len(history_list))

    try:
        result, transcript = await asyncio.wait_for(
            _process(file_bytes, audio.filename or "voice.m4a", history_list),
            timeout=_TOTAL_TIMEOUT,
        )
    except asyncio.TimeoutError:
        log.error("voice_chat: TIMEOUT after %.0fs budget exhausted", _TOTAL_TIMEOUT)
        raise HTTPException(status_code=504, detail="Processing timed out — Whisper or Ollama took too long")
    except httpx.TimeoutException as exc:
        log.error("voice_chat: httpx timeout from Ollama: %s", exc)
        raise HTTPException(status_code=504, detail="Ollama request timed out")

    if result is None:
        log.warning("voice_chat: empty transcript — returning early")
        return ChatResponse(
            reply="I couldn't make out what you said. Please try again.",
            transcript="",
        )

    log.info("voice_chat: done — transcript=%r  reply=%r", transcript[:60], result["reply"][:60])
    return ChatResponse(reply=result["reply"], transcript=transcript)


async def _process(
    file_bytes: bytes,
    filename: str,
    history_list: list,
) -> tuple[dict | None, str]:
    t0 = time.perf_counter()
    log.info("_process: starting transcription (file=%s, %d bytes)", filename, len(file_bytes))

    transcript = await asyncio.to_thread(
        transcription_service.transcribe_audio, file_bytes, filename
    )
    t1 = time.perf_counter()
    log.info("_process: transcription done in %.2fs — %r", t1 - t0, transcript[:80])

    if not transcript.strip():
        return None, ""

    log.info("_process: calling LLM (history_len=%d)", len(history_list))
    result = await asyncio.to_thread(
        llm_service.process_message, transcript, history_list
    )
    t2 = time.perf_counter()
    log.info("_process: LLM done in %.2fs — action=%s", t2 - t1, result.get("reply", "")[:40])

    return result, transcript
