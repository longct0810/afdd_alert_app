import 'package:material_ui/material_ui.dart';

import 'afdd_mqtt_repository.dart';

class AfddBreakerIcon extends StatelessWidget {
  final bool online;
  final AfddArcStatus status;
  final double width;
  final double height;

  const AfddBreakerIcon({
    super.key,
    required this.online,
    required this.status,
    this.width = 64,
    this.height = 78,
  });

  @override
  Widget build(BuildContext context) {
    final connectionLabel = online ? 'đang kết nối' : 'mất kết nối';
    final statusLabel = switch (status) {
      AfddArcStatus.arcing => 'cảnh báo hồ quang',
      AfddArcStatus.normal => 'bình thường',
      AfddArcStatus.unknown => 'chưa có dữ liệu',
    };
    return Semantics(
      label: 'AFDD $connectionLabel, $statusLabel',
      child: SizedBox(
        width: width,
        height: height,
        child: CustomPaint(
          painter: _AfddBreakerPainter(online: online, status: status),
        ),
      ),
    );
  }
}

class _AfddBreakerPainter extends CustomPainter {
  final bool online;
  final AfddArcStatus status;

  const _AfddBreakerPainter({required this.online, required this.status});

  static const _outline = Color(0xffc7d0d1);
  static const _orange = Color(0xffef6a25);
  static const _teal = Color(0xff168276);
  static const _red = Color(0xffd83936);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 120);

    final shadow = Paint()..color = const Color(0x190b2930);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(17, 18, 60, 92),
        const Radius.circular(7),
      ),
      shadow,
    );

    final side = Path()
      ..moveTo(68, 23)
      ..lineTo(84, 15)
      ..lineTo(84, 103)
      ..lineTo(68, 111)
      ..close();
    canvas.drawPath(side, Paint()..color = const Color(0xffe6e9e9));
    canvas.drawPath(
      side,
      Paint()
        ..color = _outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    final top = Path()
      ..moveTo(19, 21)
      ..lineTo(34, 10)
      ..lineTo(84, 15)
      ..lineTo(68, 24)
      ..close();
    canvas.drawPath(top, Paint()..color = const Color(0xfff7f8f8));
    canvas.drawPath(
      top,
      Paint()
        ..color = _outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    final front = RRect.fromRectAndRadius(
      const Rect.fromLTWH(17, 21, 52, 89),
      const Radius.circular(5),
    );
    canvas.drawRRect(front, Paint()..color = const Color(0xfffdfdfc));
    canvas.drawRRect(
      front,
      Paint()
        ..color = _outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    for (final center in const [Offset(34, 19), Offset(56, 21)]) {
      canvas.drawCircle(center, 7.2, Paint()..color = const Color(0xffdfe3e3));
      canvas.drawCircle(center, 4.7, Paint()..color = const Color(0xff30383b));
      canvas.drawCircle(
        center.translate(-1, -1.5),
        1.5,
        Paint()..color = const Color(0xff596164),
      );
    }

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(18, 37, 50, 7),
        const Radius.circular(1.5),
      ),
      Paint()..color = const Color(0xffc94137),
    );
    canvas.drawCircle(
      const Offset(30, 52),
      6.3,
      Paint()..color = const Color(0xfff27c37),
    );
    canvas.drawCircle(
      const Offset(30, 52),
      3.2,
      Paint()..color = const Color(0xffffb16e),
    );

    canvas.drawCircle(
      const Offset(27, 73),
      4.2,
      Paint()..color = const Color(0xff30383b),
    );
    canvas.drawCircle(
      const Offset(27, 73),
      1.4,
      Paint()..color = const Color(0xffaeb7b8),
    );

    final switchColor = status == AfddArcStatus.arcing ? _red : _orange;
    final rocker = RRect.fromRectAndRadius(
      const Rect.fromLTWH(38, 64, 24, 21),
      const Radius.circular(4),
    );
    canvas.drawRRect(rocker, Paint()..color = const Color(0xffd9dede));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(40, 65, 20, 17),
        const Radius.circular(3),
      ),
      Paint()..color = switchColor,
    );
    canvas.drawLine(
      const Offset(43, 69),
      const Offset(57, 69),
      Paint()
        ..color = const Color(0x55ffffff)
        ..strokeWidth = 1.5,
    );

    for (final center in const [Offset(31, 101), Offset(55, 103)]) {
      canvas.drawCircle(center, 7.1, Paint()..color = const Color(0xffe2e6e6));
      canvas.drawCircle(center, 4.6, Paint()..color = const Color(0xff30383b));
      canvas.drawCircle(
        center.translate(-1, -1),
        1.4,
        Paint()..color = const Color(0xff596164),
      );
    }

    final connectionColor = online ? _teal : _red;
    canvas.drawCircle(
        const Offset(85, 13), 10.1, Paint()..color = Colors.white);
    canvas.drawCircle(
        const Offset(85, 13), 7.6, Paint()..color = connectionColor);
    canvas.drawCircle(
      const Offset(82.5, 10.5),
      1.8,
      Paint()..color = const Color(0x99ffffff),
    );

    final statusColor = switch (status) {
      AfddArcStatus.arcing => _red,
      AfddArcStatus.normal => _teal,
      AfddArcStatus.unknown => const Color(0xff758387),
    };
    canvas.drawCircle(
        const Offset(82, 105), 11.4, Paint()..color = Colors.white);
    canvas.drawCircle(const Offset(82, 105), 8.6, Paint()..color = statusColor);
    if (status == AfddArcStatus.normal) {
      final check = Paint()
        ..color = Colors.white
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      canvas
        ..drawLine(const Offset(78, 105), const Offset(81, 108), check)
        ..drawLine(const Offset(81, 108), const Offset(86, 102), check);
    } else if (status == AfddArcStatus.arcing) {
      final mark = Paint()
        ..color = Colors.white
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round;
      canvas
        ..drawLine(const Offset(82, 100), const Offset(82, 106), mark)
        ..drawCircle(
          const Offset(82, 109),
          0.9,
          Paint()..color = Colors.white,
        );
    } else {
      final question = TextPainter(
        text: const TextSpan(
          text: '?',
          style: TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      question.paint(canvas, const Offset(78.5, 98.4));
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _AfddBreakerPainter oldDelegate) =>
      online != oldDelegate.online || status != oldDelegate.status;
}
