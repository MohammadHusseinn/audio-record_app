import 'package:flutter/material.dart';
import 'dart:math';

class AudioWavePainter extends CustomPainter {
  final double animationValue;
  final Color waveColor;
  final int numberOfWaves;

  AudioWavePainter({
    required this.animationValue,
    required this.waveColor,
    this.numberOfWaves = 3,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < numberOfWaves; i++) {
      final path = Path();
      final amplitude = size.height / 6;
      final frequency = 2.0;
      final phaseShift = (animationValue * 2 * pi) + (i * pi / numberOfWaves);
      final opacity = 1.0 - (i * 0.25);

      paint.color = waveColor.withValues(alpha: opacity);

      path.moveTo(0, size.height / 2);

      for (double x = 0; x <= size.width; x += 1) {
        final y = size.height / 2 +
            amplitude *
                sin((x / size.width) * frequency * 2 * pi + phaseShift);
        path.lineTo(x, y);
      }

      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(AudioWavePainter oldDelegate) {
    return oldDelegate.animationValue != animationValue;
  }
}

class AudioWaveWidget extends StatefulWidget {
  final bool isPlaying;
  final Color waveColor;
  final double height;

  const AudioWaveWidget({
    super.key,
    required this.isPlaying,
    this.waveColor = Colors.blue,
    this.height = 60,
  });

  @override
  State<AudioWaveWidget> createState() => _AudioWaveWidgetState();
}

class _AudioWaveWidgetState extends State<AudioWaveWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );

    if (widget.isPlaying) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(AudioWaveWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.isPlaying && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return CustomPaint(
          size: Size(double.infinity, widget.height),
          painter: AudioWavePainter(
            animationValue: _controller.value,
            waveColor: widget.waveColor,
            numberOfWaves: 3,
          ),
        );
      },
    );
  }
}