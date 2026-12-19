import os
import time
import httpx
from pydantic import BaseModel
from services.openrouteservice_service import (
    get_route_matrix,
    get_route_directions,
)
from road_network import fetch_road_network
from datetime import date, datetime, timezone
from pathlib import Path
from dotenv import load_dotenv
load_dotenv(Path(__file__).resolve().parent / ".env")
from fastapi import Query
from threading import Lock
from urllib.parse import quote, urlparse, unquote
from fastapi import FastAPI, Depends, HTTPException
from sqlalchemy.orm import Session
from database import SessionLocal
from models import (
    Trip,
    User,
    TripParticipant,
    Attraction,
    DayPlan,
    DayPlanItem
)
from schemas import (
    TripCreate,
    TripResponse,
    ParticipantCreate,
    ParticipantResponse,
    AttractionCreate,
    AttractionResponse,
    AttractionPreference,
    DayPlanSave,
    DayPlanResponse
)
from expense_routes import router as expense_router
from models import Expense, ExpenseShare
from schemas import AttractionEdit
app = FastAPI(title="Travel Planner API")
app.include_router(expense_router)
# =====================================
# CACHE ATRAKCJI — 24 GODZINY
# =====================================
ATTRACTIONS_CACHE = {}
CACHE_TTL = 24 * 60 * 60
CACHE_LOCK = Lock()
def get_cached_attractions(key):
    with CACHE_LOCK:
        cached = ATTRACTIONS_CACHE.get(key)
        if cached is None:
            return None
        timestamp, attractions = cached
        if time.monotonic() - timestamp > CACHE_TTL:
            del ATTRACTIONS_CACHE[key]
            return None
        return [item.copy() for item in attractions]
def save_cached_attractions(key, attractions):
    with CACHE_LOCK:
        ATTRACTIONS_CACHE[key] = (
            time.monotonic(),
            [item.copy() for item in attractions],
        )
def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
@app.get("/")
def home():
    return {"message": "Travel Planner API działa!", "status": "ok"}
@app.get("/health")
def health():
    return {"status": "ok"}
@app.post("/trips", response_model=TripResponse, status_code=201)
def create_trip(trip: TripCreate, db: Session = Depends(get_db)):
    # Tymczasowy użytkownik testowy.
    # Zastąpimy go autoryzacją przed udostępnieniem aplikacji.
    user = db.query(User).filter(User.email == "test@example.com").first()
    if user is None:
        user = User(
            username="Test User",
            email="test@example.com",
            password_hash="TEST_ACCOUNT_NO_LOGIN"
        )
        db.add(user)
        db.commit()
        db.refresh(user)
    new_trip = Trip(**trip.model_dump(), owner_id=user.id)
    db.add(new_trip)
    db.commit()
    db.refresh(new_trip)
    return new_trip
@app.get("/trips", response_model=list[TripResponse])
def get_trips(db: Session = Depends(get_db)):
    return db.query(Trip).order_by(Trip.id.desc()).all()
@app.get("/trips/{trip_id}", response_model=TripResponse)
def get_trip(trip_id: int, db: Session = Depends(get_db)):
    trip = db.query(Trip).filter(Trip.id == trip_id).first()
    if trip is None:
        raise HTTPException(status_code=404, detail="Nie znaleziono podróży")
    return trip
@app.get(
    "/trips/{trip_id}/participants",
    response_model=list[ParticipantResponse],
)
def get_participants(
    trip_id: int,
    db: Session = Depends(get_db),
):
    trip = db.query(Trip).filter(Trip.id == trip_id).first()
    if trip is None:
        raise HTTPException(
            status_code=404,
            detail="Nie znaleziono podróży",
        )
    participants = (
        db.query(TripParticipant, User)
        .join(User, TripParticipant.user_id == User.id)
        .filter(TripParticipant.trip_id == trip_id)
        .order_by(TripParticipant.id)
        .all()
    )
    return [
        ParticipantResponse(
            id=participant.id,
            user_id=user.id,
            username=user.username,
            email=user.email,
            role=participant.role,
        )
        for participant, user in participants
    ]
