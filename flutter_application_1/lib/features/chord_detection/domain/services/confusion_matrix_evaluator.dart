import '../../../../core/constants/app_constants.dart';

/// Rekaman satu sampel uji kamera secara real-time.
class EvaluationSample {
  final String actualChord;
  final String predictedChord;
  final double inferenceTimeMs;
  final DateTime timestamp;

  const EvaluationSample({
    required this.actualChord,
    required this.predictedChord,
    required this.inferenceTimeMs,
    required this.timestamp,
  });

  bool get isCorrect => actualChord == predictedChord;
}

/// Metrik klasifikasi per kelas chord.
class ClassEvaluationMetrics {
  final String chordName;
  final int truePositives;
  final int falsePositives;
  final int falseNegatives;
  final int support;
  final double precision;
  final double recall;
  final double f1Score;

  const ClassEvaluationMetrics({
    required this.chordName,
    required this.truePositives,
    required this.falsePositives,
    required this.falseNegatives,
    required this.support,
    required this.precision,
    required this.recall,
    required this.f1Score,
  });
}

/// Hasil agregasi evaluasi & confusion matrix untuk laporan pengujian perangkat.
class ConfusionMatrixReport {
  final List<String> actualLabels;
  final List<String> predictedLabels;
  final Map<String, Map<String, int>> matrix;
  final Map<String, ClassEvaluationMetrics> perClassMetrics;
  final int totalSamples;
  final int totalCorrect;
  final double overallAccuracy;
  final double macroPrecision;
  final double macroRecall;
  final double macroF1;
  final double averageInferenceTimeMs;
  final double estimatedFps;

  const ConfusionMatrixReport({
    required this.actualLabels,
    required this.predictedLabels,
    required this.matrix,
    required this.perClassMetrics,
    required this.totalSamples,
    required this.totalCorrect,
    required this.overallAccuracy,
    required this.macroPrecision,
    required this.macroRecall,
    required this.macroF1,
    required this.averageInferenceTimeMs,
    required this.estimatedFps,
  });
}

/// Evaluator Confusion Matrix Real-Time:
/// Mencatat pasangan (Ground Truth, Prediksi Sistem) selama pengujian langsung di HP,
/// menghitung metrik Accuracy/Precision/Recall/F1, rata-rata latensi & FPS,
/// serta mengekspor tabel siap salin (Markdown & CSV).
class ConfusionMatrixEvaluator {
  static const String unknownLabel = 'Ragu/NoHand';

  final List<String> classes;
  final List<EvaluationSample> _samples = [];

  ConfusionMatrixEvaluator({List<String>? classes})
      : classes = classes ?? AppConstants.supportedChords;

  List<EvaluationSample> get samples => List.unmodifiable(_samples);
  int get totalSamples => _samples.length;

  /// Normalisasi nama prediksi agar sesuai kolom matriks (10 chord + Ragu/NoHand).
  String normalizePrediction(String rawPredicted, {required bool isChordDetected}) {
    if (!isChordDetected || !classes.contains(rawPredicted)) {
      return unknownLabel;
    }
    return rawPredicted;
  }

  /// Catat satu sampel pengujian.
  void recordSample({
    required String actualChord,
    required String rawPredictedChord,
    required bool isChordDetected,
    required double inferenceTimeMs,
  }) {
    if (!classes.contains(actualChord)) return;
    final normalizedPred = normalizePrediction(
      rawPredictedChord,
      isChordDetected: isChordDetected,
    );
    _samples.add(
      EvaluationSample(
        actualChord: actualChord,
        predictedChord: normalizedPred,
        inferenceTimeMs: inferenceTimeMs,
        timestamp: DateTime.now(),
      ),
    );
  }

  /// Hitung jumlah sampel yang sudah direkam untuk chord tertentu.
  int countForActual(String chord) {
    return _samples.where((s) => s.actualChord == chord).length;
  }

  void clear() => _samples.clear();

  void clearChord(String chord) {
    _samples.removeWhere((s) => s.actualChord == chord);
  }

