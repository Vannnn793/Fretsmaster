import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../domain/entities/practice_drill.dart';
import '../../domain/entities/practice_log.dart';
import '../../domain/repositories/practice_drill_repository.dart';
import '../datasources/practice_drill_remote_data_source.dart';
import '../models/practice_log_model.dart';

class PracticeDrillRepositoryImpl implements PracticeDrillRepository {
  final PracticeDrillRemoteDataSource remoteDataSource;

  PracticeDrillRepositoryImpl({required this.remoteDataSource});

  static const List<PracticeDrill> _fallbackDrills = [
    PracticeDrill(
      id: 1,
      title: 'Pondasi Transisi Pemula (Em ➔ G)',
      description: 'Latihan dasar dua chord paling populer untuk membangun memori otot jari tangan kiri.',
      chords: ['Em', 'G'],
      targetBpm: 60,
      difficulty: 'Pemula',
    ),
    PracticeDrill(
      id: 2,
      title: 'Progresi Pop Klasik (G ➔ D ➔ Em ➔ C)',
      description: 'Progresi 4 chord paling legendaris yang dipakai di ratusan lagu pop dunia.',
      chords: ['G', 'D', 'Em', 'C'],
      targetBpm: 75,
      difficulty: 'Menengah',
    ),
    PracticeDrill(
      id: 3,
      title: 'Folk & Balada Melankolis (C ➔ G ➔ Am ➔ Em)',
      description: 'Melatih transisi jari manis dan telunjuk antar senar atas dan bawah secara halus.',
      chords: ['C', 'G', 'Am', 'Em'],
      targetBpm: 70,
      difficulty: 'Menengah',
    ),
    PracticeDrill(
      id: 4,
      title: 'Campfire Rock Anthems (E ➔ A ➔ D)',
      description: 'Kombinasi klasik lagu rock akustik dengan pergantian tempo cepat.',
      chords: ['E', 'A', 'D'],
      targetBpm: 85,
      difficulty: 'Menengah',
    ),
  ];

  @override
  Future<Either<Failure, List<PracticeDrill>>> getDrills() async {
    try {
      final drills = await remoteDataSource.getDrills();
      if (drills.isNotEmpty) {
        return Right(drills);
      }
      return const Right(_fallbackDrills);
    } catch (_) {
      return const Right(_fallbackDrills);
    }
  }

  @override
  Future<Either<Failure, PracticeDrill>> getDrillDetail(int id) async {
    try {
      final drill = await remoteDataSource.getDrillDetail(id);
      return Right(drill);
    } catch (e) {
      for (final d in _fallbackDrills) {
        if (d.id == id) return Right(d);
      }
      return Left(ServerFailure('Gagal memuat detail drill: $e'));
    }
  }

  @override
  Future<Either<Failure, List<PracticeLog>>> getPracticeLogs() async {
    try {
      final logs = await remoteDataSource.getPracticeLogs();
      return Right(logs);
    } catch (e) {
      return Left(ServerFailure('Gagal memuat riwayat latihan: $e'));
    }
  }

  @override
  Future<Either<Failure, PracticeLog>> savePracticeLog(PracticeLog log) async {
    try {
      final model = PracticeLogModel(
        drillId: log.drillId,
        chordName: log.chordName,
        accuracy: log.accuracy,
        bpm: log.bpm,
        durationSeconds: log.durationSeconds,
        notes: log.notes,
        createdAt: log.createdAt,
      );
      final saved = await remoteDataSource.savePracticeLog(model);
      return Right(saved);
    } catch (e) {
      return Left(ServerFailure('Gagal menyimpan sesi latihan: $e'));
    }
  }
}