@app.post(
    "/trips/{trip_id}/participants",
    response_model=ParticipantResponse,
    status_code=201,
)
def add_participant(
    trip_id: int,
    participant: ParticipantCreate,
    db: Session = Depends(get_db),
):
    trip = db.query(Trip).filter(Trip.id == trip_id).first()
    if trip is None:
        raise HTTPException(
            status_code=404,
            detail="Nie znaleziono podróży",
        )
    username = participant.username.strip()
    email = participant.email.strip().lower()
    if not username:
        raise HTTPException(
            status_code=422,
            detail="Imię uczestnika nie może być puste",
        )
    user = db.query(User).filter(User.email == email).first()
    if user is None:
        import secrets
        user = User(
            username=username,
            email=email,
            password_hash="INVITED_" + secrets.token_hex(16),
        )
        db.add(user)
        db.flush()
    existing = (
        db.query(TripParticipant)
        .filter(
            TripParticipant.trip_id == trip_id,
            TripParticipant.user_id == user.id,
        )
        .first()
    )
    if existing is not None:
        raise HTTPException(
            status_code=409,
            detail="Ta osoba jest już uczestnikiem podróży",
        )
    new_participant = TripParticipant(
        trip_id=trip_id,
        user_id=user.id,
        role="member",
    )
    db.add(new_participant)
    db.commit()
    db.refresh(new_participant)
    return ParticipantResponse(
        id=new_participant.id,
        user_id=user.id,
        username=user.username,
        email=user.email,
        role=new_participant.role,
    )
@app.delete(
    "/trips/{trip_id}/participants/{participant_id}",
    status_code=204
)
def delete_participant(
    trip_id: int,
    participant_id: int,
    db: Session = Depends(get_db)
):
    trip = (
        db.query(Trip)
        .filter(Trip.id == trip_id)
        .with_for_update()
        .first()
    )

    if trip is None:
        raise HTTPException(
            status_code=404,
            detail="Nie znaleziono podróży"
        )

    participant = (
        db.query(TripParticipant)
        .filter(
            TripParticipant.id == participant_id,
            TripParticipant.trip_id == trip_id
        )
        .first()
    )

    if participant is None:
        raise HTTPException(
            status_code=404,
            detail="Nie znaleziono uczestnika"
        )

    paid_expense = (
        db.query(Expense)
        .filter(
            Expense.paid_by_participant_id == participant_id
        )
        .first()
    )

    expense_share = (
        db.query(ExpenseShare)
        .filter(
            ExpenseShare.participant_id == participant_id
        )
        .first()
    )

    if paid_expense is not None or expense_share is not None:
        raise HTTPException(
            status_code=409,
            detail=(
                "Nie można usunąć uczestnika "
                "powiązanego z wydatkami"
            )
        )

    db.delete(participant)
    db.commit()
@app.get(
    "/trips/{trip_id}/attractions",
    response_model=list[AttractionResponse],
)
def get_attractions(
    trip_id: int,
    db: Session = Depends(get_db),
):
    trip = db.query(Trip).filter(Trip.id == trip_id).first()
    if trip is None:
        raise HTTPException(
            status_code=404,
            detail="Nie znaleziono podróży",
        )
    return (
        db.query(Attraction)
        .filter(Attraction.trip_id == trip_id)
        .order_by(
            Attraction.visit_date,
            Attraction.order_index,
            Attraction.id,
        )
        .all()
    )

def invalidate_day_plan(
    db: Session,
    trip_id: int,
    plan_date: date | None
):
    if plan_date is None:
        return

    plan = (
        db.query(DayPlan)
        .filter(
            DayPlan.trip_id == trip_id,
            DayPlan.plan_date == plan_date
        )
        .first()
    )

    if plan is not None:
        db.delete(plan)
        db.flush()


@app.post(
    "/trips/{trip_id}/attractions",
    response_model=AttractionResponse,
    status_code=201,
)
def add_attraction(
    trip_id: int,
    attraction: AttractionCreate,
    db: Session = Depends(get_db),
):
    trip = (
        db.query(Trip)
        .filter(Trip.id == trip_id)
        .with_for_update()
        .first()
    )

    if trip is None:
        raise HTTPException(
            status_code=404,
            detail="Nie znaleziono podróży",
        )

    if (
        attraction.visit_date is not None
        and not (
            trip.start_date
            <= attraction.visit_date
            <= trip.end_date
        )
    ):
        raise HTTPException(
            status_code=422,
            detail="Data atrakcji musi mieścić się w terminie podróży",
        )

    new_attraction = Attraction(
        trip_id=trip_id,
        **attraction.model_dump(),
    )

    invalidate_day_plan(
        db,
        trip_id,
        attraction.visit_date
    )

    db.add(new_attraction)
    db.commit()
    db.refresh(new_attraction)

    return new_attraction