  /// Bangun laporan Confusion Matrix dan metrik lengkap.
  ConfusionMatrixReport buildReport() {
    final predictedCols = [...classes, unknownLabel];
    final matrix = <String, Map<String, int>>{};
    for (final actual in classes) {
      matrix[actual] = {for (final pred in predictedCols) pred: 0};
    }

    int totalCorrect = 0;
    double totalLatency = 0.0;

    for (final sample in _samples) {
      matrix[sample.actualChord]?[sample.predictedChord] =
          (matrix[sample.actualChord]?[sample.predictedChord] ?? 0) + 1;
      if (sample.isCorrect) totalCorrect++;
      totalLatency += sample.inferenceTimeMs;
    }

    final perClass = <String, ClassEvaluationMetrics>{};
    double sumPrec = 0.0;
    double sumRec = 0.0;
    double sumF1 = 0.0;
    int activeClasses = 0;

    for (final chord in classes) {
      final tp = matrix[chord]![chord] ?? 0;
      int fn = 0;
      for (final col in predictedCols) {
        if (col != chord) fn += matrix[chord]![col] ?? 0;
      }
      int fp = 0;
      for (final row in classes) {
        if (row != chord) fp += matrix[row]![chord] ?? 0;
      }
      final support = tp + fn;
      final precision = (tp + fp) > 0 ? tp / (tp + fp) : 0.0;
      final recall = (tp + fn) > 0 ? tp / (tp + fn) : 0.0;
      final f1 = (precision + recall) > 0
          ? 2.0 * precision * recall / (precision + recall)
          : 0.0;

      perClass[chord] = ClassEvaluationMetrics(
        chordName: chord,
        truePositives: tp,
        falsePositives: fp,
        falseNegatives: fn,
        support: support,
        precision: precision,
        recall: recall,
        f1Score: f1,
      );

      if (support > 0) {
        sumPrec += precision;
        sumRec += recall;
        sumF1 += f1;
        activeClasses++;
      }
    }

    final total = _samples.length;
    final avgLatency = total > 0 ? totalLatency / total : 0.0;
    final fps = avgLatency > 0.1 ? 1000.0 / avgLatency : 0.0;

    return ConfusionMatrixReport(
      actualLabels: classes,
      predictedLabels: predictedCols,
      matrix: matrix,
      perClassMetrics: perClass,
      totalSamples: total,
      totalCorrect: totalCorrect,
      overallAccuracy: total > 0 ? totalCorrect / total : 0.0,
      macroPrecision: activeClasses > 0 ? sumPrec / activeClasses : 0.0,
      macroRecall: activeClasses > 0 ? sumRec / activeClasses : 0.0,
      macroF1: activeClasses > 0 ? sumF1 / activeClasses : 0.0,
      averageInferenceTimeMs: avgLatency,
      estimatedFps: fps,
    );
  }

  /// Ekspor tabel Confusion Matrix + metrik dalam format Markdown siap tempel ke laporan.
  String toMarkdown() {
    final report = buildReport();
    final buf = StringBuffer();

    buf.writeln('### Hasil Pengujian Real-Time (Perangkat HP)');
    buf.writeln('- **Total Sampel:** ${report.totalSamples}');
    buf.writeln(
        '- **Overall Accuracy:** ${(report.overallAccuracy * 100).toStringAsFixed(2)}% (${report.totalCorrect}/${report.totalSamples})');
    buf.writeln(
        '- **Macro F1-Score:** ${report.macroF1.toStringAsFixed(4)}');
    buf.writeln(
        '- **Rata-rata Waktu Inferensi:** ${report.averageInferenceTimeMs.toStringAsFixed(2)} ms (~${report.estimatedFps.toStringAsFixed(1)} FPS)');
    buf.writeln();

    buf.writeln('#### Confusion Matrix');
    buf.write('| Aktual \\ Prediksi |');
    for (final col in report.predictedLabels) {
      buf.write(' $col |');
    }
    buf.writeln();
    buf.write('| :---: |');
    for (var i = 0; i < report.predictedLabels.length; i++) {
      buf.write(' :---: |');
    }
    buf.writeln();

    for (final actual in report.actualLabels) {
      buf.write('| **$actual** |');
      for (final pred in report.predictedLabels) {
        final count = report.matrix[actual]?[pred] ?? 0;
        buf.write(actual == pred ? ' **$count** |' : ' $count |');
      }
      buf.writeln();
    }

    buf.writeln();
    buf.writeln('#### Metrik Per Kelas');
    buf.writeln('| Kelas | Precision | Recall | F1-Score | Support |');
    buf.writeln('| :---: | :---: | :---: | :---: | :---: |');
    for (final chord in report.actualLabels) {
      final m = report.perClassMetrics[chord]!;
      buf.writeln(
        '| **$chord** | ${m.precision.toStringAsFixed(4)} | ${m.recall.toStringAsFixed(4)} | ${m.f1Score.toStringAsFixed(4)} | ${m.support} |',
      );
    }

    return buf.toString();
  }

  /// Ekspor tabel Confusion Matrix dalam format CSV untuk Excel / Google Sheets.
  String toCsv() {
    final report = buildReport();
    final buf = StringBuffer();
    buf.writeln(['Actual\\Predicted', ...report.predictedLabels].join(','));
    for (final actual in report.actualLabels) {
      final row = [
        actual,
        ...report.predictedLabels.map((pred) => '${report.matrix[actual]?[pred] ?? 0}'),
      ];
      buf.writeln(row.join(','));
    }
    return buf.toString();
  }
}
