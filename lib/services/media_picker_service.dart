import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

/// Source for selecting or capturing an image (KYC ID, selfie, transfer receipt).
enum MediaSource { camera, gallery }

/// Lightweight metadata for a picked image file.
class PickedMedia {
  final String path;
  final String name;
  final bool isDemoSample;

  const PickedMedia({
    required this.path,
    required this.name,
    this.isDemoSample = false,
  });
}

/// Abstraction over platform image selection (`image_picker`) so screens remain
/// testable and decoupled from native camera/gallery channels.
abstract class MediaPickerService {
  Future<PickedMedia?> pickImage({
    required MediaSource source,
    bool preferFrontCamera = false,
  });
}

/// Production [MediaPickerService] backed by `image_picker`.
class ImagePickerMediaService implements MediaPickerService {
  final ImagePicker _picker;

  ImagePickerMediaService([ImagePicker? picker])
      : _picker = picker ?? ImagePicker();

  @override
  Future<PickedMedia?> pickImage({
    required MediaSource source,
    bool preferFrontCamera = false,
  }) async {
    try {
      final file = await _picker.pickImage(
        source: source == MediaSource.camera
            ? ImageSource.camera
            : ImageSource.gallery,
        preferredCameraDevice:
            preferFrontCamera ? CameraDevice.front : CameraDevice.rear,
        imageQuality: 85,
        maxWidth: 1600,
      );
      if (file == null) return null;
      return PickedMedia(path: file.path, name: file.name);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}

/// Deterministic fake [MediaPickerService] for unit & widget tests.
class FakeMediaPickerService implements MediaPickerService {
  PickedMedia? nextResult;
  int callCount = 0;

  FakeMediaPickerService({this.nextResult});

  @override
  Future<PickedMedia?> pickImage({
    required MediaSource source,
    bool preferFrontCamera = false,
  }) async {
    callCount++;
    return nextResult ??
        PickedMedia(
          path: 'demo://${source.name}_capture_$callCount.jpg',
          name: '${source.name}_capture_$callCount.jpg',
          isDemoSample: true,
        );
  }
}