# NOWA FUNKCJA — KONIEC


@app.post(
    "/trips/{trip_id}/attractions",
    response_model=AttractionResponse,
    status_code=201,
)
@app.delete(
    "/trips/{trip_id}/attractions/{attraction_id}",
    status_code=204,
)
def delete_attraction(
    trip_id: int,
    attraction_id: int,
    db: Session = Depends(get_db),
):
    trip = (
        db.query(Trip)
        .filter(Trip.id == trip_id)
        .with_for_update()
        .first()
    )

    if trip is None:
        raise HTTPException(
            status_code=404,
            detail="Nie znaleziono podróży",
        )

    attraction = (
        db.query(Attraction)
        .filter(
            Attraction.id == attraction_id,
            Attraction.trip_id == trip_id,
        )
        .first()
    )

    if attraction is None:
        raise HTTPException(
            status_code=404,
            detail="Nie znaleziono atrakcji",
        )

    invalidate_day_plan(
        db,
        trip_id,
        attraction.visit_date
    )

    db.delete(attraction)
    db.commit()
# =====================================
# PLANOWANIE ZWIEDZANIA
# =====================================

def get_trip_for_plan(
    trip_id: int,
    plan_date: date,
    db: Session
):
    trip = db.query(Trip).filter(
        Trip.id == trip_id
    ).first()

    if trip is None:
        raise HTTPException(
            status_code=404,
            detail="Nie znaleziono podróży"
        )

    if not trip.start_date <= plan_date <= trip.end_date:
        raise HTTPException(
            status_code=422,
            detail="Data planu musi mieścić się w terminie podróży"
        )

    return trip


def get_day_attractions(
    trip_id: int,
    plan_date: date,
    db: Session
):
    return (
        db.query(Attraction)
        .filter(
            Attraction.trip_id == trip_id,
            Attraction.visit_date == plan_date
        )
        .order_by(
            Attraction.order_index,
            Attraction.id
        )
        .all()
    )


def build_day_plan_response(
    plan: DayPlan,
    attractions: list
):
    preferences = [
        AttractionPreference(
            attraction_id=attraction.id,
            duration_minutes=attraction.duration_minutes,
            priority=attraction.priority
        )
        for attraction in attractions
    ]

    attraction_map = {
        attraction.id: attraction
        for attraction in attractions
    }

    selected_ids = [
        item.attraction_id
        for item in plan.items
        if item.attraction_id in attraction_map
    ]

    total_minutes = sum(
        attraction_map[attraction_id].duration_minutes
        for attraction_id in selected_ids
    )

    total_score = sum(
        attraction_map[attraction_id].priority
        for attraction_id in selected_ids
    )
    

    return DayPlanResponse(
        id=plan.id,
        trip_id=plan.trip_id,
        plan_date=plan.plan_date,
        available_minutes=plan.available_minutes,
        preferences=preferences,
        selected_attraction_ids=selected_ids,
        total_minutes=total_minutes,
        total_score=total_score,
        include_travel_time=plan.include_travel_time,
        transport_profile=plan.transport_profile,
        return_to_start=plan.return_to_start,
        start_attraction_id=plan.start_attraction_id,
        end_attraction_id=plan.end_attraction_id,
        travel_seconds=plan.travel_seconds,
        distance_km=plan.distance_km
    )
@app.get(
    "/trips/{trip_id}/day-plans/{plan_date}",
    response_model=DayPlanResponse
)
def get_day_plan(
    trip_id: int,
    plan_date: date,
    db: Session = Depends(get_db)
):
    get_trip_for_plan(
        trip_id,
        plan_date,
        db
    )

    plan = (
        db.query(DayPlan)
        .filter(
            DayPlan.trip_id == trip_id,
            DayPlan.plan_date == plan_date
        )
        .first()
    )

    if plan is None:
        raise HTTPException(
            status_code=404,
            detail="Nie zapisano jeszcze planu tego dnia"
        )

    attractions = get_day_attractions(
        trip_id,
        plan_date,
        db
    )

    return build_day_plan_response(
        plan,
        attractions
    )
