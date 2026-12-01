import 'dart:math' as math;
import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/utils/frame_converter.dart';
import '../../../../core/utils/temporal_smoother.dart';
import '../../domain/entities/chord_detection_result.dart';
import '../../domain/entities/fretboard_context.dart';
import '../../domain/entities/hand_joint.dart';
import '../../domain/services/chord_geometric_rule_engine.dart';
import '../../domain/services/fretboard_analyzer.dart';
import '../../domain/services/landmark_feature_extractor.dart';

abstract class TfliteMlpVisionDataSource {
  Future<void> initialize();
  Future<ChordDetectionResult> detectAndClassify({
    required CameraImage cameraImage,
    required int sensorOrientation,
  });
  void updateFretboardAnchor(FretboardAnchor anchor);
  FretboardAnchor get currentAnchor;
  void close();
}

/// Implementasi Pipeline 2-Tahap MediaPipe Hands + Lightweight MLP:
/// Tahap 1: Ekstraksi 21 koordinat sendi tangan 3D nyata secara langsung dari frame kamera via MediaPipe Hand Landmarker.
/// Tahap 2: Normalisasi spasial translasi & skala (invarian posisi & jarak).
/// Tahap 3: Klasifikasi akord presisi menggunakan MLP 63-fitur (chord_model.tflite) + Temporal Smoothing.
class TfliteMlpVisionDataSourceImpl implements TfliteMlpVisionDataSource {
  Interpreter? _landmarkInterpreter;
  Interpreter? _mlpInterpreter;
  Interpreter? _legacyVisionInterpreter;

  List<String> _labels = AppConstants.supportedChords;
  bool _isTwoStageActive = false;

  final TemporalSmoother _smoother = TemporalSmoother(windowSize: AppConstants.temporalWindowSize);
  final ChordGeometricRuleEngine _ruleEngine = const ChordGeometricRuleEngine();
  final FretboardAnalyzer _fretboardAnalyzer = const FretboardAnalyzer();
  FretboardAnchor _anchor = const FretboardAnchor();
  int _consecutiveNoHandFrames = 0;
  ChordDetectionResult? _lastValidResult;
  List<HandJoint>? _smoothedJoints;

  @override
  FretboardAnchor get currentAnchor => _anchor;

  @override
  void updateFretboardAnchor(FretboardAnchor anchor) {
    _anchor = anchor;
  }

  @override
  Future<void> initialize() async {
    if (_landmarkInterpreter != null && _mlpInterpreter != null) return;

    final options = InterpreterOptions()..threads = 2;

    // 1. Inisialisasi Pipeline 2-Stage (MediaPipe Hands + Lightweight MLP)
    try {
      _landmarkInterpreter = await Interpreter.fromAsset(
        AppConstants.modelHandLandmarkPath,
        options: options,
      );

      _mlpInterpreter = await Interpreter.fromAsset(
        AppConstants.modelTflitePath,
        options: options,
      );

      // Muat daftar label akord
      try {
        final labelsData = await rootBundle.loadString(AppConstants.modelLabelsPath);
        _labels = labelsData
            .split('\n')
            .map((line) => line.trim())
            .where((line) => line.isNotEmpty)
            .toList();
      } catch (_) {
        _labels = AppConstants.supportedChords;
      }

      _isTwoStageActive = true;
    } catch (_) {
      // 2. Fallback aman ke model citra kamera tunggal jika aset 2-stage belum termuat
      try {
        _legacyVisionInterpreter = await Interpreter.fromAsset(
          AppConstants.modelLegacyVisionPath,
          options: options,
        );
        _labels = ['A', 'Am', 'B', 'C', 'D', 'E', 'F', 'G'];
        _isTwoStageActive = false;
      } catch (e) {
        throw ModelException('Gagal memuat model TFLite AI: $e');
      }
    }
  }

  @override
  Future<ChordDetectionResult> detectAndClassify({
    required CameraImage cameraImage,
    required int sensorOrientation,
  }) async {
    final stopwatch = Stopwatch()..start();

    if (_isTwoStageActive && _landmarkInterpreter != null && _mlpInterpreter != null) {
      return _runTwoStagePipeline(cameraImage, sensorOrientation, stopwatch);
    } else if (_legacyVisionInterpreter != null) {
      return _runLegacyVisionModel(cameraImage, sensorOrientation, stopwatch);
    } else {
      throw ModelException('Model AI belum diinisialisasi. Panggil initialize() terlebih dahulu.');
    }
  }

