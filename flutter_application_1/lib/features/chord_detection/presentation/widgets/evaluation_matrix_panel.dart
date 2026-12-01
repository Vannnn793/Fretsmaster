import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/chord_guide.dart';
import '../../domain/services/confusion_matrix_evaluator.dart';
import '../../domain/services/landmark_dataset_recorder.dart';

/// Katalog bawaan 10 Chord Dasar untuk pemilihan Ground Truth langsung di Scanner.
class BuiltInChordGuides {
  BuiltInChordGuides._();

  static const Map<String, ChordGuide> byName = {
    'A': ChordGuide(
      name: 'A',
      fullName: 'A Mayor',
      notes: 'A - C# - E',
      frets: [-1, 0, 2, 2, 2, 0],
      fingers: [0, 0, 1, 2, 3, 0],
      difficulty: 'Pemula',
      tip: 'Telunjuk, tengah, manis berjejer di fret 2 senar 4, 3, 2.',
      strum: 'Genjreng dari senar 5 ke 1',
    ),
    'Am': ChordGuide(
      name: 'Am',
      fullName: 'A Minor',
      notes: 'A - C - E',
      frets: [-1, 0, 2, 2, 1, 0],
      fingers: [0, 0, 2, 3, 1, 0],
      difficulty: 'Pemula',
      tip: 'Telunjuk di fret 1 senar 2, tengah & manis di fret 2 senar 4 & 3.',
      strum: 'Genjreng dari senar 5 ke 1',
    ),
    'B': ChordGuide(
      name: 'B',
      fullName: 'B Mayor',
      notes: 'B - D# - F#',
      frets: [-1, 2, 4, 4, 4, 2],
      fingers: [0, 1, 2, 3, 4, 1],
      difficulty: 'Menengah',
      tip: 'Telunjuk barre di fret 2, tiga jari lainnya di fret 4 senar 4, 3, 2.',
      strum: 'Genjreng dari senar 5 ke 1',
    ),
    'C': ChordGuide(
      name: 'C',
      fullName: 'C Mayor',
      notes: 'C - E - G',
      frets: [-1, 3, 2, 0, 1, 0],
      fingers: [0, 3, 2, 0, 1, 0],
      difficulty: 'Pemula',
      tip: 'Formasi tangga diagonal: telunjuk F1S2, tengah F2S4, manis F3S5.',
      strum: 'Genjreng dari senar 5 ke 1',
    ),
    'D': ChordGuide(
      name: 'D',
      fullName: 'D Mayor',
      notes: 'D - F# - A',
      frets: [-1, -1, 0, 2, 3, 2],
      fingers: [0, 0, 0, 1, 3, 2],
      difficulty: 'Pemula',
      tip: 'Segitiga di senar bawah: telunjuk F2S3, tengah F2S1, manis F3S2.',
      strum: 'Genjreng dari senar 4 ke 1',
    ),
    'Dm': ChordGuide(
      name: 'Dm',
      fullName: 'D Minor',
      notes: 'D - F - A',
      frets: [-1, -1, 0, 2, 3, 1],
      fingers: [0, 0, 0, 2, 3, 1],
      difficulty: 'Pemula',
      tip: 'Telunjuk F1S1, tengah F2S3, manis F3S2.',
      strum: 'Genjreng dari senar 4 ke 1',
    ),
    'E': ChordGuide(
      name: 'E',
      fullName: 'E Mayor',
      notes: 'E - G# - B',
      frets: [0, 2, 2, 1, 0, 0],
      fingers: [0, 2, 3, 1, 0, 0],
      difficulty: 'Pemula',
      tip: 'Telunjuk F1S3, tengah F2S5, manis F2S4.',
      strum: 'Genjreng semua senar (6 ke 1)',
    ),
    'Em': ChordGuide(
      name: 'Em',
      fullName: 'E Minor',
      notes: 'E - G - B',
      frets: [0, 2, 2, 0, 0, 0],
      fingers: [0, 2, 3, 0, 0, 0],
      difficulty: 'Pemula',
      tip: 'Tengah F2S5, manis F2S4, telunjuk dilepas.',
      strum: 'Genjreng semua senar (6 ke 1)',
    ),
    'F': ChordGuide(
      name: 'F',
      fullName: 'F Mayor',
      notes: 'F - A - C',
      frets: [1, 3, 3, 2, 1, 1],
      fingers: [1, 3, 4, 2, 1, 1],
      difficulty: 'Menengah',
      tip: 'Telunjuk barre di fret 1, tengah F2S3, manis F3S5, kelingking F3S4.',
      strum: 'Genjreng semua senar (6 ke 1)',
    ),
    'G': ChordGuide(
      name: 'G',
      fullName: 'G Mayor',
      notes: 'G - B - D',
      frets: [3, 2, 0, 0, 0, 3],
      fingers: [2, 1, 0, 0, 0, 3],
      difficulty: 'Pemula',
      tip: 'Bentangan lebar: telunjuk F2S5, tengah F3S6, manis F3S1.',
      strum: 'Genjreng semua senar (6 ke 1)',
    ),
  };

