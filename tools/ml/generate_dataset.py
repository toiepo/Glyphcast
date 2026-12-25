"""Build stratified 17-class dataset (.npz) from Quick, Draw! + parametric chars."""
import json
import numpy as np
from pathlib import Path
from download_quickdraw import fetch_category, SHAPE_CATS, JUNK_CATS
from glyph_chars import CHAR_GENERATORS, gen_spiral_at, gen_leaf_clean
from features import extract_features
from augment import augment_stroke, make_truncated_junk, make_random_walk_junk

LABELS = SHAPE_CATS + ["digit_3", "digit_8", "letter_s", "letter_m", "letter_w", "letter_u", "junk"]
DATA_DIR = Path(__file__).parent / "data"
SAMPLES_PER_CLASS = 2000


def _split_indices(n: int, rng: np.random.Generator):
    idx = rng.permutation(n)
    n_train = int(n * 0.70)
    n_val = int(n * 0.15)
    return idx[:n_train], idx[n_train:n_train + n_val], idx[n_train + n_val:]


def _is_open_crescent(pts) -> bool:
    p = np.asarray(pts, dtype=np.float32)
    min_xy = p.min(axis=0)
    max_xy = p.max(axis=0)
    w = float(max_xy[0] - min_xy[0])
    h = float(max_xy[1] - min_xy[1])
    diag = float(np.hypot(w, h)) + 1e-6
    end_d = float(np.hypot(p[-1, 0] - p[0, 0], p[-1, 1] - p[0, 1]))
    # Reject full closed circles mistakenly drawn as moon
    return (end_d / diag) >= 0.30


def _gen_crescent(rng: np.random.Generator) -> np.ndarray:
    ang = rng.uniform(0.0, 2.0 * np.pi)
    span = rng.uniform(1.05 * np.pi, 1.45 * np.pi)
    t = np.linspace(-span * 0.5, span * 0.5, 36)
    r = rng.uniform(0.75, 1.05)
    rx = r * rng.uniform(0.75, 1.15)
    x = rx * np.cos(t)
    y = r * np.sin(t)
    c, s = np.cos(ang), np.sin(ang)
    # Keep mostly C / crescent orientation rotated gently
    if rng.random() < 0.75:
        a = rng.uniform(-0.45, 0.45) + (np.pi if rng.random() < 0.5 else 0.0)
        c, s = np.cos(a), np.sin(a)
    pts = np.stack([x * c - y * s, x * s + y * c], axis=1)
    return augment_stroke(pts, rng, max_rot_deg=14.0)


