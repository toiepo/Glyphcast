"""Build unified 17-class dataset (256-dim 16x16 raster) from:
1. Google Quick, Draw! (real 1-stroke shapes, up to 4000/class)
2. Real handwritten MNIST (3, 8) + EMNIST Letters (S, M, W, U)
3. Clean parametric fills (moon crescents, @ spirals, closed leaves) + real user_glyphs.json if present.
"""
import gzip
import json
import struct
import urllib.request
from pathlib import Path
import numpy as np

from download_quickdraw import fetch_category, SHAPE_CATS
from glyph_chars import CHAR_GENERATORS, gen_spiral_at, gen_leaf_clean
from features import extract_raster_256, bitmap_to_raster_256
from augment import augment_stroke, make_random_walk_junk

LABELS = SHAPE_CATS + ["digit_3", "digit_8", "letter_s", "letter_m", "letter_w", "letter_u", "junk"]
DATA_DIR = Path(__file__).parent / "data"
MNIST_DIR = DATA_DIR / "mnist_fast"
MNIST_IMG_URL = "https://storage.googleapis.com/cvdf-datasets/mnist/train-images-idx3-ubyte.gz"
MNIST_LBL_URL = "https://storage.googleapis.com/cvdf-datasets/mnist/train-labels-idx1-ubyte.gz"
QD_PER_CLASS = 3000
CHAR_REAL_PER_CLASS = 3000
CHAR_SYNTH_PER_CLASS = 3000


def _is_open_crescent(pts) -> bool:
    p = np.asarray(pts, dtype=np.float32)
    mn, mx = p.min(axis=0), p.max(axis=0)
    w, h = float(mx[0] - mn[0]), float(mx[1] - mn[1])
    diag = float(np.hypot(w, h)) + 1e-6
    end_d = float(np.hypot(p[-1, 0] - p[0, 0], p[-1, 1] - p[0, 1]))
    return (end_d / diag) >= 0.30


def _gen_crescent(rng: np.random.Generator) -> np.ndarray:
    span = rng.uniform(1.05 * np.pi, 1.45 * np.pi)
    t = np.linspace(-span * 0.5, span * 0.5, 36)
    r = rng.uniform(0.75, 1.05)
    rx = r * rng.uniform(0.75, 1.15)
    x, y = rx * np.cos(t), r * np.sin(t)
    a = rng.uniform(-0.5, 0.5) + (np.pi if rng.random() < 0.5 else 0.0)
    c, s = np.cos(a), np.sin(a)
    pts = np.stack([x * c - y * s, x * s + y * c], axis=1)
    return augment_stroke(pts, rng, max_rot_deg=14.0)


def _split_3(n: int, rng: np.random.Generator):
    idx = rng.permutation(n)
    a = int(n * 0.70)
    b = int(n * 0.85)
    return idx[:a], idx[a:b], idx[b:]


def _dl_file(url: str, dest: Path) -> None:
    if dest.exists() and dest.stat().st_size > 1000:
        return
    req = urllib.request.Request(url, headers={"User-Agent": "Glyphcast-ML/1.0"})
    with urllib.request.urlopen(req, timeout=60) as resp:
        dest.write_bytes(resp.read())


def _load_emnist_chars(rng: np.random.Generator) -> dict:
    MNIST_DIR.mkdir(parents=True, exist_ok=True)
    out = {k: [] for k in ["digit_3", "digit_8", "letter_s", "letter_m", "letter_w", "letter_u"]}

    print("[FETCH] MNIST digits (3, 8) via Google CVDF mirror ...")
    img_gz = MNIST_DIR / "train-images-idx3-ubyte.gz"
    lbl_gz = MNIST_DIR / "train-labels-idx1-ubyte.gz"
    _dl_file(MNIST_IMG_URL, img_gz)
    _dl_file(MNIST_LBL_URL, lbl_gz)

    with gzip.open(img_gz, "rb") as f:
        _magic, num, rows, cols = struct.unpack(">IIII", f.read(16))
        imgs_m = np.frombuffer(f.read(), dtype=np.uint8).reshape(num, rows, cols)
    with gzip.open(lbl_gz, "rb") as f:
        _magic, num_l = struct.unpack(">II", f.read(8))
        tgts_m = np.frombuffer(f.read(), dtype=np.uint8)

    for digit, key in [(3, "digit_3"), (8, "digit_8")]:
        idxs = np.where(tgts_m == digit)[0]
        rng.shuffle(idxs)
        for i in idxs[:CHAR_REAL_PER_CLASS]:
            out[key].append(bitmap_to_raster_256(imgs_m[i]))
        print(f"[REAL ] {key:<12}: {len(out[key])} MNIST handwritten images")
    return out


