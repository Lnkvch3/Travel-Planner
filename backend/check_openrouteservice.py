
import os
import json
import httpx

from pathlib import Path
from dotenv import load_dotenv

load_dotenv(Path(__file__).resolve().parent / ".env")

api_key = os.getenv("OPENROUTESERVICE_API_KEY")

if not api_key:
    raise RuntimeError("Brak klucza OpenRouteService API")

url = (
    "https://api.heigit.org/openrouteservice"
    "/v2/matrix/foot-walking"
)

headers = {
    "Authorization": api_key,
    "Content-Type": "application/json",
    "Accept": "application/json",
}

payload = {
    "locations": [
        [14.4114, 50.0865],
        [14.4016, 50.0911],
        [14.4213, 50.0875],
    ],
    "metrics": ["distance", "duration"],
    "units": "m",
}

response = httpx.post(
    url,
    headers=headers,
    json=payload,
    timeout=30.0,
)

print("Status HTTP:", response.status_code)

if response.status_code == 200:
    data = response.json()

    print("\nMACIERZ ODLEGLOSCI [m]:")
    print(json.dumps(data["distances"], indent=2))

    print("\nMACIERZ CZASOW [s]:")
    print(json.dumps(data["durations"], indent=2))

else:
    print("Blad API:")
    print(response.text)
