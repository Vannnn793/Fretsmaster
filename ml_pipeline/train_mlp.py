"""
FretMaster ML Pipeline: Step 2 - Train Residual MLP (78 Features) + On-the-Fly 3D Augmentation
Melatih Residual MLP pada 78 fitur (63 koordinat ternormalisasi rigid palm + 15 fitur curl/jarak)
dengan CategoricalCrossentropy(label_smoothing=0.05), ReduceLROnPlateau, EarlyStopping,
dan kalibrasi Temperature Scaling.
"""

import os
import json
import numpy as np
import pandas as pd
from sklearn.model_selection import StratifiedShuffleSplit
from sklearn.preprocessing import LabelEncoder
from sklearn.utils.class_weight import compute_class_weight
from sklearn.metrics import classification_report, confusion_matrix
import tensorflow as tf
from tensorflow.keras import layers, models, callbacks, regularizers

from extract_landmarks import (
    CLASSES,
    TOTAL_FEATURES,
    augment_landmarks_3d,
    extract_78_features,
)

DATA_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "data")
INPUT_CSV = os.path.join(DATA_DIR, "landmarks_dataset.csv")
PHONE_CSV = os.path.join(DATA_DIR, "phone_landmarks.csv")
KERAS_MODEL_PATH = os.path.join(DATA_DIR, "chord_mlp_model.keras")
LABELS_PATH = os.path.join(DATA_DIR, "labels.txt")
NORM_PARAMS_PATH = os.path.join(DATA_DIR, "normalization_params.json")

SEED = 42
np.random.seed(SEED)
tf.random.set_seed(SEED)


class Landmark3DAugmentSequence(tf.keras.utils.Sequence):
    """Generator batch on-the-fly: augmentasi 3D pada 63 koordinat lalu hitung ulang 15 fitur geometri."""

    def __init__(self, X_78: np.ndarray, y_onehot: np.ndarray, batch_size: int = 32,
                 class_weights: dict[int, float] | None = None, augment_prob: float = 0.70):
        self.X = X_78
        self.y = y_onehot
        self.batch_size = batch_size
        self.class_weights = class_weights
        self.augment_prob = augment_prob
        self.indices = np.arange(len(X_78))
        self.rng = np.random.default_rng(SEED)
        self.on_epoch_end()

    def __len__(self):
        return int(np.ceil(len(self.X) / self.batch_size))

    def on_epoch_end(self):
        self.rng.shuffle(self.indices)

    def __getitem__(self, idx):
        batch_idx = self.indices[idx * self.batch_size:(idx + 1) * self.batch_size]
        X_batch = np.empty((len(batch_idx), TOTAL_FEATURES), dtype=np.float32)
        y_batch = self.y[batch_idx]

        for k, row_i in enumerate(batch_idx):
            if self.rng.random() < self.augment_prob:
                lms_21x3 = self.X[row_i, :63].reshape(21, 3)
                aug_lms = augment_landmarks_3d(lms_21x3, self.rng)
                X_batch[k] = extract_78_features(aug_lms)
            else:
                X_batch[k] = self.X[row_i]

        if self.class_weights is not None:
            y_int = np.argmax(y_batch, axis=1)
            sample_w = np.array([self.class_weights[int(c)] for c in y_int], dtype=np.float32)
            return X_batch, y_batch, sample_w
        return X_batch, y_batch


def _residual_block(x, units: int, dropout_rate: float, l2_reg: float):
    reg = regularizers.l2(l2_reg)
    h = layers.Dense(units, kernel_initializer='he_normal', kernel_regularizer=reg)(x)
    h = layers.BatchNormalization()(h)
    h = layers.Activation('swish')(h)
    h = layers.Dropout(dropout_rate)(h)

    h = layers.Dense(units, kernel_initializer='he_normal', kernel_regularizer=reg)(h)
    h = layers.BatchNormalization()(h)

    out = layers.Add()([x, h])
    return layers.Activation('swish')(out)