  static ChordGuide? get(String name) => byName[name];
}

/// Bottom Sheet untuk memilih Target Chord / Ground Truth langsung dari Scanner.
class TargetChordPickerSheet extends StatelessWidget {
  final String? selectedChordName;
  final ValueChanged<ChordGuide?> onSelected;

  const TargetChordPickerSheet({
    super.key,
    required this.selectedChordName,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(color: AppColors.surfaceBorder, width: 1.5),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.gps_fixed_rounded, color: AppColors.primary, size: 20),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Pilih Target Chord / Ground Truth',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded, color: AppColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Pilih akord yang sedang dimainkan untuk panduan jari & pencatatan ground truth Confusion Matrix.',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _ChordChoiceChip(
                label: 'Mode Bebas',
                selected: selectedChordName == null,
                onTap: () {
                  onSelected(null);
                  Navigator.pop(context);
                },
              ),
              ...AppConstants.supportedChords.map((chord) {
                return _ChordChoiceChip(
                  label: chord,
                  selected: selectedChordName == chord,
                  onTap: () {
                    onSelected(BuiltInChordGuides.get(chord));
                    Navigator.pop(context);
                  },
                );
              }),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChordChoiceChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ChordChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.surfaceBorder,
            width: 1.5,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: selected ? const Color(0xFF1A1200) : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}

/// Panel Kontrol Evaluasi Pengujian HP di bagian bawah Scanner.
class EvaluationControlPanel extends StatelessWidget {
  final ConfusionMatrixEvaluator evaluator;
  final String activeGroundTruth;
  final bool isAutoRecording;
  final int autoRecordedCount;
  final int autoRecordTarget;
  final ValueChanged<String> onGroundTruthChanged;
  final VoidCallback onToggleAutoRecord;
  final VoidCallback onRecordSingleSample;
  final VoidCallback onOpenMatrixModal;
  final VoidCallback onClose;