@app.put(
    "/trips/{trip_id}/day-plans/{plan_date}",
    response_model=DayPlanResponse
)
def save_day_plan(
    trip_id: int,
    plan_date: date,
    data: DayPlanSave,
    db: Session = Depends(get_db)
):
    trip = get_trip_for_plan(
        trip_id,
        plan_date,
        db
    )

    # Blokada rekordu podróży na czas zapisu
    db.query(Trip).filter(
        Trip.id == trip.id
    ).with_for_update().one()

    attractions = get_day_attractions(
        trip_id,
        plan_date,
        db
    )

    attraction_map = {
        attraction.id: attraction
        for attraction in attractions
    }

    preference_ids = {
        preference.attraction_id
        for preference in data.preferences
    }

    # Preferencje muszą dotyczyć wszystkich
    # aktualnych atrakcji danego dnia
    if preference_ids != set(attraction_map):
        raise HTTPException(
            status_code=422,
            detail=(
                "Lista atrakcji nie jest zgodna "
                "z aktualnymi atrakcjami tego dnia"
            )
        )

    # Aktualizacja preferencji
    for preference in data.preferences:
        attraction = attraction_map[
            preference.attraction_id
        ]

        attraction.duration_minutes = (
            preference.duration_minutes
        )

        attraction.priority = preference.priority

    # Sprawdzenie, czy plan już istnieje
    plan = (
        db.query(DayPlan)
        .filter(
            DayPlan.trip_id == trip_id,
            DayPlan.plan_date == plan_date
        )
        .first()
    )

    if plan is None:
        plan = DayPlan(
            trip_id=trip_id,
            plan_date=plan_date,
            available_minutes=data.available_minutes
        )

        db.add(plan)
        db.flush()

    else:
        plan.available_minutes = (
            data.available_minutes
        )

        plan.updated_at = datetime.now(timezone.utc)

        # Usunięcie poprzednich elementów planu,
        # ale nie samych atrakcji
        plan.items.clear()
        db.flush()
    # Zapis parametrów zoptymalizowanej trasy
    plan.include_travel_time = data.include_travel_time
    plan.transport_profile = data.transport_profile
    plan.return_to_start = data.return_to_start
    plan.start_attraction_id = data.start_attraction_id
    plan.end_attraction_id = data.end_attraction_id
    plan.travel_seconds = data.travel_seconds
    plan.distance_km = data.distance_km
    # Zapis nowej listy wybranych atrakcji
    for position, attraction_id in enumerate(
        data.selected_attraction_ids
    ):
        plan.items.append(
            DayPlanItem(
                attraction_id=attraction_id,
                position=position
            )
        )

    db.commit()
    db.refresh(plan)

    return build_day_plan_response(
        plan,
        attractions
    )
# =====================================
# GLOBALNY KATALOG ATRAKCJI
# OpenTripMap API
# =====================================
OPENTRIPMAP_API_URL = (
    "https://api.opentripmap.com/0.1/en/places/radius"
)
PLACE_CATEGORIES = {
    "wszystkie": None,
    "zabytki": "historic,architecture",
    "muzea": "museums",
    "parki": "gardens_and_parks",
    "punkty_widokowe": "view_points",
    "gastronomia": "foods",
}
def attraction_score(place: dict) -> int:
    rate = str(place.get("rate") or "0")
    digits = "".join(
        character for character in rate
        if character.isdigit()
    )
    score = int(digits or "0") * 20
    kinds = set(
        (place.get("kinds") or "").split(",")
    )
    if "historic" in kinds:
        score += 15
    if "architecture" in kinds:
        score += 10
    if "museums" in kinds:
        score += 15
    if place.get("wikidata"):
        score += 20
    return score
