"""Train Tiny CNN (1x16x16 -> Conv(10,3x3) -> ReLU -> MaxPool2 -> FC(490->48->17))
with translation/scale augmentation for real-world spatial invariance!
"""
import json
from pathlib import Path
import numpy as np
import torch
import torch.nn as nn
import torch.nn.functional as F
from torch.utils.data import TensorDataset, DataLoader
from sklearn.metrics import f1_score, confusion_matrix
from features import extract_raster_256

ML_DIR = Path(__file__).parent
DATA_DIR = ML_DIR / "data"
OUT_MODEL = ML_DIR.parent.parent / "resources" / "ml" / "glyph_model.json"
OUT_PARITY = ML_DIR / "parity_vectors.json"
SEED = 42
BATCH_SIZE = 256
EPOCHS = 35


class TinyGlyphCNN(nn.Module):
    def __init__(self, num_classes: int = 17):
        super().__init__()
        # 1x16x16 -> Conv 10x3x3 (valid) -> 10x14x14 -> MaxPool 2x2 -> 10x7x7 (490)
        self.conv1 = nn.Conv2d(1, 10, kernel_size=3, stride=1, padding=0)
        self.fc1 = nn.Linear(10 * 7 * 7, 48)
        self.drop = nn.Dropout(0.18)
        self.fc2 = nn.Linear(48, num_classes)

    def forward(self, x):
        # x: (B, 1, 16, 16)
        x = F.relu(self.conv1(x))
        x = F.max_pool2d(x, 2)
        x = x.reshape(x.size(0), -1)
        x = F.relu(self.fc1(x))
        x = self.drop(x)
        return self.fc2(x)


