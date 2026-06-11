# Voice Finance Tracker — Prototype Build Prompt

## Instructions for Claude Code

You are running inside **Claude Code** in an **empty directory**. Your job is to build this project from scratch by actually creating files and running commands — not just describing what to do.

**Execution rules:**
- Use your file creation and bash tools to build everything directly
- Create the Flutter project using `flutter create flutter_app --org com.prototype --project-name voice_finance_tracker` then replace/add files as needed
- Create the backend directory structure manually with `mkdir -p` then write each file
- After creating all Python files, run `cd backend && python -m venv venv && source venv/bin/activate && pip install -r requirements.txt` to verify dependencies install cleanly
- After creating Flutter files, run `cd flutter_app && flutter pub get` to verify no dependency errors
- If any step fails, fix it before moving on — do not skip errors
- At the end, run a quick syntax check: `cd backend && source venv/bin/activate && python -c "from app.main import app; print('Backend OK')"` and `cd flutter_app && flutter analyze` — fix any issues found
- Do NOT ask for confirmation between steps — execute everything sequentially

---

You are an expert software engineer. Build a complete working prototype of a **voice-based personal finance tracker** as described below. Follow every instruction precisely. Do not skip any step. Do not simplify unless explicitly stated.

---

## Project Overview

A mobile Flutter app that lets a user:
1. Record a voice message (OGG format)
2. Send it to a local Python/FastAPI backend
3. Backend transcribes audio via `faster-whisper`
4. LLM (llama3.1:8b via Ollama) processes the transcript with full conversation history + all DB records as RAG context
5. If the message contains a transaction → save to `db.json`
6. Return a short natural language reply shown in the chat UI

Two screens via BottomNavigationBar:
- **Chat screen** — voice input + chat history
- **Records screen** — ListView of all `db.json` entries

One entry screen before everything: **IP Setup screen** — a simple centered TextField to enter the backend local IP. This IP is stored in app state and used as `baseUrl` for all Dio requests. Port is hardcoded as `8000`.

---

## Repository Structure to Create

```
voice_finance_tracker/
├── .claudeignore                 # tells Claude Code which dirs to skip (token optimization)
├── .gitignore
├── mocking_prompt.md
├── flutter_app/                  # Flutter project
│   ├── lib/
│   │   ├── main.dart
│   │   ├── app.dart
│   │   ├── core/
│   │   │   └── network/
│   │   │       └── dio_client.dart
│   │   ├── features/
│   │   │   ├── setup/
│   │   │   │   ├── cubit/
│   │   │   │   │   ├── setup_cubit.dart
│   │   │   │   │   └── setup_state.dart
│   │   │   │   └── screens/
│   │   │   │       └── setup_screen.dart
│   │   │   ├── chat/
│   │   │   │   ├── cubit/
│   │   │   │   │   ├── chat_cubit.dart
│   │   │   │   │   └── chat_state.dart
│   │   │   │   ├── models/
│   │   │   │   │   └── chat_message.dart
│   │   │   │   └── screens/
│   │   │   │       └── chat_screen.dart
│   │   │   └── records/
│   │   │       ├── cubit/
│   │   │       │   ├── records_cubit.dart
│   │   │       │   └── records_state.dart
│   │   │       ├── models/
│   │   │       │   └── finance_record.dart
│   │   │       └── screens/
│   │   │           └── records_screen.dart
│   │   └── home/
│   │       └── home_screen.dart
│   └── pubspec.yaml
│
├── backend/
│   ├── app/
│   │   ├── main.py
│   │   ├── core/
│   │   │   ├── config.py
│   │   │   └── whisper_client.py
│   │   ├── services/
│   │   │   ├── transcription_service.py
│   │   │   ├── llm_service.py
│   │   │   └── db_service.py
│   │   ├── routers/
│   │   │   ├── chat.py
│   │   │   └── records.py
│   │   └── models/
│   │       └── schemas.py
│   ├── media/                    # audio uploads (gitignored)
│   ├── db.json                   # flat JSON database
│   ├── .env.example
│   ├── requirements.txt
│   └── README.md
```