def fetch_opentripmap_places(
    lat: float,
    lon: float,
    radius: int,
    category: str,
):
    api_key = os.getenv("OPENTRIPMAP_API_KEY")
    if not api_key:
        raise HTTPException(
            status_code=503,
            detail="Brak klucza OpenTripMap API",
        )
    params = {
        "lat": lat,
        "lon": lon,
        "radius": radius,
        "apikey": api_key,
    }
    kinds = PLACE_CATEGORIES[category]
    if kinds:
        params["kinds"] = kinds
    all_places = {}
    page_size = 500
    offset = 0
    try:
        with httpx.Client(timeout=30.0) as client:
            response = client.get(
                OPENTRIPMAP_API_URL,
                params={
                    **params,
                    "format": "count",
                },
            )
            response.raise_for_status()
            total = int(response.json()["count"])
            print("Dostępne atrakcje:", total)
            while offset < total:
                response = client.get(
                    OPENTRIPMAP_API_URL,
                    params={
                        **params,
                        "format": "json",
                        "limit": page_size,
                        "offset": offset,
                    },
                )
                response.raise_for_status()
                places = response.json()
                if not isinstance(places, list):
                    raise ValueError(
                        "Nieprawidłowy format danych"
                    )
                if not places:
                    break
                previous_count = len(all_places)
                for place in places:
                    all_places[place["xid"]] = place
                if len(all_places) == previous_count:
                    break
                offset += len(places)
                print(
                    f"Pobrano: {len(all_places)} / {total}"
                )
                time.sleep(0.2)
            if len(all_places) != total:
                raise ValueError(
                    "Niekompletne pobieranie atrakcji"
                )
    except httpx.HTTPStatusError as error:
        print(
            "OpenTripMap HTTP:",
            error.response.status_code,
        )
        raise HTTPException(
            status_code=502,
            detail="Błąd OpenTripMap API",
        )
    except (
        httpx.RequestError,
        ValueError,
        KeyError,
        TypeError,
    ):
        raise HTTPException(
            status_code=502,
            detail="Nie udało się pobrać pełnego katalogu",
        )
    attractions = []
    for place in all_places.values():
        point = place.get("point") or {}
        latitude = point.get("lat")
        longitude = point.get("lon")
        name = (
            place.get("name") or ""
        ).strip()
        if latitude is None or longitude is None:
            continue
        attractions.append({
            "id": place["xid"],
            "xid": place["xid"],
            "name": name or "Obiekt bez nazwy",
            "category": category,
            "kinds": place.get("kinds", ""),
            "latitude": latitude,
            "longitude": longitude,
            "score": attraction_score(place),
            "rate": place.get("rate"),
            "distance": place.get("dist"),
            "wikipedia": None,
            "wikidata": place.get("wikidata"),
            "website": None,
            "image": None,
        })
    attractions.sort(
        key=lambda item: (
            -item["score"],
            item["name"].lower(),
        )
    )
    print(
        "Gotowe atrakcje:",
        len(attractions),
    )
    return attractions
@app.get("/places/discover")
def discover_places(
    lat: float,
    lon: float,
    radius: int = 10000,
    category: str = "wszystkie",
):
    if not (
        -90 <= lat <= 90
        and -180 <= lon <= 180
    ):
        raise HTTPException(
            status_code=422,
            detail="Nieprawidłowe współrzędne",
        )
    if radius < 100 or radius > 10000:
        raise HTTPException(
            status_code=422,
            detail="Promień musi wynosić od 100 do 10000 m",
        )
    if category not in PLACE_CATEGORIES:
        raise HTTPException(
            status_code=422,
            detail="Nieznana kategoria",
        )
    cache_key = (
        round(lat, 4),
        round(lon, 4),
        radius,
        category,
    )
    cached_results = get_cached_attractions(
        cache_key
    )
    if cached_results is not None:
        print("CACHE HIT - zapisane atrakcje")
        return cached_results
    print("CACHE MISS - OpenTripMap")
    attractions = fetch_opentripmap_places(
        lat=lat,
        lon=lon,
        radius=radius,
        category=category,
    )
    save_cached_attractions(
        cache_key,
        attractions,
    )
    print(
        f"CACHE SAVE - {len(attractions)} atrakcji"
    )
    return attractions
