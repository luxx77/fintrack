import logging
import os
import time
import uuid
from app.core.config import settings
from app.core.whisper_client import get_whisper_model

log = logging.getLogger("fintrack.transcription")


def transcribe_audio(file_bytes: bytes, original_filename: str) -> str:
    os.makedirs(settings.MEDIA_DIR, exist_ok=True)
    file_id = str(uuid.uuid4())[:8]
    ext = os.path.splitext(original_filename)[1] or ".m4a"
    file_path = os.path.join(settings.MEDIA_DIR, f"{file_id}{ext}")

    with open(file_path, "wb") as f:
        f.write(file_bytes)
    log.info("saved audio to %s (%d bytes)", file_path, len(file_bytes))

    try:
        model = get_whisper_model()
        lang = None if settings.WHISPER_LANGUAGE == "auto" else settings.WHISPER_LANGUAGE
        log.info("transcribing %s (lang=%s) …", file_path, lang or "auto")

        t0 = time.perf_counter()
        segments, info = model.transcribe(file_path, language=lang)
        transcript = " ".join(s.text.strip() for s in segments)
        elapsed = time.perf_counter() - t0

        log.info(
            "transcription finished in %.2fs — detected_lang=%s(%.0f%%) — %r",
            elapsed,
            info.language,
            info.language_probability * 100,
            transcript[:100],
        )
        return transcript.strip()
    finally:
        try:
            os.unlink(file_path)
        except OSError:
            pass
