// Basic smoke test for the Object Detector Camera app.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:object_detector_camera/main.dart';

void main() {
  testWidgets('App builds without crashing', (WidgetTester tester) async {
    await tester.pumpWidget(const ObjectDetectorApp());
    // The detector screen shows a loading spinner until the camera is ready,
    // which never initializes under the test harness — that's expected here.
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