---

## Layer 1 — Flutter App

### Tech stack
- **State management:** `flutter_bloc` (Cubit only)
- **HTTP client:** `dio`
- **Audio recording:** `record` package (outputs OGG Opus)
- **UI:** Material 3, dark theme, English language
- **No excessive dependencies** — only what is listed

### pubspec.yaml dependencies
```yaml
dependencies:
  flutter:
    sdk: flutter
  flutter_bloc: ^8.1.5
  dio: ^5.4.3
  record: ^5.1.1
  path_provider: ^2.1.3
  intl: ^0.19.0

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^3.0.0
```

### Screen 1 — SetupScreen
- Shown first on app launch (before HomeScreen)
- Center of screen: `TextField` with hint `"Enter backend IP (e.g. 192.168.1.10)"`
- One `ElevatedButton` labeled `"Connect"`
- On tap: validates non-empty, saves IP to `SetupCubit`, navigates to `HomeScreen`
- `SetupCubit` holds a single `String baseUrl` derived as `http://$ip:8000`
- `DioClient` is initialized with this `baseUrl` and provided via `BlocProvider` down the tree

### DioClient
```dart
// core/network/dio_client.dart
class DioClient {
  final Dio _dio;
  DioClient(String baseUrl) : _dio = Dio(BaseOptions(
    baseUrl: baseUrl,
    connectTimeout: const Duration(seconds: 30),
    receiveTimeout: const Duration(seconds: 60),
  ));
  Dio get dio => _dio;
}
```

### HomeScreen
- `BottomNavigationBar` with 2 tabs: **Chat** (mic icon) and **Records** (list icon)
- `IndexedStack` to preserve state between tabs

### Screen 2 — ChatScreen (Tab 0)

**UI layout:**
- `AppBar` title: `"Finance Assistant"`
- Body: `ListView` of chat bubbles (user messages right-aligned, assistant messages left-aligned)
- Bottom bar:
  - When idle: one `FloatingActionButton` with mic icon, label `"Hold to record"`
  - When recording: same button turns red, icon changes to stop icon
  - A small `Text` status below: `"Recording..."` or `"Processing..."` or empty

**Recording flow:**
1. User taps mic button → `ChatCubit` calls `startRecording()`
2. `record` package starts recording to a temp `.ogg` file in `path_provider` temp dir
3. User taps stop button → `ChatCubit` calls `stopAndSend()`
4. File is sent via `Dio` multipart POST to `/chat/voice`
5. State becomes `ChatProcessing` → UI shows `"Processing..."` status
6. On response: add user bubble with `"🎤 Voice message"` and assistant bubble with the reply text
7. On error: show `SnackBar` with error message

**ChatMessage model:**
```dart
class ChatMessage {
  final String role; // 'user' | 'assistant'
  final String content;
  final DateTime timestamp;
}
```

**ChatCubit** manages:
- `List<ChatMessage> messages`
- `bool isRecording`
- `bool isProcessing`
- All recording logic and API calls via `DioClient`

**API call for voice:**
```dart
// POST /chat/voice
// multipart/form-data, field name: "audio"
final formData = FormData.fromMap({
  'audio': await MultipartFile.fromFile(filePath, filename: 'voice.ogg'),
});
final response = await dioClient.dio.post('/chat/voice', data: formData);
// expects: { "reply": "string" }
```

**Chat history** is passed as JSON in the same multipart request:
```dart
'history': jsonEncode(messages.map((m) => {'role': m.role, 'content': m.content}).toList()),
```

### Screen 3 — RecordsScreen (Tab 1)

