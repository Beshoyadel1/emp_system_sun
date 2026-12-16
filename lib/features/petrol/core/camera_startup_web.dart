import 'dart:js_interop';

@JS('sunPetrolCamera')
external _CameraStartup? get _camera;

extension type _CameraStartup(JSObject _) implements JSObject {
  external bool begin();
  external void stop(bool keepPreview);
  external String stage();
  external String error();
}

bool beginCameraStartup() => _camera?.begin() ?? false;
void endCameraStartup({bool keepPreview = false}) => _camera?.stop(keepPreview);
String get cameraStartupStage => _camera?.stage() ?? 'library';
String get cameraStartupError => _camera?.error() ?? 'CameraScriptUnavailable';