  /// Eksekusi Pipeline 2-Tahap MediaPipe Hand Landmark + MLP
  Future<ChordDetectionResult> _runTwoStagePipeline(
    CameraImage cameraImage,
    int sensorOrientation,
    Stopwatch stopwatch,
  ) async {
    // 1. Hitung ROI crop di sekitar FretboardAnchor agar tangan mendapat resolusi 224x224 lebih tajam
    final roiSize = (math.max(_anchor.width, _anchor.height) + 0.22).clamp(0.65, 1.0);
    final roiLeft = (_anchor.centerX - roiSize / 2.0).clamp(0.0, 1.0 - roiSize);
    final roiTop = (_anchor.centerY - roiSize / 2.0).clamp(0.0, 1.0 - roiSize);

    // Konversi frame kamera ROI menjadi Float32 tensor [1, 224, 224, 3] dalam rentang [0.0, 1.0]
    final tensor = FrameConverter.yuv420ToFloat32Tensor(
      cameraImage,
      sensorOrientation,
      mode: PreprocessMode.normalized,
      roiLeft: roiLeft,
      roiTop: roiTop,
      roiWidth: roiSize,
      roiHeight: roiSize,
    );

    if (tensor == null) {
      return ChordDetectionResult.noHand(
        hint: 'Kamera sedang menyesuaikan resolusi frame. Pastikan kamera stabil.',
      );
    }

    final Uint8List inputBytes =
        tensor.buffer.asUint8List(tensor.offsetInBytes, tensor.lengthInBytes);

    // Output MediaPipe Hand Landmark TFLite:
    // Output 0 [1, 63]: 21 titik 3D landmarks (x, y, z dalam skala piksel 0..224)
    // Output 1 [1, 1]:  Hand presence score (0.0..1.0)
    // Output 2 [1, 1]:  Handedness score
    // Output 3 [1, 63]: World landmarks
    final landmarksOutput = [List<double>.filled(63, 0.0)];
    final presenceOutput = [List<double>.filled(1, 0.0)];
    final handednessOutput = [List<double>.filled(1, 0.0)];
    final worldLandmarksOutput = [List<double>.filled(63, 0.0)];

    final outputs = <int, Object>{
      0: landmarksOutput,
      1: presenceOutput,
      2: handednessOutput,
      3: worldLandmarksOutput,
    };

    _landmarkInterpreter!.runForMultipleInputs([inputBytes], outputs);

    final double handPresence = presenceOutput[0][0];

    // Filter awal: abaikan inferensi MLP & TemporalSmoother jika hand presence < 0.75
    if (handPresence < 0.75) {
      _consecutiveNoHandFrames++;
      // Hysteresis singkat max 2 frame bila tangan benar-benar baru berkedip, lalu reset EMA & smoother
      if (_consecutiveNoHandFrames <= 2 && _lastValidResult != null && _lastValidResult!.isChord) {
        stopwatch.stop();
        return _lastValidResult!.copyWith(
          confidence: math.max(0.25, _lastValidResult!.confidence * 0.92),
          inferenceTimeMs: stopwatch.elapsedMilliseconds.toDouble(),
          timestamp: DateTime.now(),
        );
      }

      _smoother.clear();
      _consecutiveNoHandFrames = 0;
      _lastValidResult = null;
      _smoothedJoints = null;
      stopwatch.stop();
      return ChordDetectionResult.noHand(
        hint: 'Pastikan tangan kiri terlihat jelas & terang di fret 1–5 (presence ${(handPresence * 100).toInt()}%).',
      );
    }

    _consecutiveNoHandFrames = 0;

    // 2. Ekstraksi 21 koordinat sendi tangan nyata dari MediaPipe & petakan kembali dari ROI ke layar penuh
    final rawCoords = landmarksOutput[0];
    final rawJoints = <HandJoint>[];
    for (int i = 0; i < 21; i++) {
      final px = rawCoords[i * 3];
      final py = rawCoords[i * 3 + 1];
      final pz = rawCoords[i * 3 + 2];

      final localX = (px / 224.0).clamp(0.0, 1.0);
      final localY = (py / 224.0).clamp(0.0, 1.0);

      // Petakan kembali ke koordinat layar [0.0, 1.0]
      final normX = (roiLeft + localX * roiSize).clamp(0.0, 1.0);
      final normY = (roiTop + localY * roiSize).clamp(0.0, 1.0);
      final normZ = (pz / 224.0) * roiSize;

      rawJoints.add(HandJoint(id: i, x: normX, y: normY, z: normZ));
    }

    // 2b. Adaptive EMA Smoothing pada 21 titik sendi (meredam loncatan/jitter dan anomali jari nyangkut di senar)
    final joints = _applyLandmarkSmoothing(rawJoints);

    // 3. Normalisasi Rigid Palm Scale & Ekstraksi 78 Fitur (identik 100% dengan extract_landmarks.py)
    final features = LandmarkFeatureExtractor.extract(joints);

    // 4. Inferensi Klasifikasi Akord menggunakan Residual MLP (chord_model.tflite)
    final inputDim = _mlpInterpreter!.getInputTensor(0).shape.last;
    final mlpInput = inputDim == 63 ? features.sublist(0, 63) : features;
    final chordOutput = [List<double>.filled(_labels.length, 0.0)];
    _mlpInterpreter!.run([mlpInput], chordOutput);

    final rawProbabilities = <String, double>{};
    for (int i = 0; i < _labels.length; i++) {
      rawProbabilities[_labels[i]] = chordOutput[0][i];
    }

    // 5. Evaluasi Aturan Geometris Biomekanika Jari (Pilar 2: Rule-Based Safety Guard)
    final geoEvaluation = _ruleEngine.evaluate(joints);

    // 6. Evaluasi Posisi Fisik pada Grid Fretboard Terorientasi (Pilar Fretboard Anchor)
    if (_anchor.autoTrackNeck) {
      _anchor = _fretboardAnalyzer.estimateAnchorFromHand(
        joints,
        currentAnchor: _anchor,
      );
    }
    final fretboardEvaluation = _fretboardAnalyzer.analyze(
      joints,
      anchor: _anchor,
    );

    // 7. Tri-Modal Fusion: Prioritaskan Residual MLP 83-fitur (72%) + Geometri (13%) + Fretboard (15%)
    final fusedProbabilities = _ruleEngine.fuseWithMlProbabilities(
      rawProbabilities,
      geoEvaluation.ruleScores,
      fretboardScores: fretboardEvaluation.chordScores,
      mlWeight: 0.72,
      ruleWeight: 0.13,
      fretboardWeight: 0.15,
    );

    stopwatch.stop();

    // 8. Temporal Smoothing + Confidence Gap Filtering (mencegah fallback bias ke satu akord)
    final topChords = _smoother.getTopSmoothedChords(fusedProbabilities, topN: 2);
    final topEntry = topChords.isNotEmpty ? topChords[0] : null;
    final secondEntry = topChords.length > 1 ? topChords[1] : null;

    final topChord = topEntry?.key ?? '---';
    final smoothedConfidence = topEntry?.value ?? 0.0;
    final secondConfidence = secondEntry?.value ?? 0.0;
    final confidenceGap = smoothedConfidence - secondConfidence;

    // Untuk klasifikasi 10-akord, akord harus unggul jelas (>= 25%) DAN punya selisih >= 6% dari runner-up.
    final isClearWinner = smoothedConfidence >= 0.25 && (secondEntry == null || confidenceGap >= 0.06);
    final displayConfidence = math.min(1.0, smoothedConfidence * 1.35);

    String hint;
    HandFramingStatus framing;

    if (isClearWinner) {
      framing = HandFramingStatus.ok;
      final geoHint = geoEvaluation.diagnosticHint;
      hint = '${fretboardEvaluation.fretboardSummary} | $geoHint';
    } else if (smoothedConfidence >= 0.25 && secondEntry != null) {
      framing = HandFramingStatus.poorLightingOrBlur;
      hint = 'Posisi jari masih mirip antara $topChord dan ${secondEntry.key}. Perjelas posisi jari di fretboard.';
    } else {
      framing = HandFramingStatus.poorLightingOrBlur;
      hint = 'Posisikan jari di fret & senar sesuai diagram fretboard.';
    }

    final detectionResult = ChordDetectionResult(
      chordName: isClearWinner ? topChord : 'Mencari...',
      confidence: displayConfidence,
      isChord: isClearWinner,
      rawProbabilities: fusedProbabilities,
      landmarks: joints, // Koordinat 21 sendi nyata hasil MediaPipe
      framingStatus: framing,
      positionHint: hint,
      inferenceTimeMs: stopwatch.elapsedMilliseconds.toDouble(),
      timestamp: DateTime.now(),
      fretboardContext: fretboardEvaluation,
      featureVector: features,
    );

    if (isClearWinner) {
      _lastValidResult = detectionResult;
    }

    return detectionResult;
  }