**UI layout:**
- `AppBar` title: `"Records"` + `IconButton` refresh icon to reload
- `ListView.builder` of `FinanceRecord` cards
- Each card shows: amount + currency, type (income/expense icon), category, reason, formatted date

**FinanceRecord model:**
```dart
class FinanceRecord {
  final String id;
  final double amount;
  final String currency;
  final String type; // 'income' | 'expense'
  final String category;
  final String reason;
  final DateTime date;
}
```

**RecordsCubit:**
- On init: calls GET `/records` → parses list → emits `RecordsLoaded`
- Also called on refresh button tap

---

## Layer 2 — FastAPI Backend

### Architecture
```
app/
├── main.py           # FastAPI app, CORS, router registration
├── core/
│   ├── config.py     # pydantic-settings, reads .env
│   └── whisper_client.py  # loads faster-whisper model once at startup
├── services/
│   ├── transcription_service.py  # wraps whisper_client
│   ├── llm_service.py            # Ollama API calls
│   └── db_service.py             # db.json read/write
├── routers/
│   ├── chat.py       # POST /chat/voice
│   └── records.py    # GET /records
└── models/
    └── schemas.py    # Pydantic models
```

### config.py
```python
from pydantic_settings import BaseSettings

class Settings(BaseSettings):
    WHISPER_MODEL: str = "medium"
    WHISPER_LANGUAGE: str = "auto"
    OLLAMA_BASE_URL: str = "http://localhost:11434"
    OLLAMA_MODEL: str = "llama3.1:8b"
    MEDIA_DIR: str = "media"
    DB_PATH: str = "db.json"

    class Config:
        env_file = ".env"

settings = Settings()
```

### .env.example
```
WHISPER_MODEL=medium
WHISPER_LANGUAGE=auto
OLLAMA_BASE_URL=http://localhost:11434
OLLAMA_MODEL=llama3.1:8b
MEDIA_DIR=media
DB_PATH=db.json
```

### whisper_client.py
```python
from faster_whisper import WhisperModel
from app.core.config import settings

_model = None

def get_whisper_model() -> WhisperModel:
    global _model
    if _model is None:
        _model = WhisperModel(
            settings.WHISPER_MODEL,
            device="cpu",
            compute_type="int8"
        )
    return _model
```

### db_service.py
- `db.json` is a JSON file with a single key `"records"` holding a list
- Each record schema:
```json
{
  "id": "uuid4-string",
  "amount": 5.00,
  "currency": "USD",
  "type": "expense",
  "category": "food",
  "reason": "had breakfast",
  "date": "2024-01-15T08:30:00"
}
```
- `get_all_records()` → reads file, returns list
- `save_record(record: dict)` → appends to list, writes file
- If `db.json` does not exist → initialize with `{"records": []}`
- Use `threading.Lock` for thread-safe file writes

### transcription_service.py
```python
import uuid, os
from app.core.config import settings
from app.core.whisper_client import get_whisper_model

def transcribe_audio(file_bytes: bytes, original_filename: str) -> str:
    os.makedirs(settings.MEDIA_DIR, exist_ok=True)
    file_id = str(uuid.uuid4())[:8]
    file_path = os.path.join(settings.MEDIA_DIR, f"{file_id}.ogg")
    
    with open(file_path, "wb") as f:
        f.write(file_bytes)
    
    model = get_whisper_model()
    lang = None if settings.WHISPER_LANGUAGE == "auto" else settings.WHISPER_LANGUAGE
    segments, _ = model.transcribe(file_path, language=lang)
    transcript = " ".join([s.text.strip() for s in segments])
    return transcript
```

### llm_service.py

This is the most important service. It must:

1. Load all records from `db_service.get_all_records()`
2. Build a system prompt (see below)
3. Accept `transcript` (new user message) and `history` (list of prior messages)
4. Send to Ollama `/api/chat` endpoint (non-streaming)
5. Parse the response — it will be either:
   - **Action: SAVE** → extract JSON, call `db_service.save_record()`, return friendly confirmation
   - **Action: REPLY** → return the reply text directly

