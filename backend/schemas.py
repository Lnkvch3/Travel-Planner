
from datetime import date
from pydantic import BaseModel, ConfigDict, Field, model_validator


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

        total_minutes = sum(
            preferences[attraction_id].duration_minutes
            for attraction_id in selected
        )

        if total_minutes > self.available_minutes:
            raise ValueError(
                "Plan przekracza dostępny czas zwiedzania"
            )

        return self


class DayPlanResponse(DayPlanSave):
    id: int
    trip_id: int
    plan_date: date
    total_minutes: int
    total_score: int