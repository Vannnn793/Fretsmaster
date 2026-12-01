import 'dart:io';
import 'landmark_feature_extractor.dart';

/// Utilitas Debug untuk merekam vektor fitur 78-dimensi langsung dari kamera HP
/// ke format CSV yang siap digabungkan dengan `ml_pipeline/data/landmarks_dataset.csv`.
class LandmarkDatasetRecorder {
  final List<(List<double>, String)> _rows = [];

  int get totalRecorded => _rows.length;

  int countForLabel(String label) =>
      _rows.where((row) => row.$2 == label).length;

  bool addSample(List<double> featureVector, String chordLabel) {
    if (featureVector.length != LandmarkFeatureExtractor.totalFeatures) {
      return false;
    }
    _rows.add((List<double>.from(featureVector), chordLabel));
    return true;
  }

  void clear() => _rows.clear();

  /// Menghasilkan string CSV dengan header `feat_0..feat_77,label`.
  String toCsv() {
    final buf = StringBuffer();
    final headers = [
      for (var i = 0; i < LandmarkFeatureExtractor.totalFeatures; i++) 'feat_$i',
      'label',
    ];
    buf.writeln(headers.join(','));

    for (final (vec, label) in _rows) {
      final vals = vec.map((v) => v.toStringAsFixed(6)).join(',');
      buf.writeln('$vals,$label');
    }
    return buf.toString();
  }

  /// Menyimpan CSV ke penyimpanan lokal sementara aplikasi dan mengembalikan path file-nya.
  Future<String> saveToLocalCsv() async {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final file = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}fretmaster_landmarks_$ts.csv',
    );
    await file.writeAsString(toCsv());
    return file.path;
  }
}