**System prompt for LLM:**
```
You are a personal finance assistant. The user talks to you via voice.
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
Today's date and time: {current_datetime}
```

**llm_service.py implementation:**
```python
import httpx, json
from datetime import datetime
from app.core.config import settings
from app.services import db_service

def process_message(transcript: str, history: list[dict]) -> dict:
    """
    Returns: {"reply": str, "saved_record": dict | None}
    """
    records = db_service.get_all_records()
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
        messages.append({"role": msg["role"], "content": msg["content"]})
    messages.append({"role": "user", "content": transcript})

    response = httpx.post(
        f"{settings.OLLAMA_BASE_URL}/api/chat",
        json={"model": settings.OLLAMA_MODEL, "messages": messages, "stream": False},
        timeout=60.0
    )
    response.raise_for_status()
    raw = response.json()["message"]["content"].strip()

    return _parse_llm_response(raw)

def _parse_llm_response(raw: str) -> dict:
    if raw.startswith("ACTION:SAVE"):
        try:
            json_part = raw[len("ACTION:SAVE"):].strip()
            data = json.loads(json_part)
            saved = db_service.save_record(data)
            reply = f"Got it! Saved {data.get('type','expense')} of {data.get('amount')} {data.get('currency')} for {data.get('reason','')}.".strip()
            return {"reply": reply, "saved_record": saved}
        except Exception as e:
            return {"reply": f"I understood a transaction but couldn't save it: {e}", "saved_record": None}
    elif raw.startswith("ACTION:REPLY"):
        reply = raw[len("ACTION:REPLY"):].strip()
        return {"reply": reply, "saved_record": None}
    else:
        # fallback: return as-is
        return {"reply": raw, "saved_record": None}
```

### routers/chat.py
```python
# POST /chat/voice
# Accepts: multipart/form-data
#   - audio: UploadFile (OGG)
#   - history: str (JSON encoded list of {role, content})
# Returns: {"reply": str, "transcript": str}
```

Full implementation:
1. Read `audio` bytes
2. Read `history` field (JSON string), parse to list, default to `[]` if missing/invalid
3. Call `transcription_service.transcribe_audio(bytes, filename)`
4. Call `llm_service.process_message(transcript, history)`
5. Return `{"reply": result["reply"], "transcript": transcript}`

### routers/records.py
```python
# GET /records
# Returns: {"records": [...]}
```

### main.py
```python
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from app.routers import chat, records

app = FastAPI(title="Voice Finance Tracker API")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(chat.router)
app.include_router(records.router)
```

### requirements.txt
```
fastapi==0.111.0
uvicorn[standard]==0.29.0
python-multipart==0.0.9
faster-whisper==1.0.3
httpx==0.27.0
pydantic-settings==2.2.1
```

### Startup command
```bash
uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
```

---

## Layer 3 — Audio File Management

- All uploaded audio files are saved to `media/` directory
- Filename format: `{8-char-uuid}.ogg` (e.g. `a3f8b21c.ogg`)
- `media/` is **gitignored**
- Files are NOT deleted after processing (useful for debugging during prototype phase)
- Add `media/` to `.gitignore`

---

## Layer 4 — LLM via Ollama

- Model: `llama3.1:8b` (must be pre-pulled via `ollama pull llama3.1:8b`)
- Endpoint: `http://localhost:11434/api/chat` (non-streaming, `stream: false`)
- The full `db.json` records array is injected into every system prompt as raw JSON
- Conversation history from Flutter is included in the messages array
- This acts as simple RAG: the LLM has all records + full conversation context on every call

---

## README.md (place inside backend/)

Write a complete `README.md` with these sections:

### Prerequisites
- Python 3.11+ (via pyenv recommended)
- Ollama installed and running: https://ollama.com
- Model pulled: `ollama pull llama3.1:8b`
- ffmpeg installed (required by faster-whisper): `brew install ffmpeg` (macOS) or `apt install ffmpeg` (Linux)

