import 'dart:io';
import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:flutter/widgets.dart';

class MealPhoto {
  final File file;
  final Uint8List bytes;
  const MealPhoto(this.file, this.bytes);
}

abstract class MealCamera {
  Future<void> initialize();
  Widget preview();
  Future<MealPhoto> takePicture();
  Future<void> pausePreview();
  Future<void> resumePreview();
  Future<void> dispose();
}

class DeviceMealCamera implements MealCamera {
  CameraController? _controller;
  @override
  Future<void> initialize() async {
    final cameras = await availableCameras();
    if (cameras.isEmpty)
      throw CameraException('no_camera', 'No camera available');
    final selected = cameras.firstWhere(
          (camera) => camera.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    );
    final controller = CameraController(
      selected,
      ResolutionPreset.high,
      enableAudio: false,
    );
    _controller = controller;
    await controller.initialize();
  }

  @override
  Widget preview() => CameraPreview(_controller!);
  @override
  Future<MealPhoto> takePicture() async {
    final file = await _controller!.takePicture();
    return MealPhoto(File(file.path), await file.readAsBytes());
  }

  @override
  Future<void> pausePreview() async {
    await _controller?.pausePreview();
  }

  @override
  Future<void> resumePreview() async {
    await _controller?.resumePreview();
  }

  @override
  Future<void> dispose() async {
    final controller = _controller;
    _controller = null;
    await controller?.dispose();
  }
}
