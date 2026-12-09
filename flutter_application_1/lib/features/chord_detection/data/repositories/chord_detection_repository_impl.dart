import 'package:camera/camera.dart';
import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../domain/entities/chord_detection_result.dart';
import '../../domain/entities/chord_guide.dart';
import '../../domain/entities/fretboard_context.dart';
import '../../domain/repositories/chord_detection_repository.dart';
import '../../domain/services/built_in_chord_guides.dart';
import '../datasources/chord_detection_remote_data_source.dart';
import '../datasources/tflite_mlp_vision_data_source.dart';

class ChordDetectionRepositoryImpl implements ChordDetectionRepository {
  final TfliteMlpVisionDataSource visionDataSource;
  final ChordDetectionRemoteDataSource remoteDataSource;

  ChordDetectionRepositoryImpl({
    required this.visionDataSource,
    required this.remoteDataSource,
  });

  @override
  Future<Either<Failure, void>> initialize() async {
    try {
      await visionDataSource.initialize();
      return const Right(null);
    } catch (e) {
      return Left(ModelLoadFailure('Gagal inisialisasi model MediaPipe MLP: $e'));
    }
  }

  @override
  Future<Either<Failure, ChordDetectionResult>> detectFromFrame({
    required CameraImage cameraImage,
    required int sensorOrientation,
  }) async {
    try {
      final result = await visionDataSource.detectAndClassify(
        cameraImage: cameraImage,
        sensorOrientation: sensorOrientation,
      );
      return Right(result);
    } catch (e) {
      return Left(InferenceFailure('Gagal mendeteksi chord: $e'));
    }
  }

  @override
  void updateFretboardAnchor(FretboardAnchor anchor) {
    visionDataSource.updateFretboardAnchor(anchor);
  }

  @override
  Future<Either<Failure, List<ChordGuide>>> getChordGuides() async {
    try {
      final guides = await remoteDataSource.getChordGuides();
      if (guides.isNotEmpty) {
        return Right(guides);
      }
      // Fallback ke katalog lokal bila backend belum di-seed
      return Right(BuiltInChordGuides.all);
    } catch (_) {
      return Right(BuiltInChordGuides.all);
    }
  }

  @override
  Future<Either<Failure, ChordGuide>> getChordDetail(String name) async {
    try {
      final guide = await remoteDataSource.getChordDetail(name);
      return Right(guide);
    } catch (e) {
      final fallback = BuiltInChordGuides.get(name);
      if (fallback != null) {
        return Right(fallback);
      }
      return Left(ServerFailure('Gagal mengambil detail chord: $e'));
    }
  }

  @override
  void close() {
    visionDataSource.close();
  }
}