def build_residual_mlp(input_dim: int, num_classes: int) -> tf.keras.Model:
    l2_reg = 1e-4
    reg = regularizers.l2(l2_reg)

    inp = layers.Input(shape=(input_dim,), name="hand_features_78")
    x = layers.Dense(256, kernel_initializer='he_normal', kernel_regularizer=reg)(inp)
    x = layers.BatchNormalization()(x)
    x = layers.Activation('swish')(x)

    x = _residual_block(x, 256, dropout_rate=0.25, l2_reg=l2_reg)

    x = layers.Dense(128, kernel_initializer='he_normal', kernel_regularizer=reg)(x)
    x = layers.BatchNormalization()(x)
    x = layers.Activation('swish')(x)
    x = layers.Dropout(0.15)(x)

    x = _residual_block(x, 128, dropout_rate=0.15, l2_reg=l2_reg)

    x = layers.Dense(64, kernel_initializer='he_normal', kernel_regularizer=reg)(x)
    x = layers.BatchNormalization()(x)
    x = layers.Activation('swish')(x)
    x = layers.Dropout(0.10)(x)

    logits = layers.Dense(num_classes, kernel_initializer='he_normal', name="chord_logits")(x)
    probs = layers.Activation('softmax', name="chord_probabilities")(logits)

    return models.Model(inputs=inp, outputs=probs, name="fretmaster_residual_mlp_78")


def calibrate_temperature(model: tf.keras.Model, X_val: np.ndarray, y_val_int: np.ndarray) -> float:
    logit_model = models.Model(inputs=model.input, outputs=model.get_layer("chord_logits").output)
    val_logits = logit_model.predict(X_val, verbose=0)

    best_t = 1.0
    best_nll = float("inf")
    for t in np.linspace(1.0, 2.5, 61):
        scaled = val_logits / t
        scaled -= np.max(scaled, axis=1, keepdims=True)
        exp_s = np.exp(scaled)
        probs = exp_s / np.sum(exp_s, axis=1, keepdims=True)
        nll = -np.mean(np.log(np.clip(probs[np.arange(len(y_val_int)), y_val_int], 1e-7, 1.0)))
        if nll < best_nll:
            best_nll = nll
            best_t = float(t)

    logits_layer = model.get_layer("chord_logits")
    w, b = logits_layer.get_weights()
    logits_layer.set_weights([w / best_t, b / best_t])
    print(f"[Kalibrasi] Optimal Temperature T = {best_t:.3f} (Val NLL = {best_nll:.4f})")
    return best_t


