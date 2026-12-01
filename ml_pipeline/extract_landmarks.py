"""
FretMaster ML Pipeline: Step 1 - Real-World Hand Landmark Extraction & Feature Engineering
Mengekstrak 21 titik landmarks 3D sendi tangan nyata dari folder `flutter_application_1/dataset/`
menggunakan MediaPipe Hand Landmarker (`hand_landmark.tflite`), lalu menyusun:
  - 63 fitur koordinat ternormalisasi (Wrist origin + Middle MCP scale)
  - 20 fitur geometri eksplisit (5 sudut tekukan sendi, 6 jarak antar-ujung jari 2D,
    4 jarak ujung jari ke wrist 2D, 5 offset relatif X/Y antar-ujung jari)
Total: 83 fitur deterministik yang 100% sinkron dengan Flutter (tflite_mlp_vision_data_source.dart).
"""

import os
import glob
import cv2
import numpy as np
import pandas as pd
import tensorflow as tf

WORKSPACE_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATASET_DIR = os.path.join(WORKSPACE_ROOT, "flutter_application_1", "dataset")
LANDMARK_MODEL_PATH = os.path.join(WORKSPACE_ROOT, "flutter_application_1", "assets", "models", "hand_landmark.tflite")
DATA_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "data")
OUTPUT_CSV = os.path.join(DATA_DIR, "landmarks_dataset.csv")

CLASSES = ['A', 'Am', 'B', 'C', 'D', 'Dm', 'E', 'Em', 'F', 'G']

FOLDER_MAP = {
    'A': os.path.join(DATASET_DIR, 'A'),
    'Am': os.path.join(DATASET_DIR, 'am_chord'),
    'B': os.path.join(DATASET_DIR, 'B'),
    'C': os.path.join(DATASET_DIR, 'C'),
    'D': os.path.join(DATASET_DIR, 'D'),
    'Dm': os.path.join(DATASET_DIR, 'Dm'),
    'E': os.path.join(DATASET_DIR, 'E'),
    'Em': os.path.join(DATASET_DIR, 'Em'),
    'F': os.path.join(DATASET_DIR, 'F'),
    'G': os.path.join(DATASET_DIR, 'G'),
}

NUM_BASE_FEATURES = 63
NUM_GEO_FEATURES = 20
TOTAL_FEATURES = NUM_BASE_FEATURES + NUM_GEO_FEATURES  # 83


def spatial_normalize_21x3(landmarks_21x3: np.ndarray) -> np.ndarray:
    """
    SPATIAL NORMALIZATION (100% IDENTIK DENGAN DART DI FLUTTER):
    1. Translation Invariance: Geser wrist (index 0) ke (0, 0, 0).
    2. Scale Invariance: Bagi dengan jarak Euclidean wrist (0) ke middle MCP (9).
    """
    wrist = landmarks_21x3[0].copy()
    translated = landmarks_21x3 - wrist

    scale = float(np.linalg.norm(translated[9]))
    if scale < 1e-4:
        scale = float(np.max(np.linalg.norm(translated, axis=1)))
    if scale < 1e-4:
        scale = 1.0

    return (translated / scale).astype(np.float32)


def _cosine_angle(a: np.ndarray, b: np.ndarray) -> float:
    """Cosinus sudut antara vektor a dan b pada rentang [-1.0, 1.0]."""
    na = float(np.linalg.norm(a))
    nb = float(np.linalg.norm(b))
    if na < 1e-6 or nb < 1e-6:
        return 1.0
    val = float(np.dot(a, b) / (na * nb))
    return float(np.clip(val, -1.0, 1.0))


def _dist_2d(p1: np.ndarray, p2: np.ndarray) -> float:
    """Jarak Euclidean 2D (X, Y) — kebal terhadap noise kedalaman sumbu-Z MediaPipe."""
    dx = float(p1[0] - p2[0])
    dy = float(p1[1] - p2[1])
    return float(np.sqrt(dx * dx + dy * dy))