# =====================================
# SZCZEGÓŁY ATRAKCJI Z OPENTRIPMAP
# =====================================
@app.get("/places/opentripmap-details")
def get_opentripmap_details(
    xid: str = Query(..., min_length=1, max_length=100)
):
    api_key = os.getenv("OPENTRIPMAP_API_KEY")
    if not api_key:
        raise HTTPException(
            status_code=503,
            detail="Brak klucza OpenTripMap API"
        )
    url = (
        "https://api.opentripmap.com/0.1/en/places/xid/"
        + quote(xid, safe="")
    )
    try:
        response = httpx.get(
            url,
            params={"apikey": api_key},
            timeout=20.0
        )
        response.raise_for_status()
        data = response.json()
    except httpx.HTTPStatusError as error:
        if error.response.status_code == 404:
            raise HTTPException(
                status_code=404,
                detail="Nie znaleziono atrakcji"
            )
        raise HTTPException(
            status_code=502,
            detail="Błąd OpenTripMap API"
        )
    except (httpx.RequestError, ValueError):
        raise HTTPException(
            status_code=502,
            detail="Nie udało się pobrać szczegółów atrakcji"
        )
    wikipedia = data.get("wikipedia_extracts") or {}
    info = data.get("info") or {}
    extract = next((value.strip() for value in (
        wikipedia.get("text"), info.get("descr")
    ) if isinstance(value, str) and value.strip()), "")
    source = "OpenTripMap"
    if not extract:
        wikipedia_url = data.get("wikipedia")
        if isinstance(wikipedia_url, str):
            try:
                parsed = urlparse(wikipedia_url)
                hostname = parsed.hostname or ""
                if hostname.endswith(".wikipedia.org") and "/wiki/" in parsed.path:
                    language = hostname.split(".")[0]
                    title = unquote(parsed.path.split("/wiki/", 1)[1])
                    details = get_place_details(f"{language}:{title}")
                    extract = (details.get("extract") or "").strip()
                    if extract:
                        source = "Wikipedia"
            except (HTTPException, ValueError, httpx.HTTPError) as error:
                print("Wikipedia fallback error:", error)
    print("ATTRACTION NAME:", data.get("name"))
    print("ATTRACTION DESCRIPTION:", extract)
    return {
        "xid": xid,
        "title": data.get("name"),
        "extract": extract,
        "image": None,
        "image_source": None,
        "wikipedia_url": data.get("wikipedia"),
        "website": data.get("url"),
        "address": data.get("address"),
        "kinds": data.get("kinds"),
        "rate": data.get("rate"),
        "source": source
    }
# =====================================
# SZCZEGÓŁY ATRAKCJI Z WIKIPEDII
# =====================================
@app.get("/places/details")
def get_place_details(wikipedia: str = Query(..., min_length=3)):
    wikipedia = wikipedia.strip()
    if ":" not in wikipedia:
        raise HTTPException(
            status_code=422,
            detail="Nieprawidłowy identyfikator Wikipedii",
        )
    language, title = wikipedia.split(":", 1)
    language = language.lower()
    if not language.isalpha() or not (2 <= len(language) <= 12):
        raise HTTPException(
            status_code=422,
            detail="Nieprawidłowy język Wikipedii",
        )
    if not title.strip():
        raise HTTPException(
            status_code=422,
            detail="Brak tytułu artykułu",
        )
    url = f"https://{language}.wikipedia.org/w/api.php"
    try:
        response = httpx.get(
            url,
            params={
                "action": "query",
                "format": "json",
                "prop": "extracts|info",
                "titles": title,
                "exintro": "1",
                "explaintext": "1",
                "inprop": "url",
                "redirects": "1",
            },
            headers={
                "User-Agent": (
                    "TravelPlannerThesis/1.0 "
                    "(contact: lnkvch13@gmail.com)"
                ),
                "Accept": "application/json",
            },
            timeout=20.0,
            follow_redirects=True,
        )
        response.raise_for_status()
        data = response.json()
    except httpx.HTTPError as e:
        print("Wikipedia error:", repr(e))
        raise HTTPException(
            status_code=502,
            detail="Nie udało się pobrać danych z Wikipedii",
        )
    pages = data.get("query", {}).get("pages", {})
    page = next(iter(pages.values()), None)
    if not page or "missing" in page:
        raise HTTPException(
            status_code=404,
            detail="Nie znaleziono artykułu w Wikipedii",
        )
    return {
        "title": page.get("title"),
        "description": None,
        "extract": page.get("extract"),
        "image": None,
        "wikipedia_url": page.get("fullurl"),
    }
