
import time
import httpx

url = "https://overpass.private.coffee/api/interpreter"

query = """
[out:json][timeout:15];
node(around:1500,50.0874654,14.4212535)
["tourism"="attraction"];
out 20;
"""

start = time.perf_counter()

try:
    response = httpx.post(
        url,
        data={"data": query},
        timeout=20.0,
    )

    print("Status:", response.status_code)
    print("Czas:", round(time.perf_counter() - start, 2), "s")

    response.raise_for_status()

    data = response.json()
    print("Liczba atrakcji:", len(data.get("elements", [])))

except (httpx.HTTPError, ValueError) as error:
    print("Błąd:", repr(error))
