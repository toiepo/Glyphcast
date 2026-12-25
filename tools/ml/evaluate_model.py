"""Evaluate trained GlyphMLP on holdout test set (Accuracy, F1, Junk FAR, confusions)."""
import numpy as np
import torch
from sklearn.metrics import f1_score, confusion_matrix
from pathlib import Path
from train_glyph_net import GlyphMLP

DATA_DIR = Path(__file__).parent / "data"


def main() -> None:
    d = np.load(DATA_DIR / "dataset.npz", allow_pickle=True)
    ckpt = torch.load(DATA_DIR / "glyph_mlp.pt", weights_only=False)
    labels = ckpt["labels"]
    temp = float(ckpt["temperature"])

    model = GlyphMLP(264, len(labels))
    model.load_state_dict(ckpt["state_dict"])
    model.eval()

    X_test = torch.tensor(d["X_test"], dtype=torch.float32)
    y_test = d["y_test"]
    with torch.no_grad():
        probs = torch.softmax(model(X_test) / temp, dim=1).numpy()

    preds = probs.argmax(axis=1)
    acc = float((preds == y_test).mean())
    macro_f1 = float(f1_score(y_test, preds, average="macro"))
    print(f"TEST Top-1 Accuracy : {acc * 100:.2f}%")
    print(f"TEST Macro-F1       : {macro_f1:.4f}")

    junk_idx = labels.index("junk")
    junk_mask = (y_test == junk_idx)
    non_junk_max = probs[junk_mask, :junk_idx].max(axis=1)
    far_068 = float((non_junk_max >= 0.68).mean())
    print(f"JUNK FAR @ 0.68     : {far_068 * 100:.2f}%")

    print("\n--- Per-class Recall ---")
    cm = confusion_matrix(y_test, preds, labels=list(range(len(labels))))
    for i, name in enumerate(labels):
        row_sum = max(1, int(cm[i].sum()))
        print(f"  {name:<12}: {cm[i, i] / row_sum * 100:5.1f}%  ({cm[i, i]}/{row_sum})")

    print("\n--- Top Confused Pairs ---")
    pairs = []
    for i in range(len(labels)):
        for j in range(len(labels)):
            if i != j and cm[i, j] > 0:
                pairs.append((int(cm[i, j]), labels[i], labels[j]))
    pairs.sort(reverse=True)
    for cnt, a, b in pairs[:10]:
        print(f"  {a:<12} -> {b:<12}: {cnt}")


if __name__ == "__main__":
    main()
