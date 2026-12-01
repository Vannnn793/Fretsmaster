import 'package:flutter_test/flutter_test.dart';
import 'package:fretmaster/features/chord_detection/domain/entities/hand_joint.dart';
import 'package:fretmaster/features/chord_detection/domain/services/landmark_dataset_recorder.dart';
import 'package:fretmaster/features/chord_detection/domain/services/landmark_feature_extractor.dart';

void main() {
  group('LandmarkFeatureExtractor & DatasetRecorder Tests', () {
    test('Menghasilkan 78 fitur deterministik identik dengan Python extract_78_features', () {
      // Input deterministik 21 titik sendi (sama persis dengan test Python)
      final joints = List<HandJoint>.generate(
        21,
        (i) => HandJoint(
          id: i,
          x: 0.2 + i * 0.015,
          y: 0.8 - (i % 4) * 0.08,
          z: -0.01 * (i % 5),
        ),
      );

      final vec = LandmarkFeatureExtractor.extract(joints);
      expect(vec.length, 78);

      // Wrist (0) harus berada tepat di (0, 0, 0)
      expect(vec[0], 0.0);
      expect(vec[1], 0.0);
      expect(vec[2], 0.0);

      // 5 Curl ratios [63..67] identik dengan output Python extract_78_features
      expect(vec[63], closeTo(0.238618, 1e-5));
      expect(vec[64], closeTo(0.238618, 1e-5));
      expect(vec[65], closeTo(0.227255, 1e-5));
      expect(vec[66], closeTo(0.227255, 1e-5));
      expect(vec[67], closeTo(0.230370, 1e-5));

      // 5 jarak antar-ujung jari [68..72] & 5 jarak ke wrist [73..77] identik dengan Python
      expect(vec[68], closeTo(0.323337, 1e-5));
      expect(vec[71], closeTo(0.970011, 1e-5));
      expect(vec[73], closeTo(0.383315, 1e-5));
      expect(vec[77], closeTo(1.594688, 1e-5));
    });

    test('LandmarkDatasetRecorder menyimpan baris 78-fitur dan mengekspor CSV valid', () {
      final recorder = LandmarkDatasetRecorder();
      final vec = List<double>.filled(78, 0.5);

      expect(recorder.addSample(vec, 'Am'), true);
      expect(recorder.addSample([1.0, 2.0], 'Am'), false); // dimensi salah ditolak
      expect(recorder.totalRecorded, 1);

      final csv = recorder.toCsv();
      expect(csv.startsWith('feat_0,feat_1,'), true);
      expect(csv.contains('feat_77,label'), true);
      expect(csv.contains(',Am'), true);
    });
  });
}
