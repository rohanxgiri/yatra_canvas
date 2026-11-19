"""Build the reviewed Discover packs with the DataFactory exporters."""
import argparse
import json
import re
import shutil
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

from sync_city_pack import sync


ROOT = Path(__file__).resolve().parents[1]
REVIEW = Path(__file__).with_name("discover_city_pack_review.json")
VERSION = "v3-discover-20261118"
SUPPORTED = {
    "arts_culture", "cafe", "entertainment", "food", "heritage", "hotel",
    "museum", "nature", "park", "religious", "shopping", "transport", "viewpoint",
}
NON_VISITOR = re.compile(
    r"\b(school|college|university|institute|hospital|clinic|pharmacy|"
    r"police|bank|atm|government office|cemetery|housing society)\b", re.I
)


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def keep_place(row, city):
    category = row["classification"]["category"]
    if category not in SUPPORTED or row["name"].casefold() == city["name"].casefold():
        return False
    if NON_VISITOR.search(row["name"]):
        return False
    # General directory records dominated the older snapshots. Use OSM-backed
    # commercial entries and explicit review for exceptions.
    if category in {"cafe", "food", "hotel", "shopping"}:
        return any(source["source"] == "openstreetmap" for source in row["sources"])
    return True


def apply_review(place, review, reviewed_at):
    sources = review["sources"]
    updates = {}
    if "name" in review:
        updates.update(name=review["name"], name_en=review["name"])
    if "description" in review:
        updates["description"] = review["description"]
    if "aliases" in review:
        updates["alternate_names"] = list(dict.fromkeys([
            *place.get("alternate_names", []), *review["aliases"]
        ]))
    if "category" in review:
        updates["classification"] = {
            "category": review["category"],
            "subcategory": review.get("subcategory"),
        }
    if "coordinates" in review:
        latitude, longitude = review["coordinates"]
        updates["location"] = {
            **place["location"], "latitude": latitude, "longitude": longitude,
        }
    if "address" in review:
        updates["location"] = {
            **updates.get("location", place["location"]), "address": review["address"],
        }
    if "website" in review:
        updates["contact"] = {**place["contact"], "website": review["website"]}
    if "hours" in review:
        schedule = review["hours"]
        updates["opening_hours"] = {
            "raw": schedule, "normalized": schedule, "verified": schedule is not None,
            "source": sources[0], "retrieved_at": reviewed_at,
            "confidence": 1 if schedule else 0,
        }
    if "osm_id" in review:
        updates["external_ids"] = {**place["external_ids"], "osm_id": review["osm_id"]}
    if review.get("highlight"):
        updates.update(tier="core_destination", travel_relevance_score=1.0)
    place.update(updates)
    place["sources"].extend(
        {"source": "discover_field_review", "url": url, "retrieved_at": reviewed_at}
        for url in sources
    )
    return [
        {"place_id": place["id"], "field": field, "value": value,
         "sources": sources, "retrieved_at": reviewed_at}
        for field, value in updates.items()
    ]


def record_photo_review(row, photo, source, assurance, reviewed_at):
    from datafactory.pipeline.media_assurance import local_asset, media_signature
    from datafactory.pipeline.test_media import identity_hash
    from datafactory.utils.hashing import compute_sha256

    image = row["images"]["primary"]
    for key in ("source_page", "author", "license"):
        if not image or image.get(key) != photo[key]:
            raise ValueError(f"Reviewed photo metadata changed for {row['id']}")
    for key in ("local_path", "thumbnail_path"):
        path = local_asset(source, image.get(key))
        if path is None or compute_sha256(path) != photo["checks"][key]:
            raise ValueError(f"Reviewed photo bytes changed for {row['id']}")
    image["attribution"] = (
        f"{image['author']} / Wikimedia Commons / {image['license']} "
        "(resized and converted to WebP)"
    )
    assurance.setdefault(row["id"], {})["media"] = {
        "verified": True,
        "identity_hash": identity_hash(row),
        "verification_hash": media_signature(source, image),
        "source_page": image["source_page"],
        "reviewed_at": reviewed_at,
    }


