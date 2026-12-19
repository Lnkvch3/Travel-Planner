from datetime import datetime, timezone

from sqlalchemy import (
    Column, Integer, String, Text, Date, DateTime,
    ForeignKey, Numeric, UniqueConstraint,
    CheckConstraint, Boolean, Float
)
from sqlalchemy.orm import relationship

from database import Base


class User(Base):
    __tablename__ = "users"

    id = Column(Integer, primary_key=True)
    username = Column(String(100), nullable=False)
    email = Column(String(255), unique=True, nullable=False)
    password_hash = Column(String(255), nullable=False)

    trips = relationship("Trip", back_populates="owner")


class Trip(Base):
    __tablename__ = "trips"

    id = Column(Integer, primary_key=True)
    title = Column(String(200), nullable=False)
    destination = Column(String(200), nullable=False)
    start_date = Column(Date, nullable=False)
    end_date = Column(Date, nullable=False)
    description = Column(Text)
    owner_id = Column(Integer, ForeignKey("users.id"), nullable=False)

    created_at = Column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc)
    )

    owner = relationship("User", back_populates="trips")

    participants = relationship(
        "TripParticipant",
        back_populates="trip"
    )

    attractions = relationship(
        "Attraction",
        back_populates="trip"
    )

    day_plans = relationship(
        "DayPlan",
        back_populates="trip",
        cascade="all, delete-orphan"
    )


class TripParticipant(Base):
    __tablename__ = "trip_participants"

    id = Column(Integer, primary_key=True)
    trip_id = Column(Integer, ForeignKey("trips.id"), nullable=False)
    user_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    role = Column(String(30), default="member")

    trip = relationship("Trip", back_populates="participants")

    __table_args__ = (
        UniqueConstraint(
            "trip_id",
            "user_id",
            name="uq_trip_participant"
        ),
    )


class Attraction(Base):
    __tablename__ = "attractions"

    id = Column(Integer, primary_key=True)

    trip_id = Column(
        Integer,
        ForeignKey("trips.id"),
        nullable=False
    )

    name = Column(String(200), nullable=False)
    description = Column(Text)

    latitude = Column(Numeric(10, 7))
    longitude = Column(Numeric(10, 7))

    visit_date = Column(Date)
    order_index = Column(Integer, default=0)

    duration_minutes = Column(
        Integer,
        nullable=False,
        default=60,
        server_default="60"
    )

    priority = Column(
        Integer,
        nullable=False,
        default=3,
        server_default="3"
    )

    trip = relationship(
        "Trip",
        back_populates="attractions"
    )

    __table_args__ = (
        CheckConstraint(
            "duration_minutes BETWEEN 1 AND 1440",
            name="ck_attraction_duration"
        ),
        CheckConstraint(
            "priority BETWEEN 1 AND 5",
            name="ck_attraction_priority"
        ),
    )


class DayPlan(Base):
    __tablename__ = "day_plans"

    id = Column(Integer, primary_key=True)

    trip_id = Column(
        Integer,
        ForeignKey("trips.id", ondelete="CASCADE"),
        nullable=False
    )

    plan_date = Column(Date, nullable=False)

    available_minutes = Column(
        Integer,
        nullable=False,
        default=360,
        server_default="360"
    )
    include_travel_time = Column(
        Boolean,
        nullable=False,
        default=False,
        server_default="false"
    )

    transport_profile = Column(
        String(30),
        nullable=True
    )

    return_to_start = Column(
        Boolean,
        nullable=False,
        default=True,
        server_default="true"
    )

    start_attraction_id = Column(
        Integer,
        ForeignKey("attractions.id", ondelete="SET NULL"),
        nullable=True
    )

    end_attraction_id = Column(
        Integer,
        ForeignKey("attractions.id", ondelete="SET NULL"),
        nullable=True
    )

    travel_seconds = Column(
        Float,
        nullable=False,
        default=0.0,
        server_default="0"
    )

    distance_km = Column(
        Float,
        nullable=False,
        default=0.0,
        server_default="0"
    )
    created_at = Column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
        nullable=False
    )

    updated_at = Column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
        onupdate=lambda: datetime.now(timezone.utc),
        nullable=False
    )

    trip = relationship(
        "Trip",
        back_populates="day_plans"
    )

    items = relationship(
        "DayPlanItem",
        back_populates="day_plan",
        cascade="all, delete-orphan",
        order_by="DayPlanItem.position"
    )

    __table_args__ = (
        UniqueConstraint(
            "trip_id",
            "plan_date",
            name="uq_trip_day_plan"
        ),
        CheckConstraint(
            "available_minutes BETWEEN 60 AND 720",
            name="ck_day_plan_available_minutes"
        ),
    )


class DayPlanItem(Base):
    __tablename__ = "day_plan_items"

    id = Column(Integer, primary_key=True)

    day_plan_id = Column(
        Integer,
        ForeignKey(
            "day_plans.id",
            ondelete="CASCADE"
        ),
        nullable=False
    )

    attraction_id = Column(
        Integer,
        ForeignKey(
            "attractions.id",
            ondelete="CASCADE"
        ),
        nullable=False
    )

    position = Column(
        Integer,
        nullable=False
    )

    day_plan = relationship(
        "DayPlan",
        back_populates="items"
    )

    attraction = relationship("Attraction")

    __table_args__ = (
        UniqueConstraint(
            "day_plan_id",
            "attraction_id",
            name="uq_day_plan_attraction"
        ),
        UniqueConstraint(
            "day_plan_id",
            "position",
            name="uq_day_plan_position"
        ),
        CheckConstraint(
            "position >= 0",
            name="ck_day_plan_position"
        ),
    )
class Expense(Base):
    __tablename__ = "expenses"

    id = Column(Integer, primary_key=True)

    trip_id = Column(
        Integer,
        ForeignKey("trips.id", ondelete="CASCADE"),
        nullable=False
    )

    title = Column(String(200), nullable=False)

    amount_in_cents = Column(Integer, nullable=False)

    paid_by_participant_id = Column(
        Integer,
        ForeignKey("trip_participants.id", ondelete="RESTRICT"),
        nullable=False
    )

    created_at = Column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
        nullable=False
    )

    shares = relationship(
        "ExpenseShare",
        back_populates="expense",
        cascade="all, delete-orphan",
        order_by="ExpenseShare.position"
    )

    __table_args__ = (
        CheckConstraint(
            "amount_in_cents > 0",
            name="ck_expense_positive_amount"
        ),
    )


class ExpenseShare(Base):
    __tablename__ = "expense_shares"

    expense_id = Column(
        Integer,
        ForeignKey("expenses.id", ondelete="CASCADE"),
        primary_key=True
    )

    participant_id = Column(
        Integer,
        ForeignKey("trip_participants.id", ondelete="RESTRICT"),
        primary_key=True
    )

    position = Column(Integer, nullable=False)

    expense = relationship(
        "Expense",
        back_populates="shares"
    )

    __table_args__ = (
        UniqueConstraint(
            "expense_id",
            "position",
            name="uq_expense_share_position"
        ),
        CheckConstraint(
            "position >= 0",
            name="ck_expense_share_position"
        ),
    )