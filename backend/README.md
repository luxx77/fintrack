# FinTrack Backend

FastAPI backend for the FinTrack voice finance tracker.

## Prerequisites

- Python 3.11+ (via pyenv recommended)
- Ollama installed and running: https://ollama.com
- Model pulled: `ollama pull llama3.1:8b`
- ffmpeg installed (required by faster-whisper): `brew install ffmpeg` (macOS) or `apt install ffmpeg` (Linux)

## Setup

```bash
cd backend

# Create virtualenv
python3 -m venv venv
source venv/bin/activate  # Windows: venv\Scripts\activate

# Install dependencies
pip install -r requirements.txt

# Copy and configure environment
cp .env.example .env
# Edit .env if needed (default values work out of the box)

# Run server
uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
```

## Environment Variables

| Variable | Default | Description |
|---|---|---|
| `WHISPER_MODEL` | `medium` | Whisper model size: tiny/base/small/medium/large-v3 |
| `WHISPER_LANGUAGE` | `auto` | Transcription language code (e.g. `ru`, `tr`) or `auto` |
| `OLLAMA_BASE_URL` | `http://localhost:11434` | Ollama server URL |
| `OLLAMA_MODEL` | `llama3.1:8b` | Ollama model name (must be pre-pulled) |
| `MEDIA_DIR` | `media` | Directory for uploaded audio files |
| `DB_PATH` | `db.json` | Path to the flat JSON database file |

## First run note

On first request, `faster-whisper` will download the model weights (~1.5GB for medium). This is a one-time operation.

## Flutter App Setup

1. Open `flutter_app/` in your IDE
2. Run `flutter pub get`
3. Run on device or emulator: `flutter run`
4. On the Setup screen, enter your Mac's local IP address (find it via `ifconfig | grep "inet "` on macOS)
5. Tap Connect

## API Endpoints

| Method | Path | Description |
|---|---|---|
| `POST` | `/chat/voice` | Send voice message (multipart: audio + history) |
| `GET` | `/records` | Get all finance records |
