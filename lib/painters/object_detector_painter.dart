import 'dart:math' as math;

import 'package:camerawesome/camerawesome_plugin.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_object_detection/google_mlkit_object_detection.dart';

/// Holds one detection result together with the analysis frame it came from,
/// which is needed to map image coordinates onto the preview.
class DetectionModel {
  DetectionModel({required this.objects, required this.image});

  final List<DetectedObject> objects;
  final AnalysisImage image;
}

/// Draws bounding boxes + labels over the live preview.
///
/// camerAwesome's [AnalysisPreview.convertFromImage] maps a point from the
/// (downscaled) analysis image into preview coordinates, accounting for the
/// preview's scale, crop and the Android sensor rotation. We map each box's four
/// corners and take their bounds, then mirror horizontally for the front camera
/// (whose preview is mirrored).
class ObjectDetectorPainter extends CustomPainter {
  ObjectDetectorPainter(this.model, this.preview);

  final DetectionModel model;
  final AnalysisPreview preview;

  @override
  void paint(Canvas canvas, Size size) {
    final AnalysisImage img = model.image;
    final bool front = preview.sensor?.position == SensorPosition.front;

    final Paint boxPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..color = const Color(0xFF00E5C3);
    final Paint background = Paint()..color = const Color(0xCC000000);

    for (final DetectedObject object in model.objects) {
      final Rect b = object.boundingBox;
      final List<Offset> corners = <Offset>[
        preview.convertFromImage(Offset(b.left, b.top), img),
        preview.convertFromImage(Offset(b.right, b.top), img),
        preview.convertFromImage(Offset(b.right, b.bottom), img),
        preview.convertFromImage(Offset(b.left, b.bottom), img),
      ];

      double minX = corners.first.dx, maxX = corners.first.dx;
      double minY = corners.first.dy, maxY = corners.first.dy;
      for (final Offset c in corners) {
        minX = math.min(minX, c.dx);
        maxX = math.max(maxX, c.dx);
        minY = math.min(minY, c.dy);
        maxY = math.max(maxY, c.dy);
      }

      double left = minX;
      double right = maxX;
      if (front) {
        left = size.width - maxX;
        right = size.width - minX;
      }

      final Rect rect = Rect.fromLTRB(left, minY, right, maxY);
      canvas.drawRect(rect, boxPaint);

      final String label = _labelFor(object);
      if (label.isEmpty) continue;

      final TextPainter textPainter = TextPainter(
        text: TextSpan(
          text: ' $label ',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final double chipTop = (rect.top - textPainter.height) < 0
          ? rect.top
          : rect.top - textPainter.height;
      canvas.drawRect(
        Rect.fromLTWH(rect.left, chipTop, textPainter.width, textPainter.height),
        background,
      );
      textPainter.paint(canvas, Offset(rect.left, chipTop));
    }
  }

  String _labelFor(DetectedObject object) {
    if (object.labels.isEmpty) {
      return object.trackingId != null ? 'Object ${object.trackingId}' : 'Object';
    }
    final Label best =
        object.labels.reduce((a, b) => a.confidence >= b.confidence ? a : b);
    final int pct = (best.confidence * 100).round();
    return '${best.text} $pct%';
  }

  @override
  bool shouldRepaint(covariant ObjectDetectorPainter oldDelegate) {
    return oldDelegate.model != model;
  }
}