### Setup
```bash
cd backend

# Create virtualenv
python -m venv venv
source venv/bin/activate  # Windows: venv\Scripts\activate

# Install dependencies
pip install -r requirements.txt

# Copy and configure environment
cp .env.example .env
# Edit .env if needed (default values work out of the box)

# Run server
uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
```

### Environment Variables
| Variable | Default | Description |
|---|---|---|
| `WHISPER_MODEL` | `medium` | Whisper model size: tiny/base/small/medium/large-v3 |
| `WHISPER_LANGUAGE` | `auto` | Transcription language code (e.g. `ru`, `tr`) or `auto` |
| `OLLAMA_BASE_URL` | `http://localhost:11434` | Ollama server URL |
| `OLLAMA_MODEL` | `llama3.1:8b` | Ollama model name (must be pre-pulled) |
| `MEDIA_DIR` | `media` | Directory for uploaded audio files |
| `DB_PATH` | `db.json` | Path to the flat JSON database file |

### First run note
On first request, `faster-whisper` will download the model weights (~1.5GB for medium). This is a one-time operation.

### Flutter App Setup
1. Open `flutter_app/` in your IDE
2. Run `flutter pub get`
3. Run on device or emulator: `flutter run`
4. On the Setup screen, enter your Mac's local IP address (find it via `ifconfig | grep "inet "` on macOS)
5. Tap Connect

### API Endpoints
| Method | Path | Description |
|---|---|---|
| `POST` | `/chat/voice` | Send voice message (multipart: audio + history) |
| `GET` | `/records` | Get all finance records |

---

## mocking_prompt.md

Create this file at the repo root. It must contain a prompt that, when given to any LLM, returns realistic mock `db.json` data.

Content:

````markdown
# Mocking Prompt — Generate db.json test data

Use this prompt with any LLM (Claude, ChatGPT, Ollama, etc.) to generate realistic mock data for `db.json`.

## Prompt

Paste the following into an LLM chat:

---

Generate a JSON object for a personal finance tracker database. Return ONLY valid JSON, no explanation, no markdown, no backticks outside the code block below.

The format must be exactly:

```text_data
{
  "records": [
    {
      "id": "<uuid4 string>",
      "amount": <number with 2 decimal places>,
      "currency": "<USD|EUR|TMT|RUB|TRY>",
      "type": "<income|expense>",
      "category": "<food|transport|entertainment|health|salary|other>",
      "reason": "<short natural language description>",
      "date": "<ISO 8601 datetime string, within the last 30 days>"
    }
  ]
}
```

Requirements:
- Generate exactly 15 records
- Mix of income and expense records (roughly 3 income, 12 expense)
- Use a mix of currencies (mostly USD, some TMT and RUB)
- Dates should be spread across the last 30 days
- Reasons should sound like real voice input: "had lunch at cafe", "grocery shopping", "taxi to work", "monthly salary", "bought coffee", "cinema with friends", "pharmacy", "dinner at restaurant", etc.
- Use realistic amounts: food $3–$25, transport $1–$15, entertainment $10–$50, salary $800–$2000
- Generate real UUID4 strings for id fields

---

## Usage

1. Copy the prompt above into any LLM
2. Copy the returned JSON from inside the ```text_data``` block
3. Paste it into `backend/db.json`
4. Restart the backend (or it will pick up changes on next request since db.json is read on every call)
````

---

## Final Instructions for Claude Code

### Order of execution — follow exactly in this sequence:

**Step 1 — Flutter project scaffold**
```bash
flutter create flutter_app --org com.prototype --project-name voice_finance_tracker
```
Then overwrite `pubspec.yaml` with the dependencies listed above. Delete the default `lib/main.dart` content and replace with the architecture described. Create all files in `lib/` as specified.

