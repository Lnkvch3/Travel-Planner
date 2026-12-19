
from datetime import date
from pydantic import BaseModel, ConfigDict, Field, model_validator
from typing import Literal


class TripCreate(BaseModel):
    title: str = Field(min_length=1, max_length=200)
    destination: str = Field(min_length=1, max_length=200)
    start_date: date
    end_date: date
    description: str | None = None

    @model_validator(mode="after")
    def validate_dates(self):
        if self.end_date < self.start_date:
            raise ValueError("Data zakończenia nie może być wcześniejsza niż rozpoczęcia")
        return self


class TripResponse(TripCreate):
    id: int
    owner_id: int

    model_config = ConfigDict(from_attributes=True)

from pydantic import BaseModel, EmailStr, ConfigDict


class ParticipantCreate(BaseModel):
    username: str
    email: EmailStr


class ParticipantResponse(BaseModel):
    id: int
    user_id: int
    username: str
    email: str
    role: str

    model_config = ConfigDict(from_attributes=True)
  
from datetime import date
from pydantic import BaseModel, ConfigDict, Field


class AttractionCreate(BaseModel):
    name: str = Field(
        min_length=1,
        max_length=200
    )

    description: str | None = None

    latitude: float | None = Field(
        default=None,
        ge=-90,
        le=90
    )

    longitude: float | None = Field(
        default=None,
        ge=-180,
        le=180
    )

    visit_date: date | None = None

    duration_minutes: int = Field(
        default=60,
        ge=1,
        le=1440
    )

    priority: int = Field(
        default=3,
        ge=1,
        le=5
    )

class AttractionResponse(AttractionCreate):
    id: int
    trip_id: int
    order_index: int

    model_config = ConfigDict(from_attributes=True)
  
class AttractionPreference(BaseModel):
    attraction_id: int = Field(gt=0)

    duration_minutes: int = Field(
        ge=1,
        le=1440
    )

    priority: int = Field(
        ge=1,
        le=5
    )


class DayPlanSave(BaseModel):
    available_minutes: int = Field(
        ge=60,
        le=720
    )

    preferences: list[AttractionPreference]

    selected_attraction_ids: list[int]

    include_travel_time: bool = False

    transport_profile: Literal[
        "foot-walking",
        "foot-hiking",
        "driving-car",
        "cycling-regular"
    ] | None = None

    return_to_start: bool = True

    start_attraction_id: int | None = Field(
        default=None,
        gt=0
    )

    end_attraction_id: int | None = Field(
        default=None,
        gt=0
    )

    travel_seconds: float = Field(
        default=0,
        ge=0,
        allow_inf_nan=False
    )

    distance_km: float = Field(
        default=0,
        ge=0,
        allow_inf_nan=False
    )

    @model_validator(mode="after")
    def validate_plan(self):

        preference_ids = [
            item.attraction_id
            for item in self.preferences
        ]

        if len(preference_ids) != len(set(preference_ids)):
            raise ValueError(
                "Preferencje zawierają powtarzające się atrakcje"
            )

        selected = self.selected_attraction_ids

        if len(selected) != len(set(selected)):
            raise ValueError(
                "Plan zawiera powtarzające się atrakcje"
            )

        preferences = {
            item.attraction_id: item
            for item in self.preferences
        }

        if not set(selected).issubset(preferences):
            raise ValueError(
                "Brakuje preferencji dla wybranych atrakcji"
            )

        visit_minutes = sum(
            preferences[attraction_id].duration_minutes
            for attraction_id in selected
        )

        if self.include_travel_time:

            if self.transport_profile is None:
                raise ValueError(
                    "Wybierz środek transportu"
                )

            if self.start_attraction_id is None:
                raise ValueError(
                    "Wybierz punkt początkowy"
                )

            if not selected:
                raise ValueError(
                    "Plan musi zawierać przynajmniej jedną atrakcję"
                )

            if selected[0] != self.start_attraction_id:
                raise ValueError(
                    "Pierwsza atrakcja musi być punktem początkowym"
                )

            if self.return_to_start:

                if self.end_attraction_id not in (
                    None,
                    self.start_attraction_id
                ):
                    raise ValueError(
                        "Trasa zamknięta musi kończyć się w punkcie startowym"
                    )

                self.end_attraction_id = self.start_attraction_id

            else:

                if self.end_attraction_id is None:
                    raise ValueError(
                        "Wybierz punkt końcowy"
                    )

                if self.end_attraction_id == self.start_attraction_id:
                    raise ValueError(
                        "Punkty początkowy i końcowy muszą być różne"
                    )

                if selected[-1] != self.end_attraction_id:
                    raise ValueError(
                        "Ostatnia atrakcja musi być punktem końcowym"
                    )

            total_seconds = (
                visit_minutes * 60
                + self.travel_seconds
            )

        else:

            self.transport_profile = None
            self.start_attraction_id = None
            self.end_attraction_id = None
            self.return_to_start = True
            self.travel_seconds = 0
            self.distance_km = 0

            total_seconds = visit_minutes * 60

        if total_seconds > self.available_minutes * 60:
            raise ValueError(
                "Plan przekracza dostępny czas"
            )

        return self


class DayPlanResponse(DayPlanSave):
    id: int
    trip_id: int
    plan_date: date
    total_minutes: int
    total_score: int
class ExpenseCreate(BaseModel):
    title: str = Field(
        min_length=1,
        max_length=200
    )

    amount_in_cents: int = Field(
        gt=0,
        le=1000000000,
        strict=True
    )

    paid_by_participant_id: int = Field(gt=0)

    participant_ids: list[int] = Field(min_length=1)

    @model_validator(mode="after")
    def validate_expense(self):
        self.title = self.title.strip()

        if not self.title:
            raise ValueError("Nazwa wydatku nie może być pusta")

        if any(pid <= 0 for pid in self.participant_ids):
            raise ValueError("Niepoprawny identyfikator uczestnika")

        if len(self.participant_ids) != len(set(self.participant_ids)):
            raise ValueError("Uczestnicy nie mogą się powtarzać")

        return self


class ExpenseResponse(ExpenseCreate):
    id: int
    trip_id: int

    model_config = ConfigDict(from_attributes=True)

class AttractionEdit(BaseModel):
    name: str = Field(min_length=1, max_length=200)
    description: str | None = None
    visit_date: date

    @model_validator(mode="after")
    def validate_attraction(self):
        self.name = self.name.strip()

        if not self.name:
            raise ValueError("Nazwa atrakcji nie może być pusta")

        return self