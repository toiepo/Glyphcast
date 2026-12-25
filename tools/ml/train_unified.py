"""Train unified 256->128->64->17 MLP on Quick, Draw! + MNIST + EMNIST + user strokes."""
import numpy as np
import torch
import torch.nn as nn
from torch.utils.data import TensorDataset, DataLoader
from sklearn.metrics import f1_score, confusion_matrix
import json
from pathlib import Path
from features import extract_raster_256

ML_DIR = Path(__file__).parent
DATA_DIR = ML_DIR / "data"
OUT_MODEL = ML_DIR.parent.parent / "resources" / "ml" / "glyph_model.json"
OUT_PARITY = ML_DIR / "parity_vectors.json"
SEED = 42
BATCH_SIZE = 256
EPOCHS = 50


class UnifiedGlyphMLP(nn.Module):
    def __init__(self, in_dim: int = 256, num_classes: int = 17):
        super().__init__()
        self.net = nn.Sequential(
            nn.Linear(in_dim, 128),
            nn.ReLU(),
            nn.Dropout(0.20),
            nn.Linear(128, 64),
            nn.ReLU(),
            nn.Dropout(0.10),
            nn.Linear(64, num_classes),
        )

    def forward(self, x):
        return self.net(x)


def calibrate_temperature(logits: torch.Tensor, labels: torch.Tensor) -> float:
    nll = nn.CrossEntropyLoss()
    best_t, best_loss = 1.0, float("inf")
    for t in np.linspace(0.95, 2.5, 63):
        loss = float(nll(logits / float(t), labels).item())
        if loss < best_loss:
            best_loss, best_t = loss, float(t)
    return round(best_t, 4)


def main() -> None:
    torch.manual_seed(SEED)
    np.random.seed(SEED)

    d = np.load(DATA_DIR / "dataset_256.npz", allow_pickle=True)
    X_train = torch.tensor(d["X_train"], dtype=torch.float32)
    y_train = torch.tensor(d["y_train"], dtype=torch.int64)
    X_val = torch.tensor(d["X_val"], dtype=torch.float32)
    y_val = torch.tensor(d["y_val"], dtype=torch.int64)
    X_test = torch.tensor(d["X_test"], dtype=torch.float32)
    y_test = d["y_test"]
    labels = d["labels"].tolist()

    loader = DataLoader(TensorDataset(X_train, y_train), batch_size=BATCH_SIZE, shuffle=True)
    model = UnifiedGlyphMLP(256, len(labels))
    w_cls = torch.ones(len(labels), dtype=torch.float32)
    w_cls[-1] = 1.35
    criterion = nn.CrossEntropyLoss(weight=w_cls, label_smoothing=0.04)
    opt = torch.optim.AdamW(model.parameters(), lr=2e-3, weight_decay=4e-4)
    sched = torch.optim.lr_scheduler.CosineAnnealingLR(opt, T_max=EPOCHS)

    best_f1, best_state = -1.0, None
    for ep in range(1, EPOCHS + 1):
        model.train()
        for xb, yb in loader:
            opt.zero_grad()
            criterion(model(xb), yb).backward()
            opt.step()
        sched.step()

        model.eval()
        with torch.no_grad():
            vl = model(X_val)
            vp = vl.argmax(dim=1).numpy()
            acc = float((vp == y_val.numpy()).mean())
            f1 = float(f1_score(y_val.numpy(), vp, average="macro"))
        if f1 > best_f1:
            best_f1 = f1
            best_state = {k: v.clone() for k, v in model.state_dict().items()}
        if ep % 10 == 0 or ep == 1:
            print(f"Epoch {ep:2d}/{EPOCHS} | val_acc={acc:.4f} | val_macro_f1={f1:.4f}")

    model.load_state_dict(best_state)
    model.eval()
    with torch.no_grad():
        temp = calibrate_temperature(model(X_val), y_val)
        probs = torch.softmax(model(X_test) / temp, dim=1).numpy()

    preds = probs.argmax(axis=1)
    test_acc = float((preds == y_test).mean())
    test_f1 = float(f1_score(y_test, preds, average="macro"))
    junk_idx = labels.index("junk")
    far = float((probs[y_test == junk_idx, :junk_idx].max(axis=1) >= 0.68).mean())
    print(f"\n[EVAL ] TEST Top-1: {test_acc*100:.2f}% | Macro-F1: {test_f1:.4f} | JUNK FAR@0.68: {far*100:.2f}% | T={temp}")

    cm = confusion_matrix(y_test, preds, labels=list(range(len(labels))))
    for i, name in enumerate(labels):
        rs = max(1, int(cm[i].sum()))
        print(f"  {name:<12}: {cm[i, i]/rs*100:5.1f}%  ({cm[i, i]}/{rs})")

    # Export compact rounded JSON
    layers_json = []
    for m in model.net:
        if isinstance(m, nn.Linear):
            w = m.weight.detach().numpy()
            b = m.bias.detach().numpy()
            layers_json.append({
                "in": int(w.shape[1]),
                "out": int(w.shape[0]),
                "weights": [[round(float(x), 4) for x in row] for row in w],
                "bias": [round(float(x), 4) for x in b],
            })
    OUT_MODEL.parent.mkdir(parents=True, exist_ok=True)
    payload = {
        "version": 5,
        "labels": labels,
        "input_dim": 256,
        "grid_size": 16,
        "geom_mean": [],
        "geom_std": [],
        "temperature": temp,
        "layers": layers_json,
    }
    OUT_MODEL.write_text(json.dumps(payload, separators=(",", ":")), encoding="utf-8")
    print(f"\n[EXPORT] {OUT_MODEL} ({OUT_MODEL.stat().st_size / 1024.0:.1f} KB)")

    # Parity vectors using exact exported rounded weights
    parity_raw = json.loads((DATA_DIR / "parity_raw.json").read_text(encoding="utf-8"))
    parity_out = []
    for item in parity_raw:
        x = extract_raster_256(item["points"]).astype(np.float64)
        for li, lo in enumerate(layers_json):
            x = np.array(lo["weights"], dtype=np.float64) @ x + np.array(lo["bias"], dtype=np.float64)
            if li < len(layers_json) - 1:
                x = np.maximum(0.0, x)
        logits = x / temp
        logits -= logits.max()
        p = np.exp(logits)
        p /= p.sum()
        parity_out.append({"label": item["label"], "points": item["points"], "expected_probs": [round(float(v), 7) for v in p]})
    OUT_PARITY.write_text(json.dumps(parity_out), encoding="utf-8")
    print(f"[PARITY] {OUT_PARITY} ({len(parity_out)} vectors)")


if __name__ == "__main__":
    main()