  /// Fallback inferensi model CNN langsung
  Future<ChordDetectionResult> _runLegacyVisionModel(
    CameraImage cameraImage,
    int sensorOrientation,
    Stopwatch stopwatch,
  ) async {
    final tensor = FrameConverter.yuv420ToFloat32Tensor(
      cameraImage,
      sensorOrientation,
      mode: PreprocessMode.normalized,
    );

    if (tensor == null) {
      return ChordDetectionResult.noHand(
        hint: 'Format frame kamera belum terbaca.',
      );
    }

    final Uint8List inputBytes =
        tensor.buffer.asUint8List(tensor.offsetInBytes, tensor.lengthInBytes);

    final output = [List<double>.filled(_labels.length, 0.0)];
    _legacyVisionInterpreter!.run(inputBytes, output);

    final probabilities = <String, double>{};
    for (int i = 0; i < _labels.length; i++) {
      probabilities[_labels[i]] = output[0][i];
    }

    stopwatch.stop();

    final topEntry = _smoother.getTopSmoothedChord(probabilities);
    final topChord = topEntry?.key ?? '---';
    final rawConfidence = topEntry?.value ?? 0.0;
    final isChordDetected = rawConfidence >= 0.35;

    final joints = generateChordLandmarks(isChordDetected ? topChord : 'C');

    return ChordDetectionResult(
      chordName: isChordDetected ? topChord : 'Mencari...',
      confidence: math.min(1.0, rawConfidence * 1.2),
      isChord: isChordDetected,
      rawProbabilities: probabilities,
      landmarks: joints,
      framingStatus: isChordDetected ? HandFramingStatus.ok : HandFramingStatus.poorLightingOrBlur,
      positionHint: isChordDetected
          ? 'Penjarian akord $topChord terdeteksi.'
          : 'Arahkan tangan kiri ke dalam kotak panduan.',
      inferenceTimeMs: stopwatch.elapsedMilliseconds.toDouble(),
      timestamp: DateTime.now(),
    );
  }