# =====================================
# WYSZUKIWANIE MIAST I LOKALIZACJI
# OpenStreetMap Nominatim
# =====================================
@app.get("/places/search")
def search_places(q: str = Query(..., min_length=3)):
    query = q.strip()
    if len(query) < 3:
        raise HTTPException(
            status_code=422,
            detail="Wpisz co najmniej 3 znaki",
        )
    try:
        response = httpx.get(
            "https://nominatim.openstreetmap.org/search",
            params={
                "q": query,
                "format": "json",
                "addressdetails": 1,
                "limit": 10,
            },
            headers={
                "User-Agent": (
                    "TravelPlannerThesis/1.0 "
                    "(contact: lnkvch13@gmail.com)"
                ),
                "Accept": "application/json",
            },
            timeout=20.0,
        )
        response.raise_for_status()
        data = response.json()
    except httpx.HTTPError as e:
        print("Nominatim error:", repr(e))
        raise HTTPException(
            status_code=502,
            detail="Nie udało się wyszukać lokalizacji",
        )
    return [
        {
            "name": (
                place.get("name")
                or place.get("display_name", "").split(",")[0]
            ),
            "display_name": place.get("display_name"),
            "lat": place.get("lat"),
            "lon": place.get("lon"),
        }
        for place in data
    ]
# =====================================
# SIEĆ DRÓG OPENSTREETMAP
# =====================================

@app.get("/roads/network")
def get_road_network(
    latitude: float = Query(..., ge=-90, le=90),
    longitude: float = Query(..., ge=-180, le=180),
    radius: int = Query(1500, ge=100, le=3000),
):
    try:
        return fetch_road_network(
            latitude,
            longitude,
            radius,
        )

    except httpx.TimeoutException:
        raise HTTPException(
            status_code=504,
            detail="Przekroczono czas pobierania sieci dróg.",
        )

    except httpx.HTTPError:
        raise HTTPException(
            status_code=502,
            detail="Nie udało się pobrać danych OpenStreetMap.",
        )

    except RuntimeError:
        raise HTTPException(
            status_code=502,
            detail="Otrzymano niepełne dane sieci dróg.",
        )
    
# =====================================
# MACIERZ ODLEGŁOŚCI I CZASÓW
# OpenRouteService Matrix API
# =====================================

class RouteMatrixRequest(BaseModel):
    locations: list[list[float]]
    profile: str = "foot-walking"


@app.post("/routes/matrix")
def route_matrix(request: RouteMatrixRequest):
    try:
        return get_route_matrix(
            locations=request.locations,
            profile=request.profile,
        )

    except ValueError as error:
        raise HTTPException(
            status_code=422,
            detail=str(error),
        )

    except httpx.TimeoutException:
        raise HTTPException(
            status_code=504,
            detail="Przekroczono czas oczekiwania na OpenRouteService",
        )

    except httpx.HTTPStatusError as error:
        if error.response.status_code == 429:
            raise HTTPException(
                status_code=429,
                detail="Przekroczono limit zapytań OpenRouteService",
            )

        raise HTTPException(
            status_code=502,
            detail="Błąd odpowiedzi OpenRouteService",
        )

    except httpx.RequestError:
        raise HTTPException(
            status_code=502,
            detail="Brak połączenia z OpenRouteService",
        )

    except RuntimeError as error:
        raise HTTPException(
            status_code=503,
            detail=str(error),
        )

class RouteDirectionsRequest(BaseModel):
    locations: list[list[float]]
    profile: str = "foot-walking"


@app.post("/routes/directions")
def route_directions(request: RouteDirectionsRequest):

    try:
        return get_route_directions(
            locations=request.locations,
            profile=request.profile,
        )

    except ValueError as error:
        raise HTTPException(
            status_code=422,
            detail=str(error),
        )

    except httpx.TimeoutException:
        raise HTTPException(
            status_code=504,
            detail="Przekroczono czas oczekiwania na OpenRouteService",
        )

    except httpx.HTTPStatusError as error:
        if error.response.status_code == 429:
            raise HTTPException(
                status_code=429,
                detail="Przekroczono limit zapytan OpenRouteService",
            )

        raise HTTPException(
            status_code=502,
            detail="Nie udalo sie pobrac geometrii trasy",
        )

    except httpx.RequestError:
        raise HTTPException(
            status_code=502,
            detail="Brak polaczenia z OpenRouteService",
        )

    except RuntimeError as error:
        raise HTTPException(
            status_code=503,
            detail=str(error),
        )
# =====================================
# EDYCJA PODRÓŻY
# =====================================

