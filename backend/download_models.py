"""
Pre-downloads all required models so server startup is instant.

Usage:
    python download_models.py
"""

import os
import sys
import time
from pathlib import Path

import httpx
from rich.console import Console
from rich.panel import Panel
from rich.progress import (
    BarColumn,
    DownloadColumn,
    Progress,
    TextColumn,
    TimeRemainingColumn,
    TransferSpeedColumn,
)

console = Console()

whisper_model_name = os.getenv("WHISPER_MODEL", "small")
ollama_url         = os.getenv("OLLAMA_BASE_URL", "http://localhost:11434")
ollama_model       = os.getenv("OLLAMA_MODEL", "llama3.1:8b")

# ── Header ─────────────────────────────────────────────────────────────────────
console.print(Panel.fit(
    f"[bold]FinTrack — model pre-download[/]\n"
    f"[dim]whisper=[cyan]{whisper_model_name}[/]  ollama=[cyan]{ollama_model}[/][/]",
    border_style="cyan",
))
console.print()

# ── 1. Whisper ─────────────────────────────────────────────────────────────────
HF_REPO  = f"Systran/faster-whisper-{whisper_model_name}"
HF_BASE  = f"https://huggingface.co/{HF_REPO}/resolve/main"
HF_FILES = ["model.bin", "config.json", "tokenizer.json", "vocabulary.txt"]

MODELS_DIR       = Path(__file__).parent / "models" / f"faster-whisper-{whisper_model_name}"
COMPLETE_MARKER  = MODELS_DIR / ".complete"

console.rule(f"[bold cyan][1/2] Whisper  {whisper_model_name}[/]")

if COMPLETE_MARKER.exists():
    size_mb = (MODELS_DIR / "model.bin").stat().st_size / 1_048_576
    console.print(f"  [dim]Found in {MODELS_DIR}  (model.bin = {size_mb:.0f} MB)[/]")
else:
    MODELS_DIR.mkdir(parents=True, exist_ok=True)
    COMPLETE_MARKER.unlink(missing_ok=True)  # remove stale marker if present

    console.print(f"  Downloading [cyan]{HF_REPO}[/] → [dim]{MODELS_DIR}[/]\n")

    timeout = httpx.Timeout(connect=15.0, read=600.0, write=15.0, pool=15.0)

    with Progress(
        TextColumn("  [bold cyan]{task.description}"),
        BarColumn(),
        DownloadColumn(),
        TransferSpeedColumn(),
        TimeRemainingColumn(),
        console=console,
    ) as progress:
        for filename in HF_FILES:
            dest         = MODELS_DIR / filename
            existing     = dest.stat().st_size if dest.exists() else 0
            resume_hdr   = {"Range": f"bytes={existing}-"} if existing > 0 else {}

            try:
                with httpx.stream("GET", f"{HF_BASE}/{filename}",
                                  headers=resume_hdr,
                                  follow_redirects=True,
                                  timeout=timeout) as r:

                    if r.status_code == 416:
                        # server says we already have the whole file
                        task = progress.add_task(filename, total=existing, completed=existing)
                        continue

                    r.raise_for_status()

                    remote_len = int(r.headers.get("content-length", 0)) or None
                    total      = (existing + remote_len) if (remote_len and existing) else remote_len
                    task       = progress.add_task(filename, total=total, completed=existing)

                    mode = "ab" if existing > 0 else "wb"
                    with open(dest, mode) as f:
                        for chunk in r.iter_bytes(chunk_size=65_536):
                            f.write(chunk)
                            progress.advance(task, len(chunk))

            except httpx.HTTPStatusError as e:
                console.print(f"\n  [red]✗ HTTP {e.response.status_code} — {filename}[/]")
                sys.exit(1)
            except KeyboardInterrupt:
                console.print("\n  [yellow]↩  Interrupted — partial download saved, re-run to resume[/]")
                sys.exit(1)
            except Exception as e:
                console.print(f"\n  [red]✗ {filename}: {e}[/]")
                sys.exit(1)

    # Mark download as complete only after all files finish successfully
    COMPLETE_MARKER.touch()
    console.print()

console.print(f"  [green]✓[/] Whisper model cached — will be loaded by the server at startup")

# ── 2. Ollama ──────────────────────────────────────────────────────────────────
console.print()
console.rule(f"[bold cyan][2/2] Ollama  {ollama_model}[/]")

try:
    t0 = time.perf_counter()
    r = httpx.get(f"{ollama_url}/api/tags", timeout=5.0)
    r.raise_for_status()
    available = [m["name"] for m in r.json().get("models", [])]
    if ollama_model in available:
        console.print(f"  [green]✓[/] Running at {ollama_url}, model found  [dim]({time.perf_counter()-t0:.1f}s)[/]")
    else:
        console.print(f"  [yellow]⚠[/]  Running but [bold]{ollama_model}[/] not pulled yet")
        console.print(f"       Run: [bold cyan]ollama pull {ollama_model}[/]")
        if available:
            console.print(f"       Available: {available}")
except Exception:
    console.print(f"  [yellow]⚠[/]  Not reachable at {ollama_url} — start Ollama before running the server")

# ── Done ───────────────────────────────────────────────────────────────────────
console.print()
console.print(Panel(
    "[bold green]All done![/]  Start the server with:\n\n"
    "  [bold cyan]./start.sh[/]",
    border_style="green",
))
