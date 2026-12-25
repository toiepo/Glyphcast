"""High-diversity 1-stroke human-style vector generators for 3, 8, S, M, W, U, spiral, leaf."""
import math
import numpy as np


def _lerp_poly(ctrl, n_per_seg=10):
    pts = []
    for i in range(len(ctrl) - 1):
        a = np.array(ctrl[i], dtype=np.float64)
        b = np.array(ctrl[i + 1], dtype=np.float64)
        ts = np.linspace(0.0, 1.0, n_per_seg, endpoint=(i == len(ctrl) - 2))
        for t in ts:
            pts.append((1.0 - t) * a + t * b)
    return np.array(pts, dtype=np.float64)


def _round_corners(pts: np.ndarray, passes: int = 1) -> np.ndarray:
    p = pts.copy()
    for _ in range(passes):
        if len(p) < 4:
            break
        q = p.copy()
        q[1:-1] = 0.25 * p[:-2] + 0.5 * p[1:-1] + 0.25 * p[2:]
        p = q
    return p


def gen_digit_3(rng: np.random.Generator) -> np.ndarray:
    r1 = rng.uniform(0.32, 0.65)
    r2 = rng.uniform(0.36, 0.72)
    cy1 = rng.uniform(0.36, 0.58)
    cy2 = -rng.uniform(0.36, 0.60)
    mid_x = rng.uniform(-0.30, 0.12)
    # Sometimes draw a flat/angled top bar like handwritten "3"
    if rng.random() < 0.45:
        top = _lerp_poly([
            [rng.uniform(-0.55, -0.25), cy1 + r1 * 0.7],
            [rng.uniform(0.35, 0.65), cy1 + rng.uniform(0.1, 0.45)],
            [mid_x, rng.uniform(-0.08, 0.10)],
        ], 9)
    else:
        t1 = np.linspace(rng.uniform(0.65, 1.18) * math.pi, -0.45 * math.pi, 20)
        top = np.stack([mid_x + r1 * 0.28 + r1 * np.cos(t1), cy1 + r1 * 0.85 * np.sin(t1)], axis=1)
    t2 = np.linspace(0.45 * math.pi, -rng.uniform(0.68, 1.18) * math.pi, 22)
    bot = np.stack([mid_x + r2 * 0.28 + r2 * np.cos(t2), cy2 + r2 * 0.88 * np.sin(t2)], axis=1)
    pts = np.vstack([top, bot])
    # Optional extended bottom tail
    if rng.random() < 0.40:
        tail_dir = np.array([-rng.uniform(0.25, 0.65), -rng.uniform(0.10, 0.35)])
        tail = _lerp_poly([pts[-1], pts[-1] + tail_dir], 6)
        pts = np.vstack([pts, tail[1:]])
    pts[:, 1] = -pts[:, 1]
    return _round_corners(pts, int(rng.integers(0, 3)))


def gen_digit_8(rng: np.random.Generator) -> np.ndarray:
    t = np.linspace(0.0, 2.0 * math.pi, 48)
    start_shift = rng.uniform(0.0, 2.0 * math.pi)
    t_s = t + start_shift
    w = rng.uniform(0.42, 0.78)
    h = rng.uniform(0.85, 1.15)
    x = np.sin(2.0 * t_s) * w
    y = np.cos(t_s) * h
    y_norm = (y / max(h, 0.1) + 1.0) * 0.5
    # Asymmetric top vs bottom loop
    loop_ratio = rng.uniform(0.68, 1.32)
    x = x * (0.85 + (loop_ratio - 0.85) * y_norm)
    pts = np.stack([x, y], axis=1)
    # Sometimes leave an open gap / sweeping exit tail (very common with mouse/thumb!)
    if rng.random() < 0.55:
        cut = int(rng.integers(2, 10))
        pts = pts[:-cut]
        if rng.random() < 0.55:
            exit_dir = pts[-1] - pts[-2]
            exit_len = np.linalg.norm(exit_dir) + 1e-6
            exit_dir = exit_dir / exit_len
            tail = _lerp_poly([pts[-1], pts[-1] + exit_dir * rng.uniform(0.18, 0.65)], 6)
            pts = np.vstack([pts, tail[1:]])
    return _round_corners(pts, int(rng.integers(0, 2)))


