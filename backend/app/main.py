import logging
import time
from contextlib import asynccontextmanager
from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from app.routers import chat, records

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s",
    datefmt="%H:%M:%S",
)

_startup_log = logging.getLogger("fintrack.startup")


@asynccontextmanager
async def lifespan(app: FastAPI):
    import asyncio
    from app.core.whisper_client import get_whisper_model
    _startup_log.info("pre-loading Whisper model (this may take a while on first run) …")
    await asyncio.to_thread(get_whisper_model)
    _startup_log.info("Whisper model ready — server is warm")
    yield


app = FastAPI(title="FinTrack API", lifespan=lifespan)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)


_req_logger = logging.getLogger("fintrack.http")


@app.middleware("http")
async def log_requests(request: Request, call_next):
    start = time.perf_counter()
    _req_logger.info("→ %s %s", request.method, request.url.path)
    response = await call_next(request)
    elapsed = time.perf_counter() - start
    _req_logger.info("← %s %s  status=%d  %.2fs", request.method, request.url.path, response.status_code, elapsed)
    return response


app.include_router(chat.router)
app.include_router(records.router)
