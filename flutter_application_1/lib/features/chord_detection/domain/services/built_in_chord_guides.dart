import '../entities/chord_guide.dart';

/// Katalog bawaan 10 Chord Dasar untuk fallback offline/database kosong
/// serta pemilihan Ground Truth langsung di Scanner.
class BuiltInChordGuides {
  BuiltInChordGuides._();

  static const Map<String, ChordGuide> byName = {
    'A': ChordGuide(
      id: 1,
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
      id: 2,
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
      id: 3,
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
      id: 4,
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
      id: 5,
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
      id: 6,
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
      id: 7,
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
      id: 8,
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
      id: 9,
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
      id: 10,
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

  static List<ChordGuide> get all => byName.values.toList(growable: false);

  static ChordGuide? get(String name) => byName[name];
}