def random_shift_batch(xb: torch.Tensor) -> torch.Tensor:
    """Fast +/-1 pixel random shift + tiny brightness jitter per sample."""
    b = xb.size(0)
    shifts_x = torch.randint(-1, 2, (b,))
    shifts_y = torch.randint(-1, 2, (b,))
    out = torch.zeros_like(xb)
    for i in range(b):
        sx = int(shifts_x[i].item())
        sy = int(shifts_y[i].item())
        src = xb[i, 0]
        dst_y0 = max(0, sy)
        dst_y1 = min(16, 16 + sy)
        dst_x0 = max(0, sx)
        dst_x1 = min(16, 16 + sx)
        src_y0 = max(0, -sy)
        src_y1 = min(16, 16 - sy)
        src_x0 = max(0, -sx)
        src_x1 = min(16, 16 - sx)
        out[i, 0, dst_y0:dst_y1, dst_x0:dst_x1] = src[src_y0:src_y1, src_x0:src_x1]
    # Mild stroke thickness/contrast jitter
    gamma = torch.empty((b, 1, 1, 1)).uniform_(0.80, 1.25)
    return torch.clamp(out.pow(gamma), 0.0, 1.0)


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
    X_train = torch.tensor(d["X_train"], dtype=torch.float32).reshape(-1, 1, 16, 16)
    y_train = torch.tensor(d["y_train"], dtype=torch.int64)
    X_val = torch.tensor(d["X_val"], dtype=torch.float32).reshape(-1, 1, 16, 16)
    y_val = torch.tensor(d["y_val"], dtype=torch.int64)
    X_test = torch.tensor(d["X_test"], dtype=torch.float32).reshape(-1, 1, 16, 16)
    y_test = d["y_test"]
    labels = d["labels"].tolist()

    loader = DataLoader(TensorDataset(X_train, y_train), batch_size=BATCH_SIZE, shuffle=True)
    model = TinyGlyphCNN(len(labels))
    w_cls = torch.ones(len(labels), dtype=torch.float32)
    w_cls[-1] = 1.35
    criterion = nn.CrossEntropyLoss(weight=w_cls, label_smoothing=0.04)
    opt = torch.optim.AdamW(model.parameters(), lr=2.5e-3, weight_decay=3e-4)
    sched = torch.optim.lr_scheduler.CosineAnnealingLR(opt, T_max=EPOCHS)

    best_f1, best_state = -1.0, None
    for ep in range(1, EPOCHS + 1):
        model.train()
        for xb, yb in loader:
            xb_aug = random_shift_batch(xb)
            opt.zero_grad()
            criterion(model(xb_aug), yb).backward()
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
        if ep % 5 == 0 or ep == 1:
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
    print(f"\n[CNN  ] TEST Top-1: {test_acc*100:.2f}% | Macro-F1: {test_f1:.4f} | JUNK FAR@0.68: {far*100:.2f}% | T={temp}")

    cm = confusion_matrix(y_test, preds, labels=list(range(len(labels))))
    for i, name in enumerate(labels):
        rs = max(1, int(cm[i].sum()))
        print(f"  {name:<12}: {cm[i, i]/rs*100:5.1f}%  ({cm[i, i]}/{rs})")

    cw = [[round(float(v), 5) for v in f.reshape(-1)] for f in model.conv1.weight.detach().numpy()]
    cb = [round(float(v), 5) for v in model.conv1.bias.detach().numpy()]
    fc1_w = [[round(float(v), 4) for v in r] for r in model.fc1.weight.detach().numpy()]
    fc1_b = [round(float(v), 4) for v in model.fc1.bias.detach().numpy()]
    fc2_w = [[round(float(v), 4) for v in r] for r in model.fc2.weight.detach().numpy()]
    fc2_b = [round(float(v), 4) for v in model.fc2.bias.detach().numpy()]

    payload = {
        "version": 6,
        "type": "cnn",
        "labels": labels,
        "input_dim": 256,
        "grid_size": 16,
        "temperature": temp,
        "conv1": {"out_ch": 10, "k": 3, "weights": cw, "bias": cb},
        "layers": [
            {"in": 490, "out": 48, "weights": fc1_w, "bias": fc1_b},
            {"in": 48, "out": len(labels), "weights": fc2_w, "bias": fc2_b},
        ],
    }
    OUT_MODEL.write_text(json.dumps(payload, separators=(",", ":")), encoding="utf-8")
    print(f"\n[EXPORT] {OUT_MODEL} ({OUT_MODEL.stat().st_size / 1024.0:.1f} KB)")

    # Parity vectors using exact exported rounded weights
    parity_raw = json.loads((DATA_DIR / "parity_raw.json").read_text(encoding="utf-8"))
    parity_out = []
    c_w = np.array(cw, dtype=np.float64).reshape(10, 3, 3)
    c_b = np.array(cb, dtype=np.float64)
    w1, b1 = np.array(fc1_w, dtype=np.float64), np.array(fc1_b, dtype=np.float64)
    w2, b2 = np.array(fc2_w, dtype=np.float64), np.array(fc2_b, dtype=np.float64)
    for item in parity_raw:
        img = extract_raster_256(item["points"]).reshape(16, 16).astype(np.float64)
        pooled = np.zeros((10, 7, 7), dtype=np.float64)
        for ch in range(10):
            conv = np.zeros((14, 14), dtype=np.float64)
            ker = c_w[ch]
            for oy in range(14):
                for ox in range(14):
                    s = c_b[ch] + np.sum(img[oy:oy+3, ox:ox+3] * ker)
                    conv[oy, ox] = s if s > 0.0 else 0.0
            for py in range(7):
                for px in range(7):
                    pooled[ch, py, px] = conv[py*2:py*2+2, px*2:px*2+2].max()
        x = np.maximum(0.0, w1 @ pooled.reshape(-1) + b1)
        logits = (w2 @ x + b2) / temp
        logits -= logits.max()
        p = np.exp(logits)
        p /= p.sum()
        parity_out.append({"label": item["label"], "points": item["points"], "expected_probs": [round(float(v), 7) for v in p]})
    OUT_PARITY.write_text(json.dumps(parity_out), encoding="utf-8")
    print(f"[PARITY] {OUT_PARITY} ({len(parity_out)} vectors)")


if __name__ == "__main__":
    main()
