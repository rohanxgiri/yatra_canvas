import hashlib

from fastapi import FastAPI
from fastapi.testclient import TestClient

from app.routers.offline_maps import router as maps_router
from app.routers.route_geometry import (
    get_route_geometry_provider,
    get_route_geometry_service,
    local_route_router,
)
from app.services.route_geometry_service import RouteGeometryData, RouteGeometryService


def test_map_catalog_download_checksums_and_unknown_versions():
    app = FastAPI()
    app.include_router(maps_router)
    with TestClient(app) as client:
        catalog = client.get("/offline-maps").json()
        assert set(catalog) == {"goa", "jaipur", "manali", "rishikesh", "udaipur", "varanasi"}
        for city, entry in catalog.items():
            result = client.get(f"/offline-maps/{city}/{entry['version']}")
            assert result.status_code == 200
            assert len(result.content) == entry["bytes"]
            assert hashlib.sha256(result.content).hexdigest() == entry["sha256"]
        assert client.get("/offline-maps/jaipur/outdated").status_code == 404


def test_local_road_geometry_reuses_provider_and_validates_scope():
    class Provider:
        calls = 0

        async def get_route_geometry(self, points):
            self.calls += 1
            return RouteGeometryData(
                [[points[0].latitude, points[0].longitude], [26.915, 75.823],
                 [points[1].latitude, points[1].longitude]],
                distance_meters=1850, duration_seconds=340,
            )

    app = FastAPI()
    app.include_router(local_route_router)
    provider = Provider()
    service = RouteGeometryService()
    app.dependency_overrides[get_route_geometry_service] = lambda: service
    app.dependency_overrides[get_route_geometry_provider] = lambda: provider
    points = [{"latitude": 26.91, "longitude": 75.82}, {"latitude": 26.92, "longitude": 75.83}]
    with TestClient(app) as client:
        result = client.post("/routes/geometry", json={"points": points})
        assert result.status_code == 200
        assert len(result.json()["coordinates"]) == 3
        assert result.json()["duration_seconds"] == 340
        assert client.post("/routes/geometry", json={"points": points}).json() == result.json()
        assert provider.calls == 1
        assert client.post("/routes/geometry", json={"points": points[:1]}).status_code == 422
        assert client.post("/routes/geometry", json={"points": [points[0], {"latitude": 28.5, "longitude": 75.83}]}).status_code == 422
        assert provider.calls == 1
