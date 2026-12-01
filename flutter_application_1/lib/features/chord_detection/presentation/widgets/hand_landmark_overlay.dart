import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/hand_joint.dart';

/// Overlay real-time untuk memvisualisasikan 21 titik sendi & kerangka MediaPipe Hands
/// di atas CameraPreview agar akurasi pelacakan jari terlihat langsung.
class HandLandmarkOverlay extends StatelessWidget {
  final List<HandJoint> landmarks;
  final bool mirrorHorizontal;

  const HandLandmarkOverlay({
    super.key,
    required this.landmarks,
    this.mirrorHorizontal = false,
  });

  @override
  Widget build(BuildContext context) {
    if (landmarks.length < 21) {
      return const SizedBox.shrink();
    }

    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _HandLandmarkPainter(
            landmarks: landmarks,
            mirrorHorizontal: mirrorHorizontal,
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _HandLandmarkPainter extends CustomPainter {
  final List<HandJoint> landmarks;
  final bool mirrorHorizontal;

  static const List<List<int>> _connections = [
    // Ibu jari
    [0, 1], [1, 2], [2, 3], [3, 4],
    // Telunjuk
    [0, 5], [5, 6], [6, 7], [7, 8],
    // Jari tengah
    [0, 9], [9, 10], [10, 11], [11, 12],
    // Jari manis
    [0, 13], [13, 14], [14, 15], [15, 16],
    // Kelingking
    [0, 17], [17, 18], [18, 19], [19, 20],
    // Jembatan telapak (MCP)
    [5, 9], [9, 13], [13, 17],
  ];

  static const Set<int> _fingertips = {4, 8, 12, 16, 20};

  static const Map<int, String> _tipLabels = {
    4: 'J',
    8: '1',
    12: '2',
    16: '3',
    20: '4',
  };

  _HandLandmarkPainter({
    required this.landmarks,
    required this.mirrorHorizontal,
  });

  Offset _toCanvas(HandJoint j, Size size) {
    final nx = mirrorHorizontal ? (1.0 - j.x) : j.x;
    return Offset(nx * size.width, j.y * size.height);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final bonePaint = Paint()
      ..color = AppColors.primary.withValues(alpha: 0.85)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final jointFill = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    final jointBorder = Paint()
      ..color = AppColors.primary
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;

    final tipFill = Paint()
      ..color = const Color(0xFF00E5FF)
      ..style = PaintingStyle.fill;

    final tipGlow = Paint()
      ..color = const Color(0xFF00E5FF).withValues(alpha: 0.35)
      ..style = PaintingStyle.fill;

    // 1. Gambar garis tulang penghubung 21 sendi
    for (final pair in _connections) {
      final a = _toCanvas(landmarks[pair[0]], size);
      final b = _toCanvas(landmarks[pair[1]], size);
      canvas.drawLine(a, b, bonePaint);
    }

    // 2. Gambar titik sendi & label ujung jari
    for (var i = 0; i < landmarks.length; i++) {
      final pt = _toCanvas(landmarks[i], size);
      if (_fingertips.contains(i)) {
        canvas.drawCircle(pt, 10.5, tipGlow);
        canvas.drawCircle(pt, 6.0, tipFill);
        canvas.drawCircle(pt, 6.0, jointBorder);

        final label = _tipLabels[i];
        if (label != null) {
          final tp = TextPainter(
            text: TextSpan(
              text: label,
              style: const TextStyle(
                color: Colors.black,
                fontSize: 8.5,
                fontWeight: FontWeight.w900,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          tp.paint(canvas, pt - Offset(tp.width / 2, tp.height / 2));
        }
      } else {
        canvas.drawCircle(pt, 3.8, jointFill);
        canvas.drawCircle(pt, 3.8, jointBorder);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HandLandmarkPainter oldDelegate) {
    return oldDelegate.landmarks != landmarks ||
        oldDelegate.mirrorHorizontal != mirrorHorizontal;
  }
}
