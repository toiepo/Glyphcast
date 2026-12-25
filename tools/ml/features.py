"""Unified 16x16 (256-dim) raster feature extractor for both vector strokes & EMNIST/MNIST bitmaps."""
import math
import numpy as np
from scipy.ndimage import gaussian_filter

GRID_SIZE = 16
MARGIN = 0.12
SIGMA = 0.85
EPS = 1e-6
RESAMPLE_N = 48


def resample_points(pts: np.ndarray, n: int = RESAMPLE_N) -> np.ndarray:
    if len(pts) <= 1:
        return np.repeat(pts[:1], n, axis=0) if len(pts) == 1 else np.zeros((n, 2), dtype=np.float32)
    diffs = pts[1:] - pts[:-1]
    seg_lens = np.sqrt(np.sum(diffs * diffs, axis=1))
    total = float(np.sum(seg_lens))
    if total < EPS:
        return np.repeat(pts[:1], n, axis=0).astype(np.float32)
    cum = np.concatenate([[0.0], np.cumsum(seg_lens)])
    targets = np.linspace(0.0, total, n)
    out = np.zeros((n, 2), dtype=np.float32)
    j = 0
    for i, target in enumerate(targets):
        while j < len(seg_lens) - 1 and cum[j + 1] < target:
            j += 1
        d = seg_lens[j]
        t = 0.0 if d < EPS else (target - cum[j]) / d
        out[i] = pts[j] + (pts[j + 1] - pts[j]) * t
    return out


def _point_to_seg_dist2(px, py, ax, ay, bx, by) -> float:
    vx = bx - ax
    vy = by - ay
    l2 = vx * vx + vy * vy
    if l2 < EPS:
        dx = px - ax
        dy = py - ay
        return dx * dx + dy * dy
    t = ((px - ax) * vx + (py - ay) * vy) / l2
    if t < 0.0:
        t = 0.0
    elif t > 1.0:
        t = 1.0
    dx = px - (ax + t * vx)
    dy = py - (ay + t * vy)
    return dx * dx + dy * dy


def extract_raster_256(raw_pts) -> np.ndarray:
    """Rasterize vector stroke to 16x16 soft-brush float32 vector (256,)."""
    pts = np.asarray(raw_pts, dtype=np.float32)
    if pts.ndim != 2 or len(pts) < 2:
        return np.zeros(256, dtype=np.float32)

    pts = resample_points(pts, RESAMPLE_N)
    min_xy = pts.min(axis=0)
    max_xy = pts.max(axis=0)
    w = float(max_xy[0] - min_xy[0])
    h = float(max_xy[1] - min_xy[1])
    max_dim = max(w, h, EPS)

    usable = 1.0 - 2.0 * MARGIN
    ox = (max_dim - w) * 0.5
    oy = (max_dim - h) * 0.5
    norm = np.empty_like(pts)
    norm[:, 0] = MARGIN + ((pts[:, 0] - min_xy[0] + ox) / max_dim) * usable
    norm[:, 1] = MARGIN + ((pts[:, 1] - min_xy[1] + oy) / max_dim) * usable

    grid = np.zeros(GRID_SIZE * GRID_SIZE, dtype=np.float32)
    inv_2sig2 = 1.0 / (2.0 * SIGMA * SIGMA)
    gpts = norm * float(GRID_SIZE - 1)
    for k in range(RESAMPLE_N - 1):
        ax, ay = float(gpts[k, 0]), float(gpts[k, 1])
        bx, by = float(gpts[k + 1, 0]), float(gpts[k + 1, 1])
        x0 = max(0, int(math.floor(min(ax, bx) - 2.0)))
        x1 = min(GRID_SIZE - 1, int(math.ceil(max(ax, bx) + 2.0)))
        y0 = max(0, int(math.floor(min(ay, by) - 2.0)))
        y1 = min(GRID_SIZE - 1, int(math.ceil(max(ay, by) + 2.0)))
        for gy in range(y0, y1 + 1):
            row_off = gy * GRID_SIZE
            for gx in range(x0, x1 + 1):
                d2 = _point_to_seg_dist2(float(gx), float(gy), ax, ay, bx, by)
                v = math.exp(-d2 * inv_2sig2)
                if v > grid[row_off + gx]:
                    grid[row_off + gx] = v
    return grid


def bitmap_to_raster_256(img_2d: np.ndarray) -> np.ndarray:
    """Crop MNIST/EMNIST 28x28 bitmap to bbox, center with 12% margin, soft-resize to 16x16."""
    arr = np.asarray(img_2d, dtype=np.float32)
    if arr.max() > 1.0:
        arr = arr / 255.0
    ys, xs = np.where(arr > 0.12)
    if len(xs) < 2:
        return np.zeros(256, dtype=np.float32)

    y0, y1 = int(ys.min()), int(ys.max())
    x0, x1 = int(xs.min()), int(xs.max())
    crop = arr[y0:y1 + 1, x0:x1 + 1]
    ch, cw = crop.shape
    max_dim = max(ch, cw, 1)

    # Place centered into square canvas with 12% margin
    pad = int(round(max_dim * MARGIN / (1.0 - 2.0 * MARGIN)))
    side = max_dim + 2 * pad
    canvas = np.zeros((side, side), dtype=np.float32)
    oy = (side - ch) // 2
    ox = (side - cw) // 2
    canvas[oy:oy + ch, ox:ox + cw] = crop

    # Downsample smoothly via area/bilinear interpolation using PIL
    from PIL import Image
    pil = Image.fromarray((np.clip(canvas, 0.0, 1.0) * 255.0).astype(np.uint8), mode="L")
    pil16 = pil.resize((GRID_SIZE, GRID_SIZE), Image.Resampling.BILINEAR)
    out = np.asarray(pil16, dtype=np.float32) / 255.0
    # Slight soft blur + peak normalize to match GDScript soft-brush contrast
    out = gaussian_filter(out, sigma=0.45)
    m = float(out.max())
    if m > EPS:
        out = np.clip(out / m, 0.0, 1.0)
    return out.reshape(256).astype(np.float32)


def extract_features(raw_pts) -> np.ndarray:
    """Backward-compatible wrapper returning 256-dim raster."""
    return extract_raster_256(raw_pts)