  const EvaluationControlPanel({
    super.key,
    required this.evaluator,
    required this.activeGroundTruth,
    required this.isAutoRecording,
    required this.autoRecordedCount,
    required this.autoRecordTarget,
    required this.onGroundTruthChanged,
    required this.onToggleAutoRecord,
    required this.onRecordSingleSample,
    required this.onOpenMatrixModal,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.7), width: 1.5),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.analytics_outlined, color: AppColors.primary, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Evaluasi Live (${evaluator.totalSamples} sampel)',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              GestureDetector(
                onTap: onClose,
                child: const Icon(Icons.close_rounded, color: AppColors.textSecondary, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Pilihan Ground Truth cepat (10 chord)
          SizedBox(
            height: 34,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: AppConstants.supportedChords.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, index) {
                final chord = AppConstants.supportedChords[index];
                final count = evaluator.countForActual(chord);
                final selected = chord == activeGroundTruth;
                return GestureDetector(
                  onTap: isAutoRecording ? null : () => onGroundTruthChanged(chord),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: selected ? AppColors.primary : AppColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: selected ? AppColors.primary : AppColors.surfaceBorder,
                      ),
                    ),
                    child: Text(
                      count > 0 ? '$chord ($count)' : chord,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: selected ? const Color(0xFF1A1200) : AppColors.textPrimary,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          // Tombol Rekam Otomatis, Catat 1x, dan Lihat Matriks
          Row(
            children: [
              Expanded(
                flex: 3,
                child: ElevatedButton.icon(
                  onPressed: onToggleAutoRecord,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isAutoRecording ? AppColors.error : AppColors.primary,
                    foregroundColor: isAutoRecording ? Colors.white : const Color(0xFF1A1200),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: Icon(
                    isAutoRecording ? Icons.stop_rounded : Icons.fiber_manual_record_rounded,
                    size: 16,
                  ),
                  label: Text(
                    isAutoRecording
                        ? 'Merekam $autoRecordedCount/$autoRecordTarget'
                        : 'Rekam $autoRecordTarget× ($activeGroundTruth)',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: OutlinedButton(
                  onPressed: isAutoRecording ? null : onRecordSingleSample,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    side: const BorderSide(color: AppColors.surfaceBorder),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text(
                    '+1 Catat',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: OutlinedButton(
                  onPressed: onOpenMatrixModal,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text(
                    'Matriks',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Modal Hasil Confusion Matrix, Precision/Recall/F1, FPS, & Export Markdown/CSV.
class ConfusionMatrixReportSheet extends StatelessWidget {
  final ConfusionMatrixEvaluator evaluator;
  final VoidCallback onClear;

  const ConfusionMatrixReportSheet({
    super.key,
    required this.evaluator,
    required this.onClear,
  });

  void _copyToClipboard(BuildContext context, String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label disalin ke clipboard — siap tempel ke laporan!'),
        backgroundColor: AppColors.success,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final report = evaluator.buildReport();

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          decoration: const BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(
              top: BorderSide(color: AppColors.primary, width: 1.5),
            ),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  const Icon(Icons.grid_on_rounded, color: AppColors.primary, size: 22),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Confusion Matrix & Benchmark HP',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      onClear();
                      Navigator.pop(context);
                    },
                    tooltip: 'Reset semua sampel',
                    icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, color: AppColors.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Ringkasan KPI
              Row(
                children: [
                  _KpiCard(
                    label: 'Akurasi',
                    value: '${(report.overallAccuracy * 100).toStringAsFixed(1)}%',
                  ),
                  const SizedBox(width: 8),
                  _KpiCard(
                    label: 'Macro F1',
                    value: report.macroF1.toStringAsFixed(3),
                  ),
                  const SizedBox(width: 8),
                  _KpiCard(
                    label: 'Latensi',
                    value: '${report.averageInferenceTimeMs.toStringAsFixed(1)} ms',
                  ),
                  const SizedBox(width: 8),
                  _KpiCard(
                    label: 'Est. FPS',
                    value: report.estimatedFps.toStringAsFixed(1),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  children: [
                    const Text(
                      'Matriks Confusion (Baris: Aktual, Kolom: Prediksi)',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        headingRowHeight: 34,
                        dataRowMinHeight: 30,
                        dataRowMaxHeight: 34,
                        columnSpacing: 14,
                        horizontalMargin: 10,
                        border: TableBorder.all(color: AppColors.surfaceBorder),
                        columns: [
                          const DataColumn(
                            label: Text('A \\ P',
                                style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primary)),
                          ),
                          ...report.predictedLabels.map(
                            (p) => DataColumn(
                              label: Text(
                                p,
                                style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary),
                              ),
                            ),
                          ),
                        ],
                        rows: report.actualLabels.map((actual) {
                          return DataRow(
                            cells: [
                              DataCell(Text(
                                actual,
                                style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primary),
                              )),
                              ...report.predictedLabels.map((pred) {
                                final count = report.matrix[actual]?[pred] ?? 0;
                                final isDiag = actual == pred;
                                return DataCell(
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                    decoration: isDiag && count > 0
                                        ? BoxDecoration(
                                            color: AppColors.primary.withValues(alpha: 0.22),
                                            borderRadius: BorderRadius.circular(4),
                                          )
                                        : null,
                                    child: Text(
                                      '$count',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: isDiag ? FontWeight.w800 : FontWeight.w500,
                                        color: count > 0
                                            ? AppColors.textPrimary
                                            : AppColors.textMuted,
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Metrik Per Kelas',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        headingRowHeight: 34,
                        dataRowMinHeight: 30,
                        dataRowMaxHeight: 34,
                        columnSpacing: 18,
                        border: TableBorder.all(color: AppColors.surfaceBorder),
                        columns: const [
                          DataColumn(label: Text('Chord', style: TextStyle(fontSize: 11, color: AppColors.primary, fontWeight: FontWeight.w800))),
                          DataColumn(label: Text('Precision', style: TextStyle(fontSize: 11, color: AppColors.textPrimary, fontWeight: FontWeight.w700))),
                          DataColumn(label: Text('Recall', style: TextStyle(fontSize: 11, color: AppColors.textPrimary, fontWeight: FontWeight.w700))),
                          DataColumn(label: Text('F1', style: TextStyle(fontSize: 11, color: AppColors.textPrimary, fontWeight: FontWeight.w700))),
                          DataColumn(label: Text('Sampel', style: TextStyle(fontSize: 11, color: AppColors.textPrimary, fontWeight: FontWeight.w700))),
                        ],
                        rows: report.actualLabels.map((chord) {
                          final m = report.perClassMetrics[chord]!;
                          return DataRow(cells: [
                            DataCell(Text(chord, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.primary))),
                            DataCell(Text(m.precision.toStringAsFixed(3), style: const TextStyle(fontSize: 11, color: AppColors.textPrimary))),
                            DataCell(Text(m.recall.toStringAsFixed(3), style: const TextStyle(fontSize: 11, color: AppColors.textPrimary))),
                            DataCell(Text(m.f1Score.toStringAsFixed(3), style: const TextStyle(fontSize: 11, color: AppColors.textPrimary))),
                            DataCell(Text('${m.support}', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary))),
                          ]);
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: report.totalSamples == 0
                          ? null
                          : () => _copyToClipboard(context, evaluator.toMarkdown(), 'Tabel Markdown'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: const Color(0xFF1A1200),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: const Text('Copy Markdown', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: report.totalSamples == 0
                          ? null
                          : () => _copyToClipboard(context, evaluator.toCsv(), 'Data CSV'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textPrimary,
                        side: const BorderSide(color: AppColors.surfaceBorder),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.table_chart_outlined, size: 16),
                      label: const Text('Copy CSV', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _KpiCard extends StatelessWidget {
  final String label;
  final String value;

  const _KpiCard({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.surfaceBorder),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

/// Panel Debug (kDebugMode) untuk merekam vektor 78-fitur langsung dari kamera HP ke CSV.
class RecordDatasetPanel extends StatelessWidget {
  final LandmarkDatasetRecorder recorder;
  final String selectedLabel;
  final bool isRecording;
  final int recordedCount;
  final int targetFrames;
  final ValueChanged<String> onLabelChanged;
  final VoidCallback onToggleRecord;
  final VoidCallback onExportCsv;
  final VoidCallback onClear;
  final VoidCallback onClose;

  const RecordDatasetPanel({
    super.key,
    required this.recorder,
    required this.selectedLabel,
    required this.isRecording,
    required this.recordedCount,
    required this.targetFrames,
    required this.onLabelChanged,
    required this.onToggleRecord,
    required this.onExportCsv,
    required this.onClear,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF00E5FF).withValues(alpha: 0.7), width: 1.5),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.dataset_outlined, color: Color(0xFF00E5FF), size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Record Landmark Dataset (${recorder.totalRecorded} baris)',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              IconButton(
                onPressed: isRecording ? null : onClear,
                constraints: const BoxConstraints(),
                padding: const EdgeInsets.only(right: 8),
                icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error, size: 18),
              ),
              GestureDetector(
                onTap: onClose,
                child: const Icon(Icons.close_rounded, color: AppColors.textSecondary, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.surfaceBorder),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: selectedLabel,
                    dropdownColor: AppColors.surface,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                    items: AppConstants.supportedChords.map((c) {
                      final n = recorder.countForLabel(c);
                      return DropdownMenuItem(
                        value: c,
                        child: Text(n > 0 ? '$c ($n)' : c),
                      );
                    }).toList(),
                    onChanged: isRecording
                        ? null
                        : (val) {
                            if (val != null) onLabelChanged(val);
                          },
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: ElevatedButton.icon(
                  onPressed: onToggleRecord,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isRecording ? AppColors.error : const Color(0xFF00E5FF),
                    foregroundColor: isRecording ? Colors.white : Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: Icon(
                    isRecording ? Icons.stop_rounded : Icons.fiber_manual_record_rounded,
                    size: 16,
                  ),
                  label: Text(
                    isRecording
                        ? 'Merekam $recordedCount/$targetFrames'
                        : 'Rekam $targetFrames Frame',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: OutlinedButton.icon(
                  onPressed: recorder.totalRecorded == 0 ? null : onExportCsv,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.share_rounded, size: 15),
                  label: const Text(
                    'CSV',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