**Step 2 — Verify Flutter setup**
```bash
cd flutter_app && flutter pub get
```
Fix any version conflicts before continuing. If a package version is incompatible with the current Flutter SDK, choose the latest compatible version — do not fail silently.

**Step 3 — Backend directory structure**
```bash
mkdir -p backend/app/core backend/app/services backend/app/routers backend/app/models backend/media
```
Then create every `.py` file as fully implemented code.

**Step 4 — Backend environment**
```bash
cd backend && python3 -m venv venv && source venv/bin/activate && pip install -r requirements.txt
```
If any package fails to install, try the next compatible version. Do not skip.

**Step 5 — Initialize db.json**
```bash
echo '{"records": []}' > backend/db.json
```

**Step 6 — Verify backend imports**
```bash
cd backend && source venv/bin/activate && python -c "from app.main import app; print('✅ Backend imports OK')"
```
Fix any import errors before finishing.

**Step 7 — Flutter analyze**
```bash
cd flutter_app && flutter analyze
```
Fix any errors (warnings are acceptable for a prototype).

**Step 8 — Create `.claudeignore` at repo root**

This file tells Claude Code which directories to never read into context. Create it at the repo root with exactly this content:

```
# Python
venv/
__pycache__/
*.pyc
*.pyo
*.egg-info/
.eggs/
dist/
*.dist-info/

# Audio uploads (can be large, never needed for coding)
media/
backend/media/

# Flutter build output (generated, not source)
flutter_app/build/
flutter_app/.dart_tool/
flutter_app/.flutter-plugins
flutter_app/.flutter-plugins-dependencies
flutter_app/android/.gradle/
flutter_app/android/app/build/
flutter_app/android/local.properties
flutter_app/ios/Pods/
flutter_app/ios/.symlinks/
flutter_app/ios/Flutter/Flutter.framework/
flutter_app/ios/Flutter/Flutter.podspec
flutter_app/windows/flutter/
flutter_app/linux/flutter/
flutter_app/macos/Pods/

# IDE
.idea/
.vscode/
*.iml

# Env secrets
.env

# DB file (runtime data, not code — read only when explicitly asked)
backend/db.json
```

**Step 9 — Create root `.gitignore`**

```
# Python
venv/
__pycache__/
*.pyc
*.pyo
*.egg-info/
.eggs/
dist/
.env

# Audio uploads
media/
backend/media/

# Flutter
flutter_app/build/
flutter_app/.dart_tool/
flutter_app/.flutter-plugins
flutter_app/.flutter-plugins-dependencies
flutter_app/android/.gradle/
flutter_app/android/app/build/
flutter_app/android/local.properties
flutter_app/ios/Pods/
flutter_app/ios/.symlinks/

# IDE
.idea/
.vscode/
*.iml
```

**Step 10 — Final summary**
Print a clean summary:
- List every file created
- Exact command to start the backend
- Reminder: Ollama must be running with `llama3.1:8b` pulled before starting

### Code quality rules:
1. Write **complete, working, runnable code** for every file — no stubs, no `# TODO`, no placeholder functions
2. Every Cubit must have proper State classes — use `sealed class` pattern in Dart
3. Flutter: no business logic in widgets, all logic in Cubits
4. Python: fully typed function signatures, no spaghetti, proper separation of concerns
5. `db.json` initialized with `{"records": []}`
6. Do not add any feature not described in this prompt
7. Android permissions for microphone must be added to `flutter_app/android/app/src/main/AndroidManifest.xml`:
   ```xml
   <uses-permission android:name="android.permission.RECORD_AUDIO"/>
   <uses-permission android:name="android.permission.INTERNET"/>
   ```
8. iOS permissions must be added to `flutter_app/ios/Runner/Info.plist`:
   ```xml
   <key>NSMicrophoneUsageDescription</key>
   <string>This app needs microphone access to record voice messages</string>
   ```
