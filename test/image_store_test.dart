import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pos_kasir/data/image_store.dart';

void main() {
  test('pictures stay available offline and web pages are not kept', () async {
    final folder = await Directory.systemTemp.createTemp('gambar');
    addTearDown(() => folder.delete(recursive: true));
    var up = true;
    final client = MockClient(
      (request) async => up
          ? http.Response(
              request.url.path == '/kopi.svg'
                  ? '<svg xmlns="http://www.w3.org/2000/svg"/>'
                  : '<html>Masuk Wi-Fi</html>',
              200,
            )
          : throw const SocketException('offline'),
    );
    const url = 'http://192.168.1.10/kopi.svg';

    expect(await ImageStore(client, folder).load(url), isNotNull);
    expect(
      await ImageStore(client, folder).load('http://192.168.1.10/lain.png'),
      isNull,
    );

    up = false;
    final kept = await ImageStore(client, folder).load(url);
    expect(isSvg(kept!), isTrue);
  });
}
