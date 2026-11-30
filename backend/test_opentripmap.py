
import os
import time
import httpx
from pathlib import Path
from dotenv import load_dotenv

load_dotenv(Path(__file__).resolve().parent / ".env")

api_key = os.getenv("OPENTRIPMAP_API_KEY")

if not api_key:
    raise RuntimeError("Brak klucza API")

url = "https://api.opentripmap.com/0.1/en/places/radius"

params = {
    "radius": 10000,
    "lon": 14.4212535,
    "lat": 50.0874654,
    "apikey": api_key,
}

start = time.perf_counter()

all_attractions = {}
page_size = 500
offset = 0

try:
    with httpx.Client(timeout=30.0) as client:

        # Sprawdzamy całkowitą liczbę atrakcji
        response = client.get(
            url,
            params={**params, "format": "count"}
        )
        response.raise_for_status()

        total = response.json()["count"]

        print("Wszystkie dostępne atrakcje:", total)

        # Pobieramy kolejne partie
        while offset < total:

            response = client.get(
                url,
                params={
                    **params,
                    "format": "json",
                    "limit": page_size,
                    "offset": offset,
                }
            )

            response.raise_for_status()
            places = response.json()

            if not isinstance(places, list) or not places:
                break

            previous_count = len(all_attractions)

            for place in places:
                all_attractions[place["xid"]] = place

            if len(all_attractions) == previous_count:
                print("API nie zwróciło nowych atrakcji")
                break

            offset += len(places)

            print(
                f"Pobrano: {len(all_attractions)} / {total}"
            )

            time.sleep(0.2)

    print("------------------------------")
    print("Łącznie pobrano:", len(all_attractions))
    print("Czas:", round(time.perf_counter() - start, 2), "s")

    if len(all_attractions) == total:
        print("Pobrano wszystkie dostępne atrakcje!")
    else:
        print("Pobieranie niekompletne")

    print("------------------------------")

    for place in list(all_attractions.values())[:10]:
        print("-", place.get("name"))

except httpx.HTTPStatusError as error:
    print("Błąd HTTP:", error.response.status_code)

except httpx.RequestError:
    print("Błąd połączenia z API")