def compute_geometric_features(norm_21x3: np.ndarray) -> np.ndarray:
    """
    Ekstraksi 20 fitur geometri deterministik (100% identik dengan Dart):
      - 5 joint flexion cosines: jempol(1->2,2->4), telunjuk(5->6,6->8),
        tengah(9->10,10->12), manis(13->14,14->16), kelingking(17->18,18->20)
      - 6 jarak Euclidean 2D antar-ujung jari: (8,12), (12,16), (16,20), (8,16), (12,20), (8,20)
      - 4 jarak Euclidean 2D ujung jari ke wrist (0): 8, 12, 16, 20
      - 5 offset relatif 2D (dx, dy): dx(8-12), dy(8-12), dx(12-16), dy(12-16), dy(8-16)
    """
    cos_thumb = _cosine_angle(norm_21x3[2] - norm_21x3[1], norm_21x3[4] - norm_21x3[2])
    cos_index = _cosine_angle(norm_21x3[6] - norm_21x3[5], norm_21x3[8] - norm_21x3[6])
    cos_middle = _cosine_angle(norm_21x3[10] - norm_21x3[9], norm_21x3[12] - norm_21x3[10])
    cos_ring = _cosine_angle(norm_21x3[14] - norm_21x3[13], norm_21x3[16] - norm_21x3[14])
    cos_pinky = _cosine_angle(norm_21x3[18] - norm_21x3[17], norm_21x3[20] - norm_21x3[18])

    t8, t12, t16, t20 = norm_21x3[8], norm_21x3[12], norm_21x3[16], norm_21x3[20]
    w0 = norm_21x3[0]

    d_idx_mid = _dist_2d(t8, t12)
    d_mid_rng = _dist_2d(t12, t16)
    d_rng_pnk = _dist_2d(t16, t20)
    d_idx_rng = _dist_2d(t8, t16)
    d_mid_pnk = _dist_2d(t12, t20)
    d_idx_pnk = _dist_2d(t8, t20)

    dw_idx = _dist_2d(t8, w0)
    dw_mid = _dist_2d(t12, w0)
    dw_rng = _dist_2d(t16, w0)
    dw_pnk = _dist_2d(t20, w0)

    dx_idx_mid = float(t8[0] - t12[0])
    dy_idx_mid = float(t8[1] - t12[1])
    dx_mid_rng = float(t12[0] - t16[0])
    dy_mid_rng = float(t12[1] - t16[1])
    dy_idx_rng = float(t8[1] - t16[1])

    return np.array([
        cos_thumb, cos_index, cos_middle, cos_ring, cos_pinky,
        d_idx_mid, d_mid_rng, d_rng_pnk, d_idx_rng, d_mid_pnk, d_idx_pnk,
        dw_idx, dw_mid, dw_rng, dw_pnk,
        dx_idx_mid, dy_idx_mid, dx_mid_rng, dy_mid_rng, dy_idx_rng,
    ], dtype=np.float32)


def extract_83_features(landmarks_21x3: np.ndarray) -> np.ndarray:
    """Gabungkan 63 koordinat ternormalisasi + 20 fitur geometri menjadi vektor 83-dim."""
    norm_21x3 = spatial_normalize_21x3(landmarks_21x3)
    geo_20 = compute_geometric_features(norm_21x3)
    return np.concatenate([norm_21x3.flatten(), geo_20]).astype(np.float32)


