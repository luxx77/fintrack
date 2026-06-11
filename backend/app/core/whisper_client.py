import logging
import threading
import time
from faster_whisper import WhisperModel
from app.core.config import settings

log = logging.getLogger("fintrack.whisper")

_model: WhisperModel | None = None
_lock = threading.Lock()


def get_whisper_model() -> WhisperModel:
    global _model
    if _model is None:
        with _lock:
            if _model is None:  # double-checked locking
                log.info("loading WhisperModel (model=%s, device=cpu, compute=int8) …", settings.WHISPER_MODEL)
                t0 = time.perf_counter()
                local_path = settings.WHISPER_MODEL_PATH
                model_ref  = str(local_path) if (local_path / ".complete").exists() else settings.WHISPER_MODEL
                log.info("model source: %s", model_ref)
                _model = WhisperModel(
                    model_ref,
                    device="cpu",
                    compute_type="int8",
                )
                log.info("WhisperModel loaded in %.2fs", time.perf_counter() - t0)
    return _model
