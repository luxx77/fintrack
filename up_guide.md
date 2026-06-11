# FinTrack — Гайд по запуску

## Что это

Голосовой трекер личных финансов. Говоришь в микрофон — приложение транскрибирует речь, извлекает транзакцию и сохраняет её. Можно задавать вопросы по своим расходам голосом.

**Стек:** Flutter (iOS/Android) + FastAPI + faster-whisper + Ollama (llama3.1:8b)

---

## Требования

| Что | Где взять |
|---|---|
| Python 3.11+ | https://pyenv.run |
| Flutter 3.x | https://docs.flutter.dev/get-started/install |
| Ollama | https://ollama.com |
| ffmpeg | `brew install ffmpeg` (macOS) |

---

## Шаг 1 — Ollama

```bash
# Установить Ollama (если ещё нет)
# Скачать с https://ollama.com и запустить

# Скачать модель (один раз, ~4.7GB)
ollama pull llama3.1:8b

# Проверить что работает
ollama list
```

Ollama должна быть запущена в фоне перед стартом бэкенда.

---

## Шаг 2 — Бэкенд

```bash
cd backend

# Активировать виртуальное окружение
source venv/bin/activate

# (Если venv ещё не создан)
# python3 -m venv venv && source venv/bin/activate && pip install -r requirements.txt

# Запустить сервер
uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
```

Сервер будет доступен на `http://0.0.0.0:8000`.

**Первый запрос** — faster-whisper скачает веса модели (~1.5GB для `medium`). Это только один раз.

### Переменные окружения (опционально)

Скопируй `.env.example` → `.env` и отредактируй при необходимости:

```bash
cp .env.example .env
```

| Переменная | По умолчанию | Описание |
|---|---|---|
| `WHISPER_MODEL` | `medium` | Размер модели: `tiny` / `base` / `small` / `medium` / `large-v3` |
| `WHISPER_LANGUAGE` | `auto` | Язык транскрипции (`ru`, `tr`, `en`) или `auto` |
| `OLLAMA_MODEL` | `llama3.1:8b` | Модель Ollama (должна быть скачана) |
| `OLLAMA_BASE_URL` | `http://localhost:11434` | URL сервера Ollama |

> Если говоришь на одном языке — укажи его явно в `WHISPER_LANGUAGE`. Точность будет выше.

---

## Шаг 3 — Flutter приложение

```bash
cd flutter_app

# Установить зависимости (если ещё не установлены)
flutter pub get

# Запустить на подключённом устройстве или симуляторе
flutter run
```

---

## Шаг 4 — Подключить приложение к бэкенду

1. Узнай локальный IP своего Mac:
   ```bash
   ifconfig | grep "inet " | grep -v 127.0.0.1
   ```
   Пример: `192.168.1.42`

2. На экране Setup в приложении введи этот IP (без порта)
3. Нажми **Connect**

Приложение автоматически добавит `:8000` и подключится.

> Телефон и Mac должны быть в одной Wi-Fi сети.

---

## API (для тестирования)

После запуска бэкенда доступна интерактивная документация:

```
http://localhost:8000/docs
```

| Метод | Путь | Описание |
|---|---|---|
| `POST` | `/chat/voice` | Отправить голосовое сообщение (multipart: `audio` + `history`) |
| `GET` | `/records` | Получить все записи из `db.json` |

---

## Тестовые данные

Чтобы заполнить `db.json` реалистичными данными — используй `mocking_prompt.md`:

1. Открой файл `mocking_prompt.md`
2. Скопируй промпт в любой LLM (Claude, ChatGPT и т.д.)
3. Вставь полученный JSON в `backend/db.json`
4. Данные сразу появятся в приложении (бэкенд читает файл при каждом запросе)

---

## Структура проекта

```
fintrack/
├── flutter_app/          # Flutter приложение
│   └── lib/
│       ├── features/
│       │   ├── setup/    # Экран ввода IP
│       │   ├── chat/     # Голосовой чат
│       │   └── records/  # Список транзакций
│       └── core/network/ # DioClient
│
├── backend/
│   ├── app/
│   │   ├── routers/      # POST /chat/voice, GET /records
│   │   ├── services/     # whisper, llm, db логика
│   │   └── core/         # конфиг, whisper клиент
│   ├── db.json           # база данных (плоский JSON)
│   └── media/            # загруженные аудиофайлы
│
├── mocking_prompt.md     # промпт для генерации тестовых данных
└── up_guide.md           # этот файл
```

---

## Частые проблемы

**Приложение не подключается к бэкенду**
- Проверь, что телефон и Mac в одной сети
- Убедись, что бэкенд запущен (`curl http://<твой-ip>:8000/records`)
- Проверь IP — он меняется при смене сети

**Бэкенд зависает на первом запросе**
- Это нормально — faster-whisper скачивает модель. Подожди 1-2 минуты.

**Ollama не отвечает**
- Убедись что Ollama запущена: `ollama list`
- Проверь: `curl http://localhost:11434/api/tags`

**Транскрипция плохо распознаёт речь**
- Укажи язык явно: `WHISPER_LANGUAGE=ru` в `.env`
- Попробуй модель побольше: `WHISPER_MODEL=large-v3`