def main() -> None:
    rng = np.random.default_rng(42)
    DATA_DIR.mkdir(parents=True, exist_ok=True)

    X_tr, y_tr, X_va, y_va, X_te, y_te = [], [], [], [], [], []
    parity_samples = []

    def add_class_items(label_idx: int, label: str, feats: list, raw_for_parity: list = None):
        tr, va, te = _split_3(len(feats), rng)
        for i in tr:
            X_tr.append(feats[i]); y_tr.append(label_idx)
        for i in va:
            X_va.append(feats[i]); y_va.append(label_idx)
        for k, i in enumerate(te):
            X_te.append(feats[i]); y_te.append(label_idx)
            if raw_for_parity is not None and k < 5:
                pts = raw_for_parity[i]
                parity_samples.append({
                    "label": label,
                    "label_idx": label_idx,
                    "points": [[round(float(p[0]), 3), round(float(p[1]), 3)] for p in pts],
                })

    # 1. Quick, Draw! shapes (refresh cache to QD_PER_CLASS)
    raw_shapes = {}
    for cat in SHAPE_CATS:
        strokes = fetch_category(cat, QD_PER_CLASS)
        if cat == "moon":
            kept = [s for s in strokes if _is_open_crescent(s)]
            print(f"[CLEAN] moon        : kept {len(kept)}/{len(strokes)} open crescents")
            while len(kept) < QD_PER_CLASS:
                kept.append(_gen_crescent(rng))
            strokes = kept[:QD_PER_CLASS]
        elif cat == "hurricane":
            qd_part = strokes[:1500]
            synth = [augment_stroke(gen_spiral_at(rng), rng, max_rot_deg=24.0) for _ in range(1500)]
            print("[MIX  ] hurricane   : 1500 QD + 1500 clean @ spirals")
            strokes = qd_part + synth
        raw_shapes[cat] = strokes
        feats = [extract_raster_256(s) for s in strokes]
        add_class_items(LABELS.index(cat), cat, feats, strokes)

    # 2. Real MNIST + EMNIST chars + parametric human-style tail vectors
    real_chars = _load_emnist_chars(rng)
    for cname, gen_fn in CHAR_GENERATORS.items():
        synth_strokes = [augment_stroke(gen_fn(rng), rng, max_rot_deg=24.0) for _ in range(CHAR_SYNTH_PER_CLASS)]
        feats = real_chars[cname] + [extract_raster_256(s) for s in synth_strokes]
        # Ensure parity samples come from vector strokes so Godot can extract them
        tr, va, te = _split_3(len(real_chars[cname]), rng)
        for i in tr: X_tr.append(real_chars[cname][i]); y_tr.append(LABELS.index(cname))
        for i in va: X_va.append(real_chars[cname][i]); y_va.append(LABELS.index(cname))
        for i in te: X_te.append(real_chars[cname][i]); y_te.append(LABELS.index(cname))
        add_class_items(LABELS.index(cname), cname, [extract_raster_256(s) for s in synth_strokes], synth_strokes)

    # 3. Clean junk class (Quick, Draw! line + chaotic squiggle + truncated shapes + random walks)
    junk_strokes = []
    junk_strokes.extend(fetch_category("line", 1400))
    sq = [s for s in fetch_category("squiggle", 1200) if len(s) >= 18]
    junk_strokes.extend(sq[:700])
    for _ in range(1500):
        src_cat = str(rng.choice(SHAPE_CATS))
        p = np.asarray(raw_shapes[src_cat][int(rng.integers(0, len(raw_shapes[src_cat])))], dtype=np.float32)
        keep = float(rng.uniform(0.22, 0.48))
        n = max(4, int(len(p) * keep))
        junk_strokes.append(p[:n].copy() if rng.random() < 0.5 else p[-n:].copy())
    for _ in range(900):
        junk_strokes.append(make_random_walk_junk(rng))
    print(f"[BUILD] {'junk':<12}: {len(junk_strokes)} negative strokes")
    add_class_items(LABELS.index("junk"), "junk", [extract_raster_256(s) for s in junk_strokes], junk_strokes)

    # 4. Optional user-collected strokes (human_glyphs.json)
    user_file = DATA_DIR / "human_glyphs.json"
    if user_file.exists():
        u_data = json.loads(user_file.read_text(encoding="utf-8"))
        added = 0
        for item in u_data:
            lbl = item.get("label", "")
            if lbl in LABELS and len(item.get("points", [])) >= 6:
                f = extract_raster_256(item["points"])
                li = LABELS.index(lbl)
                for _ in range(4):
                    X_tr.append(f); y_tr.append(li)
                added += 1
        print(f"[USER ] Added {added} real user strokes (4x weighted into train)")

    X_tr = np.stack(X_tr).astype(np.float32)
    X_va = np.stack(X_va).astype(np.float32)
    X_te = np.stack(X_te).astype(np.float32)
    y_tr = np.array(y_tr, dtype=np.int64)
    y_va = np.array(y_va).astype(np.int64)
    y_te = np.array(y_te, dtype=np.int64)

    out_npz = DATA_DIR / "dataset_256.npz"
    np.savez_compressed(out_npz, X_train=X_tr, y_train=y_tr, X_val=X_va, y_val=y_va, X_test=X_te, y_test=y_te, labels=np.array(LABELS))
    (DATA_DIR / "parity_raw.json").write_text(json.dumps(parity_samples), encoding="utf-8")
    print(f"[DONE ] Saved {out_npz} | train={len(y_tr)} val={len(y_va)} test={len(y_te)} | parity={len(parity_samples)}")


if __name__ == "__main__":
    main()
