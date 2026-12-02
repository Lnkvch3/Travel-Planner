
import os
import httpx

from pathlib import Path
from dotenv import load_dotenv

load_dotenv(Path(__file__).resolve().parents[1] / ".env")

ORS_BASE_URL = "https://api.heigit.org/openrouteservice"

SUPPORTED_PROFILES = {
    "foot-walking",
    "foot-hiking",
    "driving-car",
    "cycling-regular",
}


def get_route_matrix(
    locations: list[list[float]],
    profile: str = "foot-walking",
) -> dict:

    api_key = os.getenv("OPENROUTESERVICE_API_KEY")

    if not api_key:
        raise RuntimeError("Brak klucza OpenRouteService API")

    if profile not in SUPPORTED_PROFILES:
        raise ValueError("Nieobslugiwany profil transportu")

    if not 2 <= len(locations) <= 50:
        raise ValueError(
            "Liczba lokalizacji musi wynosic od 2 do 50"
        )

    for location in locations:
        if len(location) != 2:
            raise ValueError("Nieprawidlowe wspolrzedne")

        lon, lat = location

        if not (-180 <= lon <= 180 and -90 <= lat <= 90):
            raise ValueError("Nieprawidlowe wspolrzedne")

    url = f"{ORS_BASE_URL}/v2/matrix/{profile}"

    headers = {
        "Authorization": api_key,
        "Content-Type": "application/json",
        "Accept": "application/json",
    }

    payload = {
        "locations": locations,
        "metrics": ["distance", "duration"],
        "units": "m",
    }

    response = httpx.post(
        url,
        headers=headers,
        json=payload,
        timeout=30.0,
    )

    response.raise_for_status()

    data = response.json()

    return {
        "distances": data["distances"],
        "durations": data["durations"],
        "distance_unit": "m",
        "duration_unit": "s",
        "profile": profile,
        "locations_count": len(locations),
    }

def get_route_directions(
    locations: list[list[float]],
    profile: str = "foot-walking",
) -> dict:

    api_key = os.getenv("OPENROUTESERVICE_API_KEY")

    if not api_key:
        raise RuntimeError("Brak klucza OpenRouteService API")

    if profile not in SUPPORTED_PROFILES:
        raise ValueError("Nieobslugiwany profil transportu")

    if not 2 <= len(locations) <= 50:
        raise ValueError(
            "Liczba lokalizacji musi wynosic od 2 do 50"
        )

    for location in locations:
        if len(location) != 2:
            raise ValueError("Nieprawidlowe wspolrzedne")

        lon, lat = location

        if not (-180 <= lon <= 180 and -90 <= lat <= 90):
            raise ValueError("Nieprawidlowe wspolrzedne")

    url = f"{ORS_BASE_URL}/v2/directions/{profile}/geojson"

    headers = {
        "Authorization": api_key,
        "Content-Type": "application/json",
        "Accept": "application/geo+json",
    }

    payload = {
        "coordinates": locations,
        "instructions": False,
        "units": "m",
    }

    response = httpx.post(
        url,
        headers=headers,
        json=payload,
        timeout=30.0,
    )

    response.raise_for_status()

    data = response.json()

    features = data.get("features", [])

    if not features:
        raise RuntimeError("Nie znaleziono trasy")

    feature = features[0]

    geometry = feature["geometry"]
    summary = feature["properties"]["summary"]

    if geometry["type"] != "LineString":
        raise RuntimeError("Nieobslugiwany typ geometrii")

    coordinates = geometry["coordinates"]

    return {
        "coordinates": coordinates,
        "distance": summary["distance"],
        "duration": summary["duration"],
        "distance_unit": "m",
        "duration_unit": "s",
        "profile": profile,
        "locations_count": len(locations),
        "geometry_points_count": len(coordinates),
    }
