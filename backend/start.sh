#!/usr/bin/env bash
set -e

cd "$(dirname "$0")"

# ── colors ────────────────────────────────────────────────────────────────────
BOLD='\033[1m'; CYAN='\033[0;36m'; GREEN='\033[0;32m'; RED='\033[0;31m'; DIM='\033[2m'; RESET='\033[0m'
log()  { printf "${CYAN}▶${RESET} %s\n" "$*"; }
ok()   { printf "${GREEN}✓${RESET} %s\n" "$*"; }
fail() { printf "${RED}✗${RESET} %s\n" "$*"; exit 1; }

printf "\n${BOLD}╔══════════════════════════════╗\n"
printf "║     FinTrack  Backend          ║\n"
printf "╚══════════════════════════════╝${RESET}\n\n"

# ── 1. Load .env ──────────────────────────────────────────────────────────────
if [ -f ".env" ]; then
    # Export only non-comment, non-empty lines; strips inline comments
    while IFS= read -r line; do
        [[ "$line" =~ ^[[:space:]]*# ]] && continue
        [[ -z "${line// }" ]] && continue
        export "${line%%#*}"   # strip inline comment
    done < .env
    ok "Loaded .env  ${DIM}(WHISPER_MODEL=${WHISPER_MODEL:-small}, OLLAMA_MODEL=${OLLAMA_MODEL:-llama3.1:8b})${RESET}"
else
    printf "  ${DIM}No .env found — using defaults (WHISPER_MODEL=small, OLLAMA_MODEL=llama3.1:8b)${RESET}\n"
fi

# ── 2. Python ─────────────────────────────────────────────────────────────────
command -v python3 &>/dev/null || fail "python3 not found — install Python 3.11+"

# ── 3. Virtual environment ────────────────────────────────────────────────────
if [ ! -d "venv" ]; then
    log "Creating virtual environment..."
    python3 -m venv venv
    ok "venv created"
else
    ok "venv exists"
fi

source venv/bin/activate

# ── 4. Dependencies ───────────────────────────────────────────────────────────
log "Installing / updating dependencies..."
pip install -r requirements.txt --quiet --progress-bar off
ok "Dependencies up to date"

# ── 5. Download / verify models ───────────────────────────────────────────────
python download_models.py

# ── 6. Start server ───────────────────────────────────────────────────────────
printf "\n"
log "Starting server  http://0.0.0.0:8000"
printf "\n"
exec uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
