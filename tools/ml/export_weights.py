"""Export GlyphMLP weights to resources/ml/glyph_model.json + parity_vectors.json."""
import json
import numpy as np
import torch
from pathlib import Path
from train_glyph_net import GlyphMLP
from features import extract_features

ML_DIR = Path(__file__).parent
DATA_DIR = ML_DIR / "data"
ROOT_DIR = ML_DIR.parent.parent
OUT_MODEL = ROOT_DIR / "resources" / "ml" / "glyph_model.json"
OUT_PARITY = ML_DIR / "parity_vectors.json"


def _round_nested(arr, digits=5):
    return [[round(float(x), digits) for x in row] for row in arr]


def main() -> None:
    ckpt = torch.load(DATA_DIR / "glyph_mlp.pt", weights_only=False)
    labels = ckpt["labels"]
    temp = float(ckpt["temperature"])
    geom_mean = np.array(ckpt["geom_mean"], dtype=np.float32)
    geom_std = np.array(ckpt["geom_std"], dtype=np.float32)

    model = GlyphMLP(264, len(labels))
    model.load_state_dict(ckpt["state_dict"])
    model.eval()

    layers_json = []
    for m in model.net:
        if isinstance(m, torch.nn.Linear):
            w = m.weight.detach().numpy()
            b = m.bias.detach().numpy()
            layers_json.append({
                "in": int(w.shape[1]),
                "out": int(w.shape[0]),
                "weights": _round_nested(w, 4),
                "bias": [round(float(x), 4) for x in b],
            })

    OUT_MODEL.parent.mkdir(parents=True, exist_ok=True)
    payload = {
        "version": 4,
        "labels": labels,
        "input_dim": 264,
        "grid_size": 16,
        "geom_mean": [round(float(x), 6) for x in geom_mean],
        "geom_std": [round(float(x), 6) for x in geom_std],
        "temperature": round(temp, 5),
        "layers": layers_json,
    }
    OUT_MODEL.write_text(json.dumps(payload, separators=(",", ":")), encoding="utf-8")
    size_kb = OUT_MODEL.stat().st_size / 1024.0
    print(f"[EXPORT] {OUT_MODEL} ({size_kb:.1f} KB)")

    # Build parity vectors using the exact exported rounded weights!
    parity_raw = json.loads((DATA_DIR / "parity_raw.json").read_text(encoding="utf-8"))
    parity_out = []
    for item in parity_raw:
        feat = extract_features(item["points"])
        feat[256:] = (feat[256:] - geom_mean) / geom_std
        # Forward pass using rounded exported weights for exact parity testing
        x = feat.astype(np.float64)
        for li, lobj in enumerate(layers_json):
            w = np.array(lobj["weights"], dtype=np.float64)
            b = np.array(lobj["bias"], dtype=np.float64)
            x = w @ x + b
            if li < len(layers_json) - 1:
                x = np.maximum(0.0, x)
        logits = x / float(payload["temperature"])
        logits -= logits.max()
        exps = np.exp(logits)
        probs = exps / exps.sum()
        parity_out.append({
            "label": item["label"],
            "points": item["points"],
            "expected_probs": [round(float(p), 7) for p in probs],
        })

    OUT_PARITY.write_text(json.dumps(parity_out), encoding="utf-8")
    print(f"[PARITY] {OUT_PARITY} ({len(parity_out)} vectors)")


if __name__ == "__main__":
    main()
