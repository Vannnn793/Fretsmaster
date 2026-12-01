import 'package:flutter_test/flutter_test.dart';
import 'package:fretmaster/features/chord_detection/domain/services/confusion_matrix_evaluator.dart';

void main() {
  group('ConfusionMatrixEvaluator Tests', () {
    test('Hanya mencatat frame yang terdeteksi chord dan mengabaikan non-chord', () {
      final evaluator = ConfusionMatrixEvaluator(classes: ['Am', 'C', 'Dm']);

      // 3 Am benar, 1 Am salah terbaca Dm
      for (var i = 0; i < 3; i++) {
        expect(
          evaluator.recordSample(
            actualChord: 'Am',
            rawPredictedChord: 'Am',
            isChordDetected: true,
            inferenceTimeMs: 40.0,
          ),
          true,
        );
      }
      expect(
        evaluator.recordSample(
          actualChord: 'Am',
          rawPredictedChord: 'Dm',
          isChordDetected: true,
          inferenceTimeMs: 40.0,
        ),
        true,
      );

      // 2 C benar
      for (var i = 0; i < 2; i++) {
        evaluator.recordSample(
          actualChord: 'C',
          rawPredictedChord: 'C',
          isChordDetected: true,
          inferenceTimeMs: 50.0,
        );
      }

      // 1 Dm benar, 1 Dm belum terdeteksi ('Mencari...') -> harus diabaikan (false)
      expect(
        evaluator.recordSample(
          actualChord: 'Dm',
          rawPredictedChord: 'Dm',
          isChordDetected: true,
          inferenceTimeMs: 60.0,
        ),
        true,
      );
      expect(
        evaluator.recordSample(
          actualChord: 'Dm',
          rawPredictedChord: 'Mencari...',
          isChordDetected: false,
          inferenceTimeMs: 60.0,
        ),
        false,
      );

      final report = evaluator.buildReport();

      expect(report.totalSamples, 7);
      expect(report.totalCorrect, 6);
      expect(report.predictedLabels, ['Am', 'C', 'Dm']);
      expect(report.overallAccuracy, closeTo(6 / 7, 1e-4));
      expect(report.matrix['Am']!['Am'], 3);
      expect(report.matrix['Am']!['Dm'], 1);

      expect(report.perClassMetrics['Am']!.recall, closeTo(0.75, 1e-4));
      expect(report.perClassMetrics['Am']!.precision, closeTo(1.0, 1e-4));
      expect(report.perClassMetrics['Dm']!.precision, closeTo(0.5, 1e-4));

      // Avg latency: (4*40 + 2*50 + 1*60) / 7 = 320 / 7
      expect(report.averageInferenceTimeMs, closeTo(320.0 / 7.0, 1e-4));
    });

    test('Mengekspor Markdown dan CSV matriks murni tanpa kolom unknown', () {
      final evaluator = ConfusionMatrixEvaluator(classes: ['Am', 'C']);
      evaluator.recordSample(
        actualChord: 'Am',
        rawPredictedChord: 'Am',
        isChordDetected: true,
        inferenceTimeMs: 35.0,
      );

      final md = evaluator.toMarkdown();
      final csv = evaluator.toCsv();

      expect(md.contains('| **Am** | **1** | 0 |'), true);
      expect(md.contains('Ragu/NoHand'), false);
      expect(csv.contains('Actual\\Predicted,Am,C'), true);
      expect(csv.contains('Am,1,0'), true);
    });
  });
}
