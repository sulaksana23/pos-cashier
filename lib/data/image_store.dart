import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// Product pictures, kept on the phone so they still show without the server.
class ImageStore {
  ImageStore(this._client, this._folder);

  final http.Client _client;
  final Directory _folder;
  final Map<String, Future<Uint8List?>> _loaded = {};

  Future<Uint8List?> load(String url) => _loaded[url] ??= _load(url);

  Future<Uint8List?> _load(String url) async {
    final file = File('${_folder.path}/${Uri.encodeComponent(url)}');
    try {
      if (file.existsSync()) return await file.readAsBytes();

      final response = await _client
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 15));
      if (response.statusCode == 200 && isPicture(response.bodyBytes)) {
        await _folder.create(recursive: true);
        // Written aside first, so closing the app halfway never leaves half a picture.
        final part = File('${file.path}.part');
        await part.writeAsBytes(response.bodyBytes);
        await part.rename(file.path);
        return response.bodyBytes;
      }
    } on Exception {
      // Asked again the next time the picture is shown.
    }
    _loaded.remove(url)?.ignore();
    return null;
  }
}

bool isPicture(Uint8List bytes) {
  bool startsWith(List<int> magic, [int at = 0]) =>
      bytes.length >= at + magic.length &&
      [for (var i = 0; i < magic.length; i++) bytes[at + i]].join(',') ==
          magic.join(',');

  return isSvg(bytes) ||
      startsWith([0xFF, 0xD8, 0xFF]) ||
      startsWith([0x89, 0x50, 0x4E, 0x47]) ||
      startsWith('WEBP'.codeUnits, 8);
}

bool isSvg(Uint8List bytes) {
  final head = String.fromCharCodes(bytes.take(500));
  return head.trimLeft().startsWith('<') && head.contains('<svg');
}