def augment_landmarks_3d(landmarks_21x3: np.ndarray, rng: np.random.Generator | None = None) -> np.ndarray:
    """
    Augmentasi 3D khusus vektor landmark (aman untuk on-the-fly training):
      - 3D rotation jitter: X ±8°, Y ±8°, Z ±12°
      - Anisotropic Gaussian noise: lebih besar di sumbu-Z (sigma_z=0.025 vs sigma_xy=0.008)
      - Random scaling kecil ±5% (0.95 - 1.05)
    CATATAN: Horizontal flip (mirror X) sengaja TIDAK dipakai agar selaras dengan FretboardAnchor.
    """
    if rng is None:
        rng = np.random.default_rng()

    theta_x = np.radians(rng.uniform(-8.0, 8.0))
    theta_y = np.radians(rng.uniform(-8.0, 8.0))
    theta_z = np.radians(rng.uniform(-12.0, 12.0))

    cx, sx = np.cos(theta_x), np.sin(theta_x)
    Rx = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]], dtype=np.float32)

    cy, sy = np.cos(theta_y), np.sin(theta_y)
    Ry = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]], dtype=np.float32)

    cz, sz = np.cos(theta_z), np.sin(theta_z)
    Rz = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]], dtype=np.float32)

    R = Rz @ Rx @ Ry
    scale = float(rng.uniform(0.95, 1.05))

    noise = np.empty((21, 3), dtype=np.float32)
    noise[:, 0] = rng.normal(0.0, 0.008, size=21)
    noise[:, 1] = rng.normal(0.0, 0.008, size=21)
    noise[:, 2] = rng.normal(0.0, 0.025, size=21)

    return ((landmarks_21x3 @ R.T) * scale + noise).astype(np.float32)


def _derive_group_id(filepath: str, chord: str) -> str:
    """Ekstrak prefix grup dari nama file (mencegah burst frames bocor antar train/val)."""
    stem = os.path.splitext(os.path.basename(filepath))[0]
    parts = stem.split('_')
    prefix = '_'.join(parts[:2]) if len(parts) >= 2 else stem[:8]
    return f"{chord}_{prefix}"


def extract_real_dataset():
    os.makedirs(DATA_DIR, exist_ok=True)

    print("=" * 68)
    print("FRETMASTER STEP 1: EKSTRAKSI 21 LANDMARK + 20 FITUR GEOMETRI (83 FITUR)")
    print(f"Model Landmarker: {LANDMARK_MODEL_PATH}")
    print(f"Target Kelas    : {CLASSES}")
    print("=" * 68)

    interp = tf.lite.Interpreter(model_path=LANDMARK_MODEL_PATH)
    interp.allocate_tensors()

    input_idx = interp.get_input_details()[0]['index']
    landmarks_idx = interp.get_output_details()[0]['index']
    presence_idx = interp.get_output_details()[1]['index']

    records = []

    for chord, folder in FOLDER_MAP.items():
        if not os.path.exists(folder):
            print(f"[WARN] Folder tidak ditemukan: {folder}")
            continue

        img_files = [
            f for f in glob.glob(os.path.join(folder, "*.*"))
            if f.lower().endswith(('.jpg', '.png', '.jpeg'))
        ]
        print(f"\n[INFO] Memproses {len(img_files)} foto asli untuk chord {chord}...")

        extracted_count = 0
        for fpath in img_files:
            img = cv2.imread(fpath)
            if img is None:
                continue

            rgb = cv2.cvtColor(img, cv2.COLOR_BGR2RGB)
            resized = cv2.resize(rgb, (224, 224)).astype(np.float32) / 255.0
            inp = np.expand_dims(resized, axis=0)

            interp.set_tensor(input_idx, inp)
            interp.invoke()

            presence = float(interp.get_tensor(presence_idx)[0][0])
            if presence >= 0.35:
                raw_lms = interp.get_tensor(landmarks_idx)[0]
                lms_21x3 = raw_lms.reshape(21, 3).copy() / 224.0
                feat_83 = extract_83_features(lms_21x3)
                group_id = _derive_group_id(fpath, chord)
                records.append(feat_83.tolist() + [chord, group_id])
                extracted_count += 1

        print(f"  -> Berhasil mengekstrak {extracted_count} sampel valid untuk chord {chord}")

    columns = [f"feat_{i}" for i in range(TOTAL_FEATURES)] + ["label", "group_id"]
    df = pd.DataFrame(records, columns=columns)
    df = df.sample(frac=1.0, random_state=42).reset_index(drop=True)
    df.to_csv(OUTPUT_CSV, index=False)

    print("\n" + "=" * 68)
    print(f"Tersimpan di : {OUTPUT_CSV}")
    print(f"Total Sampel : {len(df)} | Total Fitur: {TOTAL_FEATURES}")
    print(df["label"].value_counts())
    print("=" * 68)


if __name__ == "__main__":
    extract_real_dataset()