def main() -> None:
    rng = np.random.default_rng(42)
    DATA_DIR.mkdir(parents=True, exist_ok=True)

    raw_by_label = {}
    for cat in SHAPE_CATS:
        strokes = fetch_category(cat, SAMPLES_PER_CLASS)
        if cat == "moon":
            filtered = [s for s in strokes if _is_open_crescent(s)]
            need = SAMPLES_PER_CLASS - len(filtered)
            print(f"[CLEAN] moon        : kept {len(filtered)}/{len(strokes)} open crescents (fill {max(0, need)} synth)")
            while len(filtered) < SAMPLES_PER_CLASS:
                filtered.append(_gen_crescent(rng))
            strokes = filtered[:SAMPLES_PER_CLASS]
        elif cat == "hurricane":
            # Mix 50% Quick, Draw! hurricane + 50% clean 1.2..2.6-turn @ spirals
            qd_part = strokes[:1000]
            synth_part = [augment_stroke(gen_spiral_at(rng), rng, max_rot_deg=24.0) for _ in range(1000)]
            print(f"[MIX  ] hurricane   : 1000 QD + 1000 clean @ spirals")
            strokes = qd_part + synth_part
        elif cat == "leaf":
            # Keep closed-ish leaves so leaf stops acting as a magnet for W / @ / junk
            clean_leaf = [s for s in strokes if not _is_open_crescent(s)]
            need = SAMPLES_PER_CLASS - len(clean_leaf)
            print(f"[CLEAN] leaf        : kept {len(clean_leaf)}/{len(strokes)} closed leaves (fill {max(0, need)} synth)")
            while len(clean_leaf) < SAMPLES_PER_CLASS:
                clean_leaf.append(augment_stroke(gen_leaf_clean(rng), rng, max_rot_deg=24.0))
            strokes = clean_leaf[:SAMPLES_PER_CLASS]
        if len(strokes) < 200:
            raise RuntimeError(f"Too few 1-stroke samples for {cat}: {len(strokes)}")
        raw_by_label[cat] = strokes

    for cname, gen_fn in CHAR_GENERATORS.items():
        strokes = [augment_stroke(gen_fn(rng), rng, max_rot_deg=24.0) for _ in range(SAMPLES_PER_CLASS)]
        raw_by_label[cname] = strokes
        print(f"[GEN  ] {cname:<12}: {len(strokes)} human-style strokes")

    # Build cleaner junk class: lines + truncated shapes + random walks + chaotic squiggles
    junk_strokes = []
    junk_strokes.extend(fetch_category("line", 800))
    sq_raw = fetch_category("squiggle", 800)
    sq_clean = []
    for s in sq_raw:
        p = np.asarray(s, dtype=np.float32)
        if len(p) >= 18:
            sq_clean.append(s)
    junk_strokes.extend(sq_clean[:400])
    for _ in range(850):
        src_cat = str(rng.choice(SHAPE_CATS))
        src_list = raw_by_label[src_cat]
        src_pt = src_list[int(rng.integers(0, len(src_list)))]
        # Keep only 22%..48% so clearly incomplete strokes are junk
        p = np.asarray(src_pt, dtype=np.float32)
        keep = float(rng.uniform(0.22, 0.48))
        n = max(4, int(len(p) * keep))
        junk_strokes.append(p[:n].copy() if rng.random() < 0.5 else p[-n:].copy())
    for _ in range(550):
        junk_strokes.append(make_random_walk_junk(rng))
    raw_by_label["junk"] = junk_strokes
    print(f"[BUILD] {'junk':<12}: {len(junk_strokes)} negative strokes")

    X_train, y_train = [], []
    X_val, y_val = [], []
    X_test, y_test = [], []
    parity_samples = []

    for label_idx, label in enumerate(LABELS):
        strokes = raw_by_label[label]
        tr, va, te = _split_indices(len(strokes), rng)
        for i in tr:
            X_train.append(extract_features(strokes[i]))
            y_train.append(label_idx)
        for i in va:
            X_val.append(extract_features(strokes[i]))
            y_val.append(label_idx)
        for k, i in enumerate(te):
            pts = strokes[i]
            X_test.append(extract_features(pts))
            y_test.append(label_idx)
            if k < 5:
                parity_samples.append({
                    "label": label,
                    "label_idx": label_idx,
                    "points": [[round(float(p[0]), 3), round(float(p[1]), 3)] for p in pts],
                })

    X_train = np.stack(X_train)
    X_val = np.stack(X_val)
    X_test = np.stack(X_test)
    y_train = np.array(y_train, dtype=np.int64)
    y_val = np.array(y_val, dtype=np.int64)
    y_test = np.array(y_test, dtype=np.int64)

    # Fit Z-score strictly on train split for the 8 geometric features (indices 256..263)
    geom_mean = X_train[:, 256:].mean(axis=0).astype(np.float32)
    geom_std = np.maximum(X_train[:, 256:].std(axis=0), 1e-4).astype(np.float32)
    for arr in (X_train, X_val, X_test):
        arr[:, 256:] = (arr[:, 256:] - geom_mean) / geom_std

    out_npz = DATA_DIR / "dataset.npz"
    np.savez_compressed(
        out_npz,
        X_train=X_train, y_train=y_train,
        X_val=X_val, y_val=y_val,
        X_test=X_test, y_test=y_test,
        geom_mean=geom_mean, geom_std=geom_std,
        labels=np.array(LABELS),
    )
    (DATA_DIR / "parity_raw.json").write_text(json.dumps(parity_samples), encoding="utf-8")
    print(f"[DONE ] Saved {out_npz} | train={len(y_train)} val={len(y_val)} test={len(y_test)} | parity={len(parity_samples)}")


if __name__ == "__main__":
    main()