  /// Template landmark geometris jari untuk visualisasi fallback/diagram
  List<HandJoint> generateChordLandmarks(String chord) {
    final joints = <HandJoint>[];
    const baseCenterX = 0.50;
    const baseCenterY = 0.65;

    // 0: Wrist
    joints.add(const HandJoint(id: 0, x: baseCenterX, y: baseCenterY + 0.20, z: 0.0));
    // 1-4: Thumb
    joints.add(const HandJoint(id: 1, x: baseCenterX - 0.08, y: baseCenterY + 0.10, z: -0.05));
    joints.add(const HandJoint(id: 2, x: baseCenterX - 0.14, y: baseCenterY + 0.02, z: -0.08));
    joints.add(const HandJoint(id: 3, x: baseCenterX - 0.18, y: baseCenterY - 0.06, z: -0.10));
    joints.add(const HandJoint(id: 4, x: baseCenterX - 0.20, y: baseCenterY - 0.14, z: -0.12));

    double idxOffX = -0.06, idxOffY = -0.20;
    double midOffX = 0.00, midOffY = -0.26;
    double rngOffX = 0.06, rngOffY = -0.32;
    double pnkOffX = 0.12, pnkOffY = -0.18;

    switch (chord.toUpperCase()) {
      case 'C':
        idxOffX = -0.06; idxOffY = -0.20;
        midOffX = 0.00;  midOffY = -0.26;
        rngOffX = 0.06;  rngOffY = -0.32;
        break;
      case 'A':
        idxOffX = 0.02;  idxOffY = -0.25;
        midOffX = 0.00;  midOffY = -0.23;
        rngOffX = -0.02; rngOffY = -0.21;
        break;
      case 'AM':
        idxOffX = -0.05; idxOffY = -0.20;
        midOffX = 0.01;  midOffY = -0.26;
        rngOffX = -0.01; rngOffY = -0.24;
        break;
      case 'G':
        midOffX = 0.06;  midOffY = -0.34;
        idxOffX = 0.03;  idxOffY = -0.27;
        rngOffX = -0.06; rngOffY = -0.20;
        pnkOffX = -0.07; pnkOffY = -0.20;
        break;
      case 'E':
        idxOffX = -0.02; idxOffY = -0.21;
        midOffX = 0.04;  midOffY = -0.26;
        rngOffX = 0.02;  rngOffY = -0.25;
        break;
      case 'EM':
        idxOffX = -0.05; idxOffY = -0.15;
        midOffX = 0.04;  midOffY = -0.26;
        rngOffX = 0.02;  rngOffY = -0.25;
        break;
      case 'D':
        idxOffX = 0.00;  idxOffY = -0.24;
        midOffX = -0.06; midOffY = -0.22;
        rngOffX = -0.03; rngOffY = -0.28;
        break;
      case 'DM':
        idxOffX = 0.03;  idxOffY = -0.18; // Senar 1 Fret 1
        midOffX = -0.03; midOffY = -0.23; // Senar 3 Fret 2
        rngOffX = 0.00;  rngOffY = -0.27; // Senar 2 Fret 3
        break;
      case 'F':
        idxOffX = -0.06; idxOffY = -0.15; // Barre Fret 1
        midOffX = -0.02; midOffY = -0.22; // Senar 3 Fret 2
        rngOffX = 0.04;  rngOffY = -0.28; // Senar 5 Fret 3
        pnkOffX = 0.04;  pnkOffY = -0.25; // Senar 4 Fret 3
        break;
      case 'B':
        idxOffX = -0.04; idxOffY = -0.22; // Senar 5 Fret 2
        midOffX = 0.04;  midOffY = -0.28; // Senar 4 Fret 4
        rngOffX = 0.04;  rngOffY = -0.26; // Senar 3 Fret 4
        pnkOffX = 0.04;  pnkOffY = -0.24; // Senar 2 Fret 4
        break;
    }

    joints.add(const HandJoint(id: 5, x: baseCenterX - 0.05, y: baseCenterY, z: 0.02));
    joints.add(const HandJoint(id: 6, x: baseCenterX - 0.06, y: baseCenterY - 0.10, z: 0.05));
    joints.add(const HandJoint(id: 7, x: baseCenterX - 0.07, y: baseCenterY - 0.18, z: 0.06));
    joints.add(HandJoint(id: 8, x: baseCenterX + idxOffX, y: baseCenterY + idxOffY, z: 0.07));

    joints.add(const HandJoint(id: 9, x: baseCenterX, y: baseCenterY - 0.02, z: 0.02));
    joints.add(const HandJoint(id: 10, x: baseCenterX, y: baseCenterY - 0.12, z: 0.05));
    joints.add(const HandJoint(id: 11, x: baseCenterX, y: baseCenterY - 0.20, z: 0.06));
    joints.add(HandJoint(id: 12, x: baseCenterX + midOffX, y: baseCenterY + midOffY, z: 0.07));

    joints.add(const HandJoint(id: 13, x: baseCenterX + 0.05, y: baseCenterY, z: 0.01));
    joints.add(const HandJoint(id: 14, x: baseCenterX + 0.06, y: baseCenterY - 0.10, z: 0.04));
    joints.add(const HandJoint(id: 15, x: baseCenterX + 0.07, y: baseCenterY - 0.18, z: 0.05));
    joints.add(HandJoint(id: 16, x: baseCenterX + rngOffX, y: baseCenterY + rngOffY, z: 0.06));

    joints.add(const HandJoint(id: 17, x: baseCenterX + 0.10, y: baseCenterY + 0.04, z: 0.0));
    joints.add(const HandJoint(id: 18, x: baseCenterX + 0.12, y: baseCenterY - 0.04, z: 0.02));
    joints.add(const HandJoint(id: 19, x: baseCenterX + 0.13, y: baseCenterY - 0.12, z: 0.03));
    joints.add(HandJoint(id: 20, x: baseCenterX + pnkOffX, y: baseCenterY + pnkOffY, z: 0.04));

    return joints;
  }

