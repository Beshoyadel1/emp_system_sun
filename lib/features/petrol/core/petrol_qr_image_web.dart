import 'dart:js_interop';

import 'package:image_picker/image_picker.dart';

@JS('decodePetrolQrImage')
external JSPromise<JSString?> _decodePetrolQrImage(JSUint8Array bytes);

Future<String?> decodePetrolQrImage(XFile image) async {
  final bytes = await image.readAsBytes();
  final result = await _decodePetrolQrImage(bytes.toJS).toDart;
  return result?.toDart;
}
