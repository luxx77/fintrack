import asyncio
from fastapi import APIRouter
from app.models.schemas import RecordsResponse
from app.services import db_service

router = APIRouter()


@router.get("/records", response_model=RecordsResponse)
async def get_records() -> RecordsResponse:
    records = await asyncio.to_thread(db_service.get_all_records)
    return RecordsResponse(records=records)