@app.put(
    "/trips/{trip_id}",
    response_model=TripResponse
)
def update_trip(
    trip_id: int,
    data: TripCreate,
    db: Session = Depends(get_db)
):
    trip = (
        db.query(Trip)
        .filter(Trip.id == trip_id)
        .with_for_update()
        .first()
    )

    if trip is None:
        raise HTTPException(
            status_code=404,
            detail="Nie znaleziono podróży"
        )

    attractions = (
        db.query(Attraction)
        .filter(Attraction.trip_id == trip_id)
        .all()
    )

    for attraction in attractions:
        if attraction.visit_date is not None:
            if not (
                data.start_date
                <= attraction.visit_date
                <= data.end_date
            ):
                raise HTTPException(
                    status_code=422,
                    detail=(
                        "Nowy termin nie obejmuje wszystkich "
                        "zaplanowanych atrakcji"
                    )
                )

    plans = (
        db.query(DayPlan)
        .filter(DayPlan.trip_id == trip_id)
        .all()
    )

    for plan in plans:
        if not (
            data.start_date
            <= plan.plan_date
            <= data.end_date
        ):
            raise HTTPException(
                status_code=422,
                detail=(
                    "Nowy termin nie obejmuje "
                    "zapisanych planów zwiedzania"
                )
            )

    for field, value in data.model_dump().items():
        setattr(trip, field, value)

    db.commit()
    db.refresh(trip)

    return trip


# =====================================
# USUWANIE PODRÓŻY
# =====================================

@app.delete(
    "/trips/{trip_id}",
    status_code=204
)
def delete_trip(
    trip_id: int,
    db: Session = Depends(get_db)
):
    trip = (
        db.query(Trip)
        .filter(Trip.id == trip_id)
        .with_for_update()
        .first()
    )

    if trip is None:
        raise HTTPException(
            status_code=404,
            detail="Nie znaleziono podróży"
        )

    # Najpierw usuwamy wydatki i ich udziały.
    expenses = (
        db.query(Expense)
        .filter(Expense.trip_id == trip_id)
        .all()
    )

    for expense in expenses:
        db.delete(expense)

    db.flush()

    # Następnie plany i elementy planów.
    plans = (
        db.query(DayPlan)
        .filter(DayPlan.trip_id == trip_id)
        .all()
    )

    for plan in plans:
        db.delete(plan)

    db.flush()

    # Usuwamy atrakcje.
    db.query(Attraction).filter(
        Attraction.trip_id == trip_id
    ).delete(synchronize_session=False)

    # Usuwamy powiązania uczestników z podróżą.
    db.query(TripParticipant).filter(
        TripParticipant.trip_id == trip_id
    ).delete(synchronize_session=False)

    # Na końcu usuwamy samą podróż.
    db.query(Trip).filter(
        Trip.id == trip_id
    ).delete(synchronize_session=False)

    db.commit()


# =====================================
# EDYCJA ATRAKCJI
# =====================================

@app.patch(
    "/trips/{trip_id}/attractions/{attraction_id}",
    response_model=AttractionResponse
)
def update_attraction(
    trip_id: int,
    attraction_id: int,
    data: AttractionEdit,
    db: Session = Depends(get_db)
):
    trip = (
        db.query(Trip)
        .filter(Trip.id == trip_id)
        .with_for_update()
        .first()
    )

    if trip is None:
        raise HTTPException(
            status_code=404,
            detail="Nie znaleziono podróży"
        )

    attraction = (
        db.query(Attraction)
        .filter(
            Attraction.id == attraction_id,
            Attraction.trip_id == trip_id
        )
        .first()
    )

    if attraction is None:
        raise HTTPException(
            status_code=404,
            detail="Nie znaleziono atrakcji"
        )

    if not (
        trip.start_date
        <= data.visit_date
        <= trip.end_date
    ):
        raise HTTPException(
            status_code=422,
            detail="Data atrakcji jest poza terminem podróży"
        )

    old_date = attraction.visit_date

    invalidate_day_plan(db, trip_id, old_date)

    if data.visit_date != old_date:
        invalidate_day_plan(
            db,
            trip_id,
            data.visit_date
        )

    attraction.name = data.name
    attraction.description = data.description
    attraction.visit_date = data.visit_date

    db.commit()
    db.refresh(attraction)

    return attraction
