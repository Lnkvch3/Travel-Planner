from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session

from database import SessionLocal

from models import (
    Trip,
    TripParticipant,
    Expense,
    ExpenseShare
)

from schemas import ExpenseCreate, ExpenseResponse


router = APIRouter(tags=["Expenses"])


def get_db():
    db = SessionLocal()

    try:
        yield db
    finally:
        db.close()


def get_trip(trip_id: int, db: Session, lock=False):
    query = db.query(Trip).filter(Trip.id == trip_id)

    if lock:
        query = query.with_for_update()

    trip = query.first()

    if trip is None:
        raise HTTPException(
            status_code=404,
            detail="Nie znaleziono podróży"
        )

    return trip


def build_expense_response(expense: Expense):
    return ExpenseResponse(
        id=expense.id,
        trip_id=expense.trip_id,
        title=expense.title,
        amount_in_cents=expense.amount_in_cents,
        paid_by_participant_id=expense.paid_by_participant_id,
        participant_ids=[
            share.participant_id
            for share in expense.shares
        ]
    )


# POBIERANIE WYDATKÓW

@router.get(
    "/trips/{trip_id}/expenses",
    response_model=list[ExpenseResponse]
)
def get_expenses(
    trip_id: int,
    db: Session = Depends(get_db)
):
    get_trip(trip_id, db)

    expenses = (
        db.query(Expense)
        .filter(Expense.trip_id == trip_id)
        .order_by(Expense.id.desc())
        .all()
    )

    return [
        build_expense_response(expense)
        for expense in expenses
    ]


# DODAWANIE WYDATKU

@router.post(
    "/trips/{trip_id}/expenses",
    response_model=ExpenseResponse,
    status_code=201
)
def add_expense(
    trip_id: int,
    data: ExpenseCreate,
    db: Session = Depends(get_db)
):
    get_trip(trip_id, db, lock=True)

    members = (
        db.query(TripParticipant)
        .filter(TripParticipant.trip_id == trip_id)
        .all()
    )

    member_ids = {member.id for member in members}

    if data.paid_by_participant_id not in member_ids:
        raise HTTPException(
            status_code=422,
            detail="Płatnik nie należy do podróży"
        )

    if not set(data.participant_ids).issubset(member_ids):
        raise HTTPException(
            status_code=422,
            detail="Niepoprawna lista uczestników wydatku"
        )

    expense = Expense(
        trip_id=trip_id,
        title=data.title,
        amount_in_cents=data.amount_in_cents,
        paid_by_participant_id=data.paid_by_participant_id
    )

    db.add(expense)
    db.flush()

    for position, participant_id in enumerate(
        data.participant_ids
    ):
        expense.shares.append(
            ExpenseShare(
                participant_id=participant_id,
                position=position
            )
        )

    db.commit()
    db.refresh(expense)

    return build_expense_response(expense)


# USUWANIE WYDATKU

@router.delete(
    "/trips/{trip_id}/expenses/{expense_id}",
    status_code=204
)
def delete_expense(
    trip_id: int,
    expense_id: int,
    db: Session = Depends(get_db)
):
    get_trip(trip_id, db, lock=True)

    expense = (
        db.query(Expense)
        .filter(
            Expense.id == expense_id,
            Expense.trip_id == trip_id
        )
        .first()
    )

    if expense is None:
        raise HTTPException(
            status_code=404,
            detail="Nie znaleziono wydatku"
        )

    db.delete(expense)
    db.commit()