"""Project an existing OSM 0.6 XML extract into a compact city street map."""

import argparse
import hashlib
import json
import xml.etree.ElementTree as ET
from pathlib import Path

MAJOR = {"motorway", "trunk", "primary", "secondary", "tertiary"}
LOCAL = {"unclassified", "residential", "living_street", "pedestrian"}
WATER = {"river", "canal", "stream"}


def package(source: Path, city: str, version: str, bounds: list[float]) -> dict:
    points = {}
    lines = {"major": [], "local": [], "water": []}
    south, west, north, east = bounds
    for _, item in ET.iterparse(source, events=("end",)):
        if item.tag == "node":
            lat = float(item.attrib["lat"])
            lon = float(item.attrib["lon"])
            if south <= lat <= north and west <= lon <= east:
                points[item.attrib["id"]] = [round(lat, 5), round(lon, 5)]
            item.clear()
        elif item.tag == "way":
            tags = {tag.attrib["k"]: tag.attrib["v"] for tag in item.findall("tag")}
            road = tags.get("highway", "")
            kind = (
                "major" if road.removesuffix("_link") in MAJOR else
                "local" if road in LOCAL else
                "water" if tags.get("waterway") in WATER else None
            )
            if kind:
                line = []
                for node in item.findall("nd"):
                    point = points.get(node.attrib["ref"])
                    if point is None:
                        if len(line) >= 2:
                            lines[kind].append(line)
                        line = []
                    elif not line or line[-1] != point:
                        line.append(point)
                if len(line) >= 2:
                    lines[kind].append(line)
            item.clear()
    if not lines["major"] or not lines["local"]:
        raise ValueError("The extract has insufficient road coverage")
    return {"schema": 1, "city_id": city, "version": version, "lines": lines}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("city")
    parser.add_argument("version")
    parser.add_argument("--bounds", nargs=4, required=True, type=float, metavar=("S", "W", "N", "E"))
    parser.add_argument("--directory", type=Path, default=Path("backend/map_regions"))
    parser.add_argument("--initial", action="store_true")
    args = parser.parse_args()
    if not args.city.replace("_", "").isalnum() or not args.version.replace("-", "").isalnum():
        parser.error("Invalid city or version")
    payload = package(args.source, args.city, args.version, args.bounds)
    data = json.dumps(payload, separators=(",", ":")).encode()
    if len(data) > 5_000_000:
        parser.error("Package exceeds the client size limit")
    args.directory.mkdir(parents=True, exist_ok=True)
    index_path = args.directory / "index.json"
    index = json.loads(index_path.read_text()) if index_path.exists() else {}
    filename = f"{args.city}-{args.version}.json"
    (args.directory / filename).write_bytes(data)
    south, west, north, east = args.bounds
    index[args.city] = {
        "version": args.version,
        "bytes": len(data),
        "sha256": hashlib.sha256(data).hexdigest(),
        "file": filename,
        "bounds": args.bounds,
        "initial": args.initial,
        "source": f"https://api.openstreetmap.org/api/0.6/map?bbox={west},{south},{east},{north}",
        "license": "ODbL-1.0",
    }
    index_path.write_text(json.dumps(index, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    print(f"{args.city}: {len(data):,} bytes, {sum(map(len, payload['lines'].values())):,} lines")


if __name__ == "__main__":
    main()
