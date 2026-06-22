# Object Detector Camera

A Flutter app with a clear, full-screen camera preview that recognizes objects in
real time (on-device) and draws bounding boxes over them. You can also capture
photos.

## How it works

This uses a **decoupled preview + analysis** pipeline (the way Google Lens works), so
you get *both* a crisp preview and true real-time detection:

- **Camera** — the [`camerawesome`](https://pub.dev/packages/camerawesome) package
  (CameraX on Android, AVFoundation on iOS) renders a full-resolution, full-screen
  ("cover") preview that keeps the phone's normal camera-processing pipeline, so it
  looks like a regular camera.
- **Separate analysis stream** — camerAwesome runs a **second, downscaled** frame
  stream (~300px wide, ≤10 fps) purely for ML. Because it's separate from the preview,
  feeding it to ML never degrades the preview. Each frame goes to Google ML Kit's
  on-device object detector
  ([`google_mlkit_object_detection`](https://pub.dev/packages/google_mlkit_object_detection))
  in `stream` mode (offline, free).
- **Overlay** — detections are pushed onto a stream and drawn by a `CustomPainter`.
  camerAwesome's `AnalysisPreview.convertFromImage` maps each box from the small
  analysis frame into preview coordinates (handling scale, crop and sensor rotation);
  the front camera is mirrored to match its mirrored preview.

Frames are dropped while one is being processed (an `_isBusy` guard), and the app is
locked to portrait so the rotation mapping stays simple.

### The trade-off this solves

The standard `camera` plugin couples the preview and the analysis frame stream at one
quality level, so attaching ML analysis forces the camera into a raw configuration that
makes the preview look flat and soft. Decoupling them — full-quality preview on one
surface, a tiny stream for ML on another — gives a clean preview *and* per-frame boxes.

## Project layout

| File | Purpose |
|------|---------|
| `lib/main.dart` | App entry; locks to portrait. |
| `lib/detector_screen.dart` | camerAwesome setup, analysis stream → ML Kit, UI. |
| `lib/painters/object_detector_painter.dart` | `DetectionModel` + draws boxes/labels mapped onto the preview. |
| `lib/utils/mlkit_utils.dart` | Converts a camerAwesome `AnalysisImage` to an ML Kit `InputImage`. |

## Controls

- 👁 toggle (top) — pause / resume detection
- ⚪ shutter (bottom) — take a photo
- 🔄 switch (bottom) — flip front/back camera

## Run it

```bash
flutter pub get
flutter run            # with an Android device/emulator connected
```

Android needs API 24+. iOS must be built on a Mac (Xcode), needs iOS 15+, and the
camera/photo usage strings are already in `ios/Runner/Info.plist`.

## Note on labels

The bundled ML Kit **base model** gives bounding boxes and tracking for any prominent
object, but only coarse classification — so objects without a confident class show as
`Object <id>` instead of a name like "laptop" or "cup".

To get specific named labels (e.g. the 80 COCO classes), drop a custom TFLite model
(such as EfficientDet-Lite) into `assets/`, register it in `pubspec.yaml`, and swap the
`ObjectDetectorOptions` for `LocalObjectDetectorOptions` where the detector is created
in `initState()` in `detector_screen.dart`.