def gen_letter_s(rng: np.random.Generator) -> np.ndarray:
    r_top = rng.uniform(0.40, 0.68)
    r_bot = rng.uniform(0.42, 0.72)
    cx = rng.uniform(-0.14, 0.14)
    t1 = np.linspace(rng.uniform(0.05, 0.42) * math.pi, 1.5 * math.pi, 22)
    top = np.stack([cx + r_top * np.cos(t1), -0.48 - rng.uniform(0.40, 0.56) * np.sin(t1)], axis=1)
    t2 = np.linspace(0.5 * math.pi, -rng.uniform(0.75, 1.18) * math.pi, 22)
    bot = np.stack([cx + r_bot * np.cos(t2), 0.48 - rng.uniform(0.40, 0.56) * np.sin(t2)], axis=1)
    return _round_corners(np.vstack([top, bot]), int(rng.integers(0, 2)))


def gen_letter_m(rng: np.random.Generator) -> np.ndarray:
    w = rng.uniform(0.72, 1.18)
    h_l = rng.uniform(0.62, 1.12)
    h_r = rng.uniform(0.62, 1.12)
    peak_l = -rng.uniform(0.62, 1.12)
    peak_r = -rng.uniform(0.62, 1.12)
    mid_y = rng.uniform(-0.18, 0.65)
    ctrl = [
        [-w * rng.uniform(0.85, 1.12), h_l],
        [-w * rng.uniform(0.55, 1.05), peak_l],
        [rng.uniform(-0.22, 0.22) * w, mid_y],
        [w * rng.uniform(0.55, 1.05), peak_r],
        [w * rng.uniform(0.85, 1.12), h_r],
    ]
    pts = _lerp_poly(ctrl, 11)
    return _round_corners(pts, int(rng.integers(0, 3)))


def gen_letter_w(rng: np.random.Generator) -> np.ndarray:
    pts = gen_letter_m(rng)
    pts[:, 1] = -pts[:, 1]
    return pts


def gen_letter_u(rng: np.random.Generator) -> np.ndarray:
    w = rng.uniform(0.46, 0.90)
    h_l = -rng.uniform(0.60, 1.12)
    h_r = -rng.uniform(0.60, 1.12)
    y_mid = rng.uniform(0.0, 0.40)
    left = _lerp_poly([[-w, h_l], [-w * rng.uniform(0.85, 1.10), y_mid]], 10)
    t = np.linspace(math.pi, 2.0 * math.pi, 22)
    arc = np.stack([w * np.cos(t), y_mid - rng.uniform(0.45, 0.88) * np.sin(t)], axis=1)
    right = _lerp_poly([[w * rng.uniform(0.85, 1.10), y_mid], [w, h_r]], 10)
    return _round_corners(np.vstack([left, arc, right]), int(rng.integers(0, 2)))


def gen_spiral_at(rng: np.random.Generator) -> np.ndarray:
    turns = rng.uniform(1.15, 2.65)
    n = 48
    t = np.linspace(0.0, turns * 2.0 * math.pi, n)
    r = np.linspace(rng.uniform(0.08, 0.22), 1.0, n)
    ell = rng.uniform(0.72, 1.25)
    ang_off = rng.uniform(0.0, 2.0 * math.pi)
    x = r * np.cos(t + ang_off) * ell
    y = r * np.sin(t + ang_off)
    pts = np.stack([x, y], axis=1)
    if rng.random() < 0.5:
        pts[:, 0] = -pts[:, 0]
    return pts


def gen_leaf_clean(rng: np.random.Generator) -> np.ndarray:
    t = np.linspace(0.0, 2.0 * math.pi, 40)
    w = rng.uniform(0.38, 0.65)
    # Pointed teardrop/leaf profile
    x = w * np.sin(t) * (0.75 + 0.35 * np.cos(t * 0.5))
    y = -np.cos(t)
    ang = rng.uniform(0.0, 2.0 * math.pi)
    c, s = math.cos(ang), math.sin(ang)
    pts = np.stack([x * c - y * s, x * s + y * c], axis=1)
    return pts


CHAR_GENERATORS = {
    "digit_3": gen_digit_3,
    "digit_8": gen_digit_8,
    "letter_s": gen_letter_s,
    "letter_m": gen_letter_m,
    "letter_w": gen_letter_w,
    "letter_u": gen_letter_u,
}
