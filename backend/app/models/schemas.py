from pydantic import BaseModel


class ChatResponse(BaseModel):
    reply: str
    transcript: str


class FinanceRecord(BaseModel):
    id: str
    amount: float
    currency: str
    type: str
    category: str
    reason: str
    date: str


class RecordsResponse(BaseModel):
    records: list[FinanceRecord]
