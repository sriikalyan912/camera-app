import 'package:camerawesome/camerawesome_plugin.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_object_detection/google_mlkit_object_detection.dart';
import 'package:rxdart/rxdart.dart';

import 'painters/object_detector_painter.dart';
import 'utils/mlkit_utils.dart';

class DetectorScreen extends StatefulWidget {
  const DetectorScreen({super.key});

  @override
  State<DetectorScreen> createState() => _DetectorScreenState();
}

class _DetectorScreenState extends State<DetectorScreen> {
  /// Latest detections, pushed from the analysis stream and consumed by the
  /// overlay painter.
  final BehaviorSubject<DetectionModel> _detections =
      BehaviorSubject<DetectionModel>();

  late final ObjectDetector _detector;

  /// Drop frames while one is being processed so we never queue work up.
  bool _isBusy = false;
  bool _detecting = true;

  @override
  void initState() {
    super.initState();
    _detector = ObjectDetector(
      options: ObjectDetectorOptions(
        // We feed a continuous (downscaled) frame stream, so stream mode +
        // tracking is the right choice.
        mode: DetectionMode.stream,
        classifyObjects: true,
        multipleObjects: true,
      ),
    );
  }

  @override
  void dispose() {
    _detections.close();
    _detector.close();
    super.dispose();
  }

  Future<void> _analyze(AnalysisImage img) async {
    if (!_detecting || _isBusy) return;
    _isBusy = true;
    try {
      final InputImage inputImage = img.toInputImage();
      final List<DetectedObject> objects =
          await _detector.processImage(inputImage);
      _detections.add(DetectionModel(objects: objects, image: img));
    } catch (e) {
      debugPrint('Detection error: $e');
    } finally {
      _isBusy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: CameraAwesomeBuilder.awesome(
        saveConfig: SaveConfig.photo(),
        sensorConfig: SensorConfig.single(
          sensor: Sensor.position(SensorPosition.back),
          aspectRatio: CameraAspectRatios.ratio_16_9,
        ),
        // Full-screen preview at full resolution (the analysis stream below is a
        // SEPARATE, downscaled feed — that's what keeps the preview crisp).
        previewFit: CameraPreviewFit.cover,
        onImageForAnalysis: _analyze,
        imageAnalysisConfig: AnalysisConfig(
          androidOptions: const AndroidAnalysisOptions.nv21(width: 300),
          cupertinoOptions: const CupertinoAnalysisOptions.bgra8888(),
          maxFramesPerSecond: 10,
          autoStart: true,
        ),
        // Boxes are drawn here — camerAwesome positions this exactly over the
        // preview, so coordinates line up.
        previewDecoratorBuilder: (state, preview) {
          return IgnorePointer(
            child: StreamBuilder<DetectionModel>(
              stream: _detections,
              builder: (_, snapshot) {
                if (!snapshot.hasData || !_detecting) {
                  return const SizedBox.expand();
                }
                return CustomPaint(
                  size: Size.infinite,
                  painter: ObjectDetectorPainter(snapshot.requireData, preview),
                );
              },
            ),
          );
        },
        // Replace the default top action bar with a status pill + a
        // pause-detection toggle. (Capture + camera switch stay in the default
        // bottom bar.)
        topActionsBuilder: (state) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _detecting ? 'Detecting objects…' : 'Detection paused',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => setState(() => _detecting = !_detecting),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.black54,
                    ),
                    child: Icon(
                      _detecting ? Icons.visibility : Icons.visibility_off,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