def stage_city(factory, settings, city_id, review, reviewed_at):
    from datafactory.app_pack import export_app_pack
    from datafactory.models.place import Place
    from datafactory.pipeline.offline_export import export_offline
    from datafactory.pipeline.test_media import select_display_media
    from datafactory.research.export import read_assurance, snapshot
    from datafactory.utils.atomic import atomic_json

    source = factory / "releases" / "india" / review["source"]
    original = snapshot(source)
    if any(original.get(name) != digest for name, digest in review["checks"].items()):
        raise ValueError(f"Reviewed source changed for {city_id}")
    city = read_json(source / "city.json")
    source_rows = read_json(source / "places.json")
    rows = {row["id"]: row for row in source_rows}
    if len(rows) != len(source_rows):
        raise ValueError(f"Duplicate source IDs for {city_id}")
    if not (set(review["exclude"]) | set(review["update"])) <= rows.keys():
        raise ValueError(f"Reviewed source IDs missing for {city_id}")

    public_name = review.get("name", city["name"])
    if public_name != city["name"] or city["id"] != city_id:
        city["alternate_names"] = list(dict.fromkeys([
            city["name"], *city["alternate_names"],
        ]))
    city.update(review.get("metadata", {}), id=city_id, name=public_name)
    city_ref = {key: city[key] for key in ("id", "name", "state", "country")}
    assurance = read_assurance(source)
    provenance_path = source / "field_provenance.json"
    provenance = read_json(provenance_path) if provenance_path.is_file() else []
    retained = []
    for place_id, row in rows.items():
        changes = review["update"].get(place_id)
        if place_id in review["exclude"] or not (changes or keep_place(row, city)):
            continue
        row["city"] = city_ref
        if changes:
            provenance.extend(apply_review(row, changes, reviewed_at))
            if "photo" in changes:
                row = Place.model_validate(row).model_dump()
                record_photo_review(row, changes["photo"], source, assurance, reviewed_at)
        media = select_display_media(row, assurance, {}, source)
        if changes and "photo" in changes and not media:
            raise ValueError(f"Reviewed photo did not pass export checks for {place_id}")
        row["images"] = {
            "primary": media["image"] if media and media["media_class"] == "VERIFIED_REAL" else None,
            "gallery": [],
        }
        retained.append(row)
    for place_id, changes in review["add"].items():
        if place_id in rows:
            raise ValueError(f"New ID already exists: {place_id}")
        row = {
            "id": place_id, "city": city_ref, "location": {}, "contact": {},
            "images": {}, "quality": {}, "external_ids": {}, "opening_hours": {},
            "planning": {}, "sources": [], "generated_at": reviewed_at,
        }
        provenance.extend(apply_review(row, changes, reviewed_at))
        retained.append(row)

    # The repair exporter copies immutable source files and validates the new
    # release. Its city metadata comes from this isolated copy.
    staged_source = settings.project_root / "sources" / city_id / source.name
    shutil.copytree(source, staged_source)
    atomic_json(staged_source / "city.json", city)
    release = settings.releases_dir / "india" / source.parents[1].name / city_id / VERSION
    export_offline(staged_source, release, retained, source, {
        "assurance": assurance, "field_provenance": provenance,
        "ai_usage": {"paid_calls": 0, "provider_calls": 0}, "fallback_strategy": "app",
    })
    if original != snapshot(source):
        raise ValueError(f"Source changed during export for {city_id}")
    result = export_app_pack(public_name, version=VERSION, settings=settings)
    for place_id, changes in review["update"].items():
        if "photo" in changes and f"media/{place_id}/primary.webp" not in result["checksums"]:
            raise ValueError(f"Reviewed photo missing from app assets for {place_id}")
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--factory", type=Path, default=ROOT.parent / "YatraCanvas-DataFactory")
    parser.add_argument("--apply", action="store_true", help="Sync the validated packs into Flutter")
    args = parser.parse_args()
    factory = args.factory.resolve()
    sys.path.insert(0, str(factory))
    from datafactory.config.settings import Settings

    work_root = ROOT / "tmp"
    work_root.mkdir(exist_ok=True)
    review = read_json(REVIEW)
    with TemporaryDirectory(dir=work_root) as work:
        settings = Settings(project_root=Path(work))
        results = [
            stage_city(factory, settings, city_id, entry, review["reviewed_at"])
            for city_id, entry in review["destinations"].items()
        ]
        for result in results:
            if args.apply:
                sync(result["name"], work, version=VERSION)
            else:
                print(result["name"], result["place_count"], result["media_count"])


if __name__ == "__main__":
    main()
