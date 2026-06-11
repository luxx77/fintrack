# FinTrack 🎙️💰

**FinTrack** is a prototype voice-based personal finance tracker. Speak a message like *"I spent 15 dollars on lunch"* and the app transcribes it, understands it with a local LLM, and saves it as a structured finance record. You can also ask questions about your spending history and get answers grounded in your own data (RAG-style).

> ⚠️ This is a **prototype / pet project** — built for experimentation and learning, not production use. Data is stored in a flat JSON file, everything runs locally, and there's no auth.

## How it works

- **Frontend**: Flutter app — record a voice message, send it to the backend, see the chat-style reply and your saved records.
- **Backend**: FastAPI server that:
  - Transcribes audio using **faster-whisper** (speech-to-text)
  - Sends the transcript + recent records to a local **Ollama** LLM
  - The LLM either extracts a transaction (amount, category, type, etc.) and saves it, or answers a question about your finances using your existing records as context
  - Records are persisted to a simple JSON "database" (`db.json`)

## Tech stack

| Layer | Tech |
|---|---|
| Frontend | Flutter, Dart, flutter_bloc, dio, record, audioplayers |
| Backend | FastAPI, Uvicorn |
| Speech-to-text | faster-whisper |
| LLM / RAG | Ollama (local LLM, e.g. `llama3.1:8b`) |
| Storage | Flat JSON file (`db.json`) |

## Prerequisites

Make sure you have these installed before running the project:

- **Python 3.11+**
- **[Ollama](https://ollama.com)** installed and running, with a model pulled:
  ```bash
  ollama pull llama3.1:8b
  ```
- **ffmpeg** (required by faster-whisper):
  ```bash
  brew install ffmpeg      # macOS
  sudo apt install ffmpeg  # Linux
  ```
- **Flutter SDK** (tested with the version below)
  ```
  Flutter 3.38.3 • channel stable
  Dart 3.10.1
  ```
  Check your version with `flutter --version`. Any reasonably recent stable Flutter (3.x) should work.
- A device/emulator/simulator to run the Flutter app, or a web/desktop target.

## Getting started

### 1. Backend

```bash
cd backend

# create and activate a virtualenv
python3 -m venv venv
source venv/bin/activate  # Windows: venv\Scripts\activate

# install dependencies
pip install -r requirements.txt

# configure environment
cp .env.example .env
# defaults work out of the box, edit if needed

# run the server
uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
```

Or simply use the helper script, which sets up the venv, installs deps, downloads models, and starts the server:

```bash
cd backend
./start.sh
```

> ℹ️ On first run, faster-whisper will download the model weights (~1.5 GB for `medium`). This is a one-time download.

Make sure Ollama is running in the background (`ollama serve`) and the configured model is pulled.

### 2. Frontend (Flutter)

```bash
cd flutter_app
flutter pub get
flutter run
```

On the app's **Setup** screen, enter your computer's local IP address (find it with `ifconfig | grep "inet "` on macOS/Linux, or `ipconfig` on Windows) so the app can reach the backend on the same network. Then tap **Connect**.

## Trying it out

1. Start the backend (and make sure Ollama is running with the model pulled).
2. Launch the Flutter app and connect it to the backend's IP.
3. Tap the microphone and say something like:
   - *"I spent 20 dollars on groceries today"* → saved as an expense record
   - *"I got paid 1000 dollars salary"* → saved as an income record
   - *"How much did I spend on food this month?"* → answered using your saved records
4. Check the **records** screen to see your transaction history.

## API overview

| Method | Path | Description |
|---|---|---|
| `POST` | `/chat/voice` | Send a voice message (multipart: audio + chat history) |
| `GET` | `/records` | Get all saved finance records |

## Configuration

Backend environment variables (`backend/.env`):

| Variable | Default | Description |
|---|---|---|
| `WHISPER_MODEL` | `medium` | Whisper model size: tiny/base/small/medium/large-v3 |
| `WHISPER_LANGUAGE` | `auto` | Transcription language (e.g. `ru`, `tr`) or `auto` |
| `OLLAMA_BASE_URL` | `http://localhost:11434` | Ollama server URL |
| `OLLAMA_MODEL` | `llama3.1:8b` | Ollama model name (must be pre-pulled) |
| `MEDIA_DIR` | `media` | Directory for uploaded audio files |
| `DB_PATH` | `db.json` | Path to the flat JSON database file |

## Project structure

```
fintrack/
├── backend/        # FastAPI server (transcription, LLM, records API)
└── flutter_app/     # Flutter mobile/desktop app
```

## Status & limitations

This is an early-stage prototype:
- No authentication or multi-user support
- Storage is a single local JSON file, not a real database
- Requires a locally running Ollama instance (no cloud LLM by default)
- Tested mainly on macOS
