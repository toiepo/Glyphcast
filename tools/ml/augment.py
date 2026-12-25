"""Stroke augmentation and synthetic hard-negative junk generator."""
import math
import numpy as np


def augment_stroke(pts: np.ndarray, rng: np.random.Generator, max_rot_deg: float = 18.0) -> np.ndarray:
    p = np.asarray(pts, dtype=np.float64).copy()
    center = p.mean(axis=0)
    p -= center
    ang = math.radians(float(rng.uniform(-max_rot_deg, max_rot_deg)))
    c, s = math.cos(ang), math.sin(ang)
    rot = np.array([[c, -s], [s, c]], dtype=np.float64)
    p = p @ rot.T

    sx = rng.uniform(0.76, 1.32)
    sy = rng.uniform(0.76, 1.32)
    sh = rng.uniform(-0.28, 0.28)
    p[:, 0] = p[:, 0] * sx + p[:, 1] * sh
    p[:, 1] = p[:, 1] * sy

    # Gentle hand wobble (low-freq wave + tiny Gaussian)
    span = max(float(np.ptp(p[:, 0])), float(np.ptp(p[:, 1])), 1e-4)
    t = np.linspace(0.0, 1.0, len(p))
    phase = rng.uniform(0.0, 2.0 * math.pi)
    freq = rng.uniform(1.0, 3.5)
    amp = span * rng.uniform(0.0, 0.04)
    p[:, 0] += amp * np.sin(2.0 * math.pi * freq * t + phase)
    p[:, 1] += amp * np.cos(2.0 * math.pi * freq * t + phase)
    p += rng.normal(0.0, span * 0.018, size=p.shape)

    if rng.random() < 0.5:
        p = p[::-1].copy()
    return p.astype(np.float32)


def make_truncated_junk(pts: np.ndarray, rng: np.random.Generator) -> np.ndarray:
    p = np.asarray(pts, dtype=np.float32)
    keep = rng.uniform(0.30, 0.55)
    n = max(4, int(len(p) * keep))
    if rng.random() < 0.5:
        return p[:n].copy()
    return p[-n:].copy()


def make_random_walk_junk(rng: np.random.Generator) -> np.ndarray:
    n = int(rng.integers(14, 42))
    steps = rng.normal(0.0, 1.0, size=(n, 2))
    bias = rng.uniform(-0.8, 0.8, size=(1, 2))
    pts = np.cumsum(steps + bias, axis=0)
    return pts.astype(np.float32)
