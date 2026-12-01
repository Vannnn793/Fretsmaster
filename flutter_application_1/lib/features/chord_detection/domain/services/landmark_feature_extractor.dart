import 'dart:math' as math;
import '../entities/hand_joint.dart';

/// Ekstraktor Fitur Geometri & Normalisasi Spasial Rigid (78 Fitur):
/// 100% identik dengan `extract_landmarks.py` pada pipeline training Python:
///   - [0..62]  : 21 titik koordinat 3D ternormalisasi (Wrist 0 origin + Rigid Palm Scale)
///   - [63..67] : 5 Curl Ratio jari (jempol, telunjuk, tengah, manis, kelingking)
///   - [68..72] : 5 Jarak Euclidean 3D antar-ujung jari (8-12, 12-16, 16-20, 8-20, 4-8)
///   - [73..77] : 5 Jarak Euclidean 3D ujung jari ke Wrist 0 (0-4, 0-8, 0-12, 0-16, 0-20)
class LandmarkFeatureExtractor {
  LandmarkFeatureExtractor._();

  static const int totalFeatures = 78;

  static double _norm3D(double x, double y, double z) =>
      math.sqrt(x * x + y * y + z * z);

  static double _dist3D(List<double> a, List<double> b) =>
      _norm3D(a[0] - b[0], a[1] - b[1], a[2] - b[2]);

  static double _curlRatio(
    List<List<double>> pts,
    int mcp,
    int pip,
    int dip,
    int tip,
  ) {
    final direct = _dist3D(pts[tip], pts[mcp]);
    final path = _dist3D(pts[pip], pts[mcp]) +
        _dist3D(pts[dip], pts[pip]) +
        _dist3D(pts[tip], pts[dip]);
    return direct / (path + 1e-6);
  }

  /// Menghasilkan vektor 78 fitur dari 21 titik [HandJoint].
  static List<double> extract(List<HandJoint> joints) {
    if (joints.length < 21) {
      return List<double>.filled(totalFeatures, 0.0);
    }

    final wrist = joints[0];
    final translated = List<List<double>>.generate(21, (i) {
      return [
        joints[i].x - wrist.x,
        joints[i].y - wrist.y,
        joints[i].z - wrist.z,
      ];
    });

    // Rigid Palm Scale: rata-rata jarak Wrist (0) ke 4 pangkal jari (MCP 5, 9, 13, 17)
    final palmScale = (_norm3D(translated[5][0], translated[5][1], translated[5][2]) +
            _norm3D(translated[9][0], translated[9][1], translated[9][2]) +
            _norm3D(translated[13][0], translated[13][1], translated[13][2]) +
            _norm3D(translated[17][0], translated[17][1], translated[17][2])) /
        4.0;

    double scale = palmScale;
    if (scale < 1e-4) {
      double maxDist = 0.0;
      for (final t in translated) {
        final d = _norm3D(t[0], t[1], t[2]);
        if (d > maxDist) maxDist = d;
      }
      scale = maxDist;
    }
    if (scale < 1e-4) scale = 1.0;

    final norm21 = List<List<double>>.generate(21, (i) {
      return [
        translated[i][0] / scale,
        translated[i][1] / scale,
        translated[i][2] / scale,
      ];
    });

    final features = List<double>.filled(totalFeatures, 0.0);
    for (int i = 0; i < 21; i++) {
      features[i * 3] = norm21[i][0];
      features[i * 3 + 1] = norm21[i][1];
      features[i * 3 + 2] = norm21[i][2];
    }

    // 5 Curl Ratios
    features[63] = _curlRatio(norm21, 1, 2, 3, 4);
    features[64] = _curlRatio(norm21, 5, 6, 7, 8);
    features[65] = _curlRatio(norm21, 9, 10, 11, 12);
    features[66] = _curlRatio(norm21, 13, 14, 15, 16);
    features[67] = _curlRatio(norm21, 17, 18, 19, 20);

    // 5 Inter-fingertip Euclidean distances
    features[68] = _dist3D(norm21[8], norm21[12]);
    features[69] = _dist3D(norm21[12], norm21[16]);
    features[70] = _dist3D(norm21[16], norm21[20]);
    features[71] = _dist3D(norm21[8], norm21[20]);
    features[72] = _dist3D(norm21[4], norm21[8]);

    // 5 Wrist-to-tip Euclidean distances
    features[73] = _dist3D(norm21[0], norm21[4]);
    features[74] = _dist3D(norm21[0], norm21[8]);
    features[75] = _dist3D(norm21[0], norm21[12]);
    features[76] = _dist3D(norm21[0], norm21[16]);
    features[77] = _dist3D(norm21[0], norm21[20]);

    return features;
  }
}
