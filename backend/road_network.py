import httpx
from functools import lru_cache

OVERPASS_URL = "https://overpass-api.de/api/interpreter"


@lru_cache(maxsize=16)
def fetch_road_network(
    latitude: float,
    longitude: float,
    radius: int = 1500,
) -> dict:

    if not -90 <= latitude <= 90:
        raise ValueError("Niepoprawna szerokość geograficzna.")

    if not -180 <= longitude <= 180:
        raise ValueError("Niepoprawna długość geograficzna.")

    if not 100 <= radius <= 3000:
        raise ValueError("Promień musi wynosić od 100 do 3000 m.")

    query = f"""
    [out:json][timeout:60];

    way
      ["highway"~"^(residential|living_street|pedestrian|footway|path|steps|service|tertiary|secondary|primary|unclassified|track)$"]
      (around:{radius},{latitude},{longitude});

    (._;>;);

    out body;
    """

    response = httpx.post(
        OVERPASS_URL,
        data={"data": query},
        timeout=90.0,
        headers={
            "User-Agent": "TravelPlanner/1.0"
        },
    )

    response.raise_for_status()

    data = response.json()

    if data.get("remark"):
        raise RuntimeError("Overpass zwrócił niepełne dane.")

    nodes = []
    ways = []

    for element in data.get("elements", []):

        if element["type"] == "node":
            nodes.append({
                "id": str(element["id"]),
                "latitude": element["lat"],
                "longitude": element["lon"],
            })

        elif element["type"] == "way":
            ways.append({
                "id": str(element["id"]),
                "nodes": [
                    str(node_id)
                    for node_id in element.get("nodes", [])
                ],
                "tags": element.get("tags", {}),
            })

    return {
        "latitude": latitude,
        "longitude": longitude,
        "radius": radius,
        "node_count": len(nodes),
        "way_count": len(ways),
        "nodes": nodes,
        "ways": ways,
    }