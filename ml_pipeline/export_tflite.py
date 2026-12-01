"""
FretMaster ML Pipeline: Step 3 - Export Residual MLP to TensorFlow Lite (.tflite)
Mengonversi model Keras ke TFLite (Optimize.DEFAULT, float32) dan memverifikasi
bahwa selisih probabilitas output .tflite vs .keras tetap < 1e-4.
"""

import os
import shutil
import numpy as np
import pandas as pd
import tensorflow as tf

from extract_landmarks import TOTAL_FEATURES

WORKSPACE_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "data")
INPUT_CSV = os.path.join(DATA_DIR, "landmarks_dataset.csv")
KERAS_MODEL_PATH = os.path.join(DATA_DIR, "chord_mlp_model.keras")
TFLITE_OUTPUT_PATH = os.path.join(DATA_DIR, "chord_model.tflite")
LABELS_PATH = os.path.join(DATA_DIR, "labels.txt")
NORM_PARAMS_PATH = os.path.join(DATA_DIR, "normalization_params.json")

FLUTTER_ASSETS_DIR = os.path.join(WORKSPACE_ROOT, "flutter_application_1", "assets", "models")


def verify_keras_vs_tflite(keras_model: tf.keras.Model, tflite_path: str, sample_count: int = 100):
    """Pastikan selisih probabilitas output .tflite vs .keras di bawah 1e-4."""
    if os.path.exists(INPUT_CSV):
        df = pd.read_csv(INPUT_CSV)
        feat_cols = [f"feat_{i}" for i in range(TOTAL_FEATURES)]
        X_test = df[feat_cols].values[:sample_count].astype(np.float32)
    else:
        rng = np.random.default_rng(42)
        X_test = rng.normal(0.0, 1.0, size=(sample_count, TOTAL_FEATURES)).astype(np.float32)

    keras_probs = keras_model.predict(X_test, verbose=0)

    interpreter = tf.lite.Interpreter(model_path=tflite_path)
    interpreter.allocate_tensors()
    input_idx = interpreter.get_input_details()[0]["index"]
    output_idx = interpreter.get_output_details()[0]["index"]

    tflite_probs = []
    for row in X_test:
        interpreter.set_tensor(input_idx, np.expand_dims(row, axis=0))
        interpreter.invoke()
        tflite_probs.append(interpreter.get_tensor(output_idx)[0].copy())
    tflite_probs = np.array(tflite_probs, dtype=np.float32)

    max_diff = float(np.max(np.abs(keras_probs - tflite_probs)))
    mean_diff = float(np.mean(np.abs(keras_probs - tflite_probs)))
    print(f"[Verifikasi Keras vs TFLite] Max Diff: {max_diff:.2e} | Mean Diff: {mean_diff:.2e}")
    assert max_diff < 1e-4, f"Selisih Keras vs TFLite melebihi 1e-4: {max_diff}"
    print("[Verifikasi Keras vs TFLite] PASSED (< 1e-4)")


def export_to_tflite():
    if not os.path.exists(KERAS_MODEL_PATH):
        raise FileNotFoundError(f"Model Keras {KERAS_MODEL_PATH} tidak ditemukan. Jalankan train_mlp.py dulu.")

    print(f"Memuat model Keras dari: {KERAS_MODEL_PATH}")
    model = tf.keras.models.load_model(KERAS_MODEL_PATH)

    converter = tf.lite.TFLiteConverter.from_keras_model(model)
    converter.optimizations = [tf.lite.Optimize.DEFAULT]
    # Pertahankan bobot float32 agar presisi probabilitas terkalibrasi tetap < 1e-4 dibanding Keras
    converter.target_spec.supported_types = [tf.float32]
    tflite_model = converter.convert()

    with open(TFLITE_OUTPUT_PATH, "wb") as f:
        f.write(tflite_model)

    size_kb = len(tflite_model) / 1024.0
    print("\n" + "=" * 60)
    print(f"Export TFLite Berhasil! Ukuran file: {size_kb:.2f} KB")
    print(f"Tersimpan di: {TFLITE_OUTPUT_PATH}")
    print("=" * 60)

    verify_keras_vs_tflite(model, TFLITE_OUTPUT_PATH)

    os.makedirs(FLUTTER_ASSETS_DIR, exist_ok=True)
    for src, fname in [
        (TFLITE_OUTPUT_PATH, "chord_model.tflite"),
        (LABELS_PATH, "labels.txt"),
        (NORM_PARAMS_PATH, "normalization_params.json"),
    ]:
        if os.path.exists(src):
            dst = os.path.join(FLUTTER_ASSETS_DIR, fname)
            shutil.copyfile(src, dst)
            print(f"Disalin ke Flutter assets: {dst}")

    interpreter = tf.lite.Interpreter(model_path=TFLITE_OUTPUT_PATH)
    interpreter.allocate_tensors()
    print("\n[Verifikasi Tensor TFLite]")
    print(f"  Input Shape : {interpreter.get_input_details()[0]['shape']} | Type: {interpreter.get_input_details()[0]['dtype']}")
    print(f"  Output Shape: {interpreter.get_output_details()[0]['shape']} | Type: {interpreter.get_output_details()[0]['dtype']}")


if __name__ == "__main__":
    export_to_tflite()
