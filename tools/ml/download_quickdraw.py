"""Download streaming 1-stroke simplified samples from Google Quick, Draw!"""
import json
import os
import urllib.request
from pathlib import Path

BASE_URL = "https://storage.googleapis.com/quickdraw_dataset/full/simplified/{}.ndjson"
SHAPE_CATS = [
    "circle", "triangle", "square", "diamond", "moon",
    "lightning", "hurricane", "boomerang", "star",
]
JUNK_CATS = ["line", "squiggle"]
DEFAULT_LIMIT = 2000
MAX_SCAN_LINES = 80000
RAW_DIR = Path(__file__).parent / "data" / "raw"


def _stroke_to_points(stroke):
    xs, ys = stroke[0], stroke[1]
    return [[float(x), float(y)] for x, y in zip(xs, ys)]


def fetch_category(cat: str, limit: int = DEFAULT_LIMIT) -> list:
    RAW_DIR.mkdir(parents=True, exist_ok=True)
    cache_file = RAW_DIR / f"{cat}.json"
    if cache_file.exists():
        data = json.loads(cache_file.read_text(encoding="utf-8"))
        if len(data) >= min(limit, 500):
            print(f"[CACHE] {cat:<12}: {len(data)} strokes")
            return data[:limit]

    url = BASE_URL.format(cat)
    samples = []
    scanned = 0
    print(f"[FETCH] {cat:<12} from {url} ...")
    req = urllib.request.Request(url, headers={"User-Agent": "Glyphcast-ML/1.0"})
    with urllib.request.urlopen(req, timeout=45) as resp:
        for raw_line in resp:
            scanned += 1
            if scanned > MAX_SCAN_LINES:
                break
            try:
                obj = json.loads(raw_line.decode("utf-8"))
            except json.JSONDecodeError:
                continue
            if not obj.get("recognized", False):
                continue
            drawing = obj.get("drawing", [])
            if len(drawing) != 1:
                continue
            pts = _stroke_to_points(drawing[0])
            if len(pts) < 6 or len(pts) > 256:
                continue
            samples.append(pts)
            if len(samples) >= limit:
                break

    cache_file.write_text(json.dumps(samples), encoding="utf-8")
    print(f"[SAVED] {cat:<12}: {len(samples)} 1-stroke samples (scanned {scanned})")
    return samples


def main() -> None:
    for cat in SHAPE_CATS + JUNK_CATS:
        fetch_category(cat, DEFAULT_LIMIT)


if __name__ == "__main__":
    main()