def train_mlp():
    os.makedirs(DATA_DIR, exist_ok=True)
    if not os.path.exists(INPUT_CSV):
        raise FileNotFoundError(f"Dataset {INPUT_CSV} belum ditemukan. Jalankan extract_landmarks.py dulu.")

    df = pd.read_csv(INPUT_CSV)
    feat_cols = [f"feat_{i}" for i in range(TOTAL_FEATURES)]
    X = df[feat_cols].values.astype(np.float32)
    y_raw = df["label"].values

    label_encoder = LabelEncoder()
    label_encoder.fit(CLASSES)
    y_int = label_encoder.transform(y_raw)
    class_names = list(label_encoder.classes_)
    num_classes = len(class_names)
    y_onehot = tf.keras.utils.to_categorical(y_int, num_classes=num_classes).astype(np.float32)

    with open(LABELS_PATH, "w", encoding="utf-8") as f:
        for name in class_names:
            f.write(f"{name}\n")

    sss = StratifiedShuffleSplit(n_splits=1, test_size=0.2, random_state=SEED)
    train_idx, val_idx = next(sss.split(X, y_int))

    X_train, X_val = X[train_idx], X[val_idx]
    y_train_oh, y_val_oh = y_onehot[train_idx], y_onehot[val_idx]
    y_train_int, y_val_int = y_int[train_idx], y_int[val_idx]

    # Gabungkan rekaman kamera HP (phone_landmarks.csv) bila tersedia, dengan oversampling 8x di train
    if os.path.exists(PHONE_CSV):
        phone_df = pd.read_csv(PHONE_CSV)
        phone_df = phone_df[phone_df["label"].isin(CLASSES)].copy()
        for col in feat_cols:
            phone_df[col] = pd.to_numeric(phone_df[col], errors="coerce")
        phone_df = phone_df.dropna(subset=feat_cols + ["label"]).reset_index(drop=True)

        if len(phone_df) > 0:
            X_phone = phone_df[feat_cols].values.astype(np.float32)
            y_phone_int = label_encoder.transform(phone_df["label"].values)
            y_phone_oh = tf.keras.utils.to_categorical(y_phone_int, num_classes=num_classes).astype(np.float32)

            # Split 80/20 per label jika cukup sampel, atau masukkan sebagian ke val
            if len(X_phone) >= 10:
                sss_p = StratifiedShuffleSplit(n_splits=1, test_size=0.2, random_state=SEED)
                p_tr, p_va = next(sss_p.split(X_phone, y_phone_int))
                Xp_tr, Xp_va = X_phone[p_tr], X_phone[p_va]
                yp_tr_oh, yp_va_oh = y_phone_oh[p_tr], y_phone_oh[p_va]
                yp_tr_int, yp_va_int = y_phone_int[p_tr], y_phone_int[p_va]
                X_val = np.concatenate([X_val, Xp_va], axis=0)
                y_val_oh = np.concatenate([y_val_oh, yp_va_oh], axis=0)
                y_val_int = np.concatenate([y_val_int, yp_va_int], axis=0)
            else:
                Xp_tr, yp_tr_oh, yp_tr_int = X_phone, y_phone_oh, y_phone_int

            repeat_factor = 8
            X_train = np.concatenate([X_train, np.repeat(Xp_tr, repeat_factor, axis=0)], axis=0)
            y_train_oh = np.concatenate([y_train_oh, np.repeat(yp_tr_oh, repeat_factor, axis=0)], axis=0)
            y_train_int = np.concatenate([y_train_int, np.repeat(yp_tr_int, repeat_factor, axis=0)], axis=0)
            print(f"[Phone Data] {len(phone_df)} sampel valid HP digabungkan (oversample {repeat_factor}x di train).")
            print("[Phone Data] Distribusi:", phone_df["label"].value_counts().to_dict())

    print(f"Split: StratifiedShuffleSplit (80/20) | Train: {len(X_train)} | Val: {len(X_val)}")

    raw_weights = compute_class_weight("balanced", classes=np.arange(num_classes), y=y_train_int)
    smoothed_weights = {i: float(1.0 + 0.5 * (w - 1.0)) for i, w in enumerate(raw_weights)}
    print("Smoothed Class Weights:", {class_names[i]: round(w, 3) for i, w in smoothed_weights.items()})

    model = build_residual_mlp(TOTAL_FEATURES, num_classes)
    model.compile(
        optimizer=tf.keras.optimizers.Adam(learning_rate=0.0015),
        loss=tf.keras.losses.CategoricalCrossentropy(label_smoothing=0.05),
        metrics=["accuracy"],
    )
    model.summary()

    train_seq = Landmark3DAugmentSequence(
        X_train, y_train_oh, batch_size=32,
        class_weights=smoothed_weights, augment_prob=0.70,
    )

    cbs = [
        callbacks.EarlyStopping(
            monitor="val_accuracy",
            patience=16,
            restore_best_weights=True,
            verbose=1,
        ),
        callbacks.ReduceLROnPlateau(
            monitor="val_loss",
            factor=0.5,
            patience=5,
            min_lr=1e-5,
            verbose=1,
        ),
    ]

    model.fit(
        train_seq,
        validation_data=(X_val, y_val_oh),
        epochs=70,
        callbacks=cbs,
        verbose=1,
    )

    temp = calibrate_temperature(model, X_val, y_val_int)

    norm_params = {
        "num_features": TOTAL_FEATURES,
        "num_base_features": 63,
        "num_geo_features": 15,
        "landmark_count": 21,
        "channels": 3,
        "reference_joint_origin": 0,
        "rigid_palm_joints": [5, 9, 13, 17],
        "epsilon": 1e-4,
        "temperature_baked": round(temp, 4),
        "classes": class_names,
    }
    with open(NORM_PARAMS_PATH, "w", encoding="utf-8") as f:
        json.dump(norm_params, f, indent=2)

    val_probs = model.predict(X_val, verbose=0)
    val_pred = np.argmax(val_probs, axis=1)
    val_acc = float(np.mean(val_pred == y_val_int))

    print("\n" + "=" * 68)
    print(f"Validation Accuracy (Post-Calibration): {val_acc * 100:.2f}%")
    print(classification_report(y_val_int, val_pred, target_names=class_names, digits=4))
    print("Confusion Matrix (Validation 10x10):")
    print(confusion_matrix(y_val_int, val_pred))
    print("=" * 68)

    model.save(KERAS_MODEL_PATH)
    print(f"Model Keras tersimpan di: {KERAS_MODEL_PATH}")


if __name__ == "__main__":
    train_mlp()
