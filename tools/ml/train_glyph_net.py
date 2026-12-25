"""Train PyTorch 264->96->48->17 MLP with Temperature Scaling."""
import json
import numpy as np
import torch
import torch.nn as nn
from torch.utils.data import TensorDataset, DataLoader
from sklearn.metrics import f1_score
from pathlib import Path

DATA_DIR = Path(__file__).parent / "data"
SEED = 42
BATCH_SIZE = 256
EPOCHS = 50


class GlyphMLP(nn.Module):
    def __init__(self, in_dim: int = 264, num_classes: int = 17):
        super().__init__()
        self.net = nn.Sequential(
            nn.Linear(in_dim, 96),
            nn.ReLU(),
            nn.Dropout(0.20),
            nn.Linear(96, 48),
            nn.ReLU(),
            nn.Linear(48, num_classes),
        )

    def forward(self, x):
        return self.net(x)


def calibrate_temperature(logits: torch.Tensor, labels: torch.Tensor) -> float:
    nll = nn.CrossEntropyLoss()
    best_t = 1.0
    best_loss = float("inf")
    for t in np.linspace(0.95, 2.5, 63):
        loss = float(nll(logits / float(t), labels).item())
        if loss < best_loss:
            best_loss = loss
            best_t = float(t)
    return round(best_t, 4)


def main() -> None:
    torch.manual_seed(SEED)
    np.random.seed(SEED)

    d = np.load(DATA_DIR / "dataset.npz", allow_pickle=True)
    X_train = torch.tensor(d["X_train"], dtype=torch.float32)
    y_train = torch.tensor(d["y_train"], dtype=torch.int64)
    X_val = torch.tensor(d["X_val"], dtype=torch.float32)
    y_val = torch.tensor(d["y_val"], dtype=torch.int64)
    num_classes = len(d["labels"])

    loader = DataLoader(TensorDataset(X_train, y_train), batch_size=BATCH_SIZE, shuffle=True)
    model = GlyphMLP(X_train.shape[1], num_classes)
    class_weights = torch.ones(num_classes, dtype=torch.float32)
    class_weights[-1] = 1.4  # Stricter junk rejection (lower false accept rate)
    criterion = nn.CrossEntropyLoss(weight=class_weights, label_smoothing=0.05)
    opt = torch.optim.AdamW(model.parameters(), lr=2e-3, weight_decay=5e-4)
    sched = torch.optim.lr_scheduler.CosineAnnealingLR(opt, T_max=EPOCHS)

    best_f1 = -1.0
    best_state = None
    for epoch in range(1, EPOCHS + 1):
        model.train()
        for xb, yb in loader:
            opt.zero_grad()
            loss = criterion(model(xb), yb)
            loss.backward()
            opt.step()
        sched.step()

        model.eval()
        with torch.no_grad():
            val_logits = model(X_val)
            preds = val_logits.argmax(dim=1).numpy()
            acc = float((preds == y_val.numpy()).mean())
            f1 = float(f1_score(y_val.numpy(), preds, average="macro"))
        if f1 > best_f1:
            best_f1 = f1
            best_state = {k: v.clone() for k, v in model.state_dict().items()}
        if epoch % 10 == 0 or epoch == 1:
            print(f"Epoch {epoch:2d}/{EPOCHS} | val_acc={acc:.4f} | val_macro_f1={f1:.4f}")

    model.load_state_dict(best_state)
    model.eval()
    with torch.no_grad():
        val_logits = model(X_val)
    temp = calibrate_temperature(val_logits, y_val)
    print(f"[BEST ] val_macro_f1={best_f1:.4f} | calibrated T={temp}")

    ckpt_path = DATA_DIR / "glyph_mlp.pt"
    torch.save({
        "state_dict": best_state,
        "temperature": temp,
        "labels": d["labels"].tolist(),
        "geom_mean": d["geom_mean"].tolist(),
        "geom_std": d["geom_std"].tolist(),
    }, ckpt_path)
    print(f"[SAVED] {ckpt_path}")


if __name__ == "__main__":
    main()