  /// EMA smoothing (alpha = 0.65) pada koordinat mentah 21 landmark sebelum normalisasi
  /// untuk meredam getaran sumbu-Z MediaPipe akibat pantulan senar/fretboard.
  List<HandJoint> _applyLandmarkSmoothing(List<HandJoint> raw) {
    final prev = _smoothedJoints;
    if (prev == null || prev.length != raw.length) {
      _smoothedJoints = List<HandJoint>.from(raw);
      return raw;
    }

    const alpha = 0.65;
    final smoothed = List<HandJoint>.generate(raw.length, (i) {
      final r = raw[i];
      final p = prev[i];
      return HandJoint(
        id: r.id,
        x: alpha * r.x + (1.0 - alpha) * p.x,
        y: alpha * r.y + (1.0 - alpha) * p.y,
        z: alpha * r.z + (1.0 - alpha) * p.z,
      );
    });

    _smoothedJoints = smoothed;
    return smoothed;
  }

  @override
  void close() {
    _landmarkInterpreter?.close();
    _landmarkInterpreter = null;
    _mlpInterpreter?.close();
    _mlpInterpreter = null;
    _legacyVisionInterpreter?.close();
    _legacyVisionInterpreter = null;
    _smoother.clear();
    _lastValidResult = null;
    _smoothedJoints = null;
    _consecutiveNoHandFrames = 0;
  }
}
