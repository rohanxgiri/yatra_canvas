"""Versioned packages of OpenStreetMap data for offline rendering."""

import json
from pathlib import Path

from fastapi import APIRouter, HTTPException
from fastapi.responses import FileResponse

router = APIRouter(prefix="/offline-maps", tags=["offline-maps"])
REGIONS = Path(__file__).resolve().parents[2] / "map_regions"


@router.get("")
def offline_map_catalog() -> dict:
    return json.loads((REGIONS / "index.json").read_text(encoding="utf-8"))


@router.get("/{city_id}/{version}")
def download_offline_map(city_id: str, version: str) -> FileResponse:
    region = offline_map_catalog().get(city_id)
    if region is None or region["version"] != version:
        raise HTTPException(status_code=404, detail="Offline map version unavailable.")
    path = REGIONS / region["file"]
    if not path.is_file():
        raise HTTPException(status_code=404, detail="Offline map package unavailable.")
    return FileResponse(
        path, media_type="application/json",
        headers={"Cache-Control": "public, max-age=604800, immutable"},
    )
