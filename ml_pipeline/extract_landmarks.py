"""
FretMaster ML Pipeline: Step 1 - Real-World Hand Landmark Extraction & Feature Engineering
Mengekstrak 21 titik landmarks 3D sendi tangan nyata dari folder `flutter_application_1/dataset/`
menggunakan MediaPipe Hand Landmarker (`hand_landmark.tflite`), lalu menyusun 78 fitur:
  - 63 fitur koordinat ternormalisasi (Wrist 0 origin + Rigid Palm Scale: rata-rata ||p'_5||, ||p'_9||, ||p'_13||, ||p'_17||)
  - 5 fitur Curl Ratio (tingkat tekukan 5 jari: jempol, telunjuk, tengah, manis, kelingking)
  - 5 fitur jarak Euclidean 3D antar-ujung jari: (8,12), (12,16), (16,20), (8,20), (4,8)
  - 5 fitur jarak Euclidean 3D ujung jari ke Wrist (0): (0,4), (0,8), (0,12), (0,16), (0,20)
Total: 78 fitur deterministik yang 100% identik dengan Dart (LandmarkFeatureExtractor).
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
NUM_GEO_FEATURES = 15
TOTAL_FEATURES = NUM_BASE_FEATURES + NUM_GEO_FEATURES  # 78


def spatial_normalize_21x3(landmarks_21x3: np.ndarray) -> np.ndarray:
    """
    NORMALISASI SPASIAL RIGID (100% IDENTIK DENGAN DART DI FLUTTER):
    1. Translation Invariance: Geser wrist (index 0) ke (0, 0, 0).
    2. Rigid Palm Scale Invariance: Bagi dengan rata-rata jarak Euclidean dari wrist (0)
       ke keempat pangkal jari kaku (MCP: 5, 9, 13, 17), agar tahan terhadap tekukan pergelangan.
    """
    wrist = landmarks_21x3[0].copy()
    translated = (landmarks_21x3 - wrist).astype(np.float32)

    palm_scale = float(
        np.linalg.norm(translated[5])
        + np.linalg.norm(translated[9])
        + np.linalg.norm(translated[13])
        + np.linalg.norm(translated[17])
    ) / 4.0

    scale = palm_scale
    if scale < 1e-4:
        scale = float(np.max(np.linalg.norm(translated, axis=1)))
    if scale < 1e-4:
        scale = 1.0

    return (translated / scale).astype(np.float32)


def _dist_3d(a: np.ndarray, b: np.ndarray) -> float:
    return float(np.linalg.norm(a - b))


def _curl_ratio(norm_21x3: np.ndarray, mcp: int, pip: int, dip: int, tip: int) -> float:
    """Rasio tekukan jari: ||TIP - MCP|| / (||PIP - MCP|| + ||DIP - PIP|| + ||TIP - DIP|| + 1e-6)."""
    direct = _dist_3d(norm_21x3[tip], norm_21x3[mcp])
    path = (
        _dist_3d(norm_21x3[pip], norm_21x3[mcp])
        + _dist_3d(norm_21x3[dip], norm_21x3[pip])
        + _dist_3d(norm_21x3[tip], norm_21x3[dip])
    )
    return float(direct / (path + 1e-6))


def compute_geometric_features(norm_21x3: np.ndarray) -> np.ndarray:
    """
    15 fitur geometri eksplisit (100% identik dengan Dart):
      - 5 Curl Ratio: jempol(1-4), telunjuk(5-8), tengah(9-12), manis(13-16), kelingking(17-20)
      - 5 Jarak antar-ujung jari: (8,12), (12,16), (16,20), (8,20), (4,8)
      - 5 Jarak ujung jari ke Wrist (0): (0,4), (0,8), (0,12), (0,16), (0,20)
    """
    curl_thumb = _curl_ratio(norm_21x3, 1, 2, 3, 4)
    curl_index = _curl_ratio(norm_21x3, 5, 6, 7, 8)
    curl_middle = _curl_ratio(norm_21x3, 9, 10, 11, 12)
    curl_ring = _curl_ratio(norm_21x3, 13, 14, 15, 16)
    curl_pinky = _curl_ratio(norm_21x3, 17, 18, 19, 20)

    d_8_12 = _dist_3d(norm_21x3[8], norm_21x3[12])
    d_12_16 = _dist_3d(norm_21x3[12], norm_21x3[16])
    d_16_20 = _dist_3d(norm_21x3[16], norm_21x3[20])
    d_8_20 = _dist_3d(norm_21x3[8], norm_21x3[20])
    d_4_8 = _dist_3d(norm_21x3[4], norm_21x3[8])

    d_0_4 = _dist_3d(norm_21x3[0], norm_21x3[4])
    d_0_8 = _dist_3d(norm_21x3[0], norm_21x3[8])
    d_0_12 = _dist_3d(norm_21x3[0], norm_21x3[12])
    d_0_16 = _dist_3d(norm_21x3[0], norm_21x3[16])
    d_0_20 = _dist_3d(norm_21x3[0], norm_21x3[20])

    return np.array([
        curl_thumb, curl_index, curl_middle, curl_ring, curl_pinky,
        d_8_12, d_12_16, d_16_20, d_8_20, d_4_8,
        d_0_4, d_0_8, d_0_12, d_0_16, d_0_20,
    ], dtype=np.float32)


def extract_78_features(landmarks_21x3: np.ndarray) -> np.ndarray:
    """Gabungkan 63 koordinat ternormalisasi + 15 fitur geometri menjadi vektor 78-dim."""
    norm_21x3 = spatial_normalize_21x3(landmarks_21x3)
    geo_15 = compute_geometric_features(norm_21x3)
    return np.concatenate([norm_21x3.flatten(), geo_15]).astype(np.float32)


def augment_landmarks_3d(landmarks_21x3: np.ndarray, rng: np.random.Generator | None = None) -> np.ndarray:
    """
    Augmentasi 3D ringan pada vektor landmark (diterapkan sebelum menghitung fitur geometri):
      - Rotation jitter ±8° di sumbu X, Y, Z
      - Anisotropic Gaussian noise (lebih besar di sumbu-Z: sigma_z=0.025 vs sigma_xy=0.008)
      - Random scaling ±5% (0.95 - 1.05)
    """
    if rng is None:
        rng = np.random.default_rng()

    theta_x = np.radians(rng.uniform(-8.0, 8.0))
    theta_y = np.radians(rng.uniform(-8.0, 8.0))
    theta_z = np.radians(rng.uniform(-8.0, 8.0))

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


def extract_real_dataset():
    os.makedirs(DATA_DIR, exist_ok=True)

    print("=" * 68)
    print("FRETMASTER STEP 1: EKSTRAKSI 21 LANDMARK + 15 FITUR CURL/JARAK (78 FITUR)")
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
                feat_78 = extract_78_features(lms_21x3)
                records.append(feat_78.tolist() + [chord])
                extracted_count += 1

        print(f"  -> Berhasil mengekstrak {extracted_count} sampel valid untuk chord {chord}")

    columns = [f"feat_{i}" for i in range(TOTAL_FEATURES)] + ["label"]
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
