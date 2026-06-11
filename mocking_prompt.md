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
