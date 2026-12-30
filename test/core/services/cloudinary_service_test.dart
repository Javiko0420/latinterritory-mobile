import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latinterritory/core/constants/api_endpoints.dart';
import 'package:latinterritory/core/networking/error_interceptor.dart';
import 'package:latinterritory/core/services/cloudinary_service.dart';

import '../../helpers/fake_http_adapter.dart';

void main() {
  late Directory dir;
  late File image;
  final now = DateTime.utc(2026, 12, 30, 12);

  setUp(() {
    dir = Directory.systemTemp.createTempSync('lt_upload');
    image = File('${dir.path}/foto.jpg')..writeAsBytesSync([1, 2, 3]);
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Dio dioWith(FakeHttpAdapter adapter) => Dio(
        BaseOptions(baseUrl: 'https://api.test'),
      )
        ..httpClientAdapter = adapter
        ..interceptors.add(ErrorInterceptor());

  test('uploads with the signature issued by the backend', () async {
    final api = FakeHttpAdapter(
      (_) => jsonBody(200, {'signature': 'sig', 'apiKey': 'key'}),
    );
    final cdn = FakeHttpAdapter(
      (_) => jsonBody(200, {'secure_url': 'https://res.cloudinary.com/x.jpg'}),
    );
    final service = CloudinaryService(
      apiDio: dioWith(api),
      uploadDio: dioWith(cdn),
      now: () => now,
    );

    final url = await service.uploadImage(image, folder: UploadFolder.events);

    expect(url, 'https://res.cloudinary.com/x.jpg');
    expect(api.requests.single.path, ApiEndpoints.signUpload);
    final signed = (api.requests.single.data
        as Map<String, dynamic>)['paramsToSign'] as Map<String, dynamic>;
    expect(signed.keys, unorderedEquals(['timestamp', 'upload_preset', 'folder']));
    expect(signed['upload_preset'], 'latinterritory_signed');
    expect(signed['folder'], 'events');

    // Cloudinary recomputes the signature: it must get exactly what was signed.
    final sent = Map.fromEntries((cdn.requests.single.data as FormData).fields);
    expect(sent, {
      for (final e in signed.entries) e.key: '${e.value}',
      'api_key': 'key',
      'signature': 'sig',
    });
  });

  test('backdates the timestamp so clocks running ahead are accepted',
      () async {
    final api = FakeHttpAdapter(
      (_) => jsonBody(200, {'signature': 'sig', 'apiKey': 'key'}),
    );
    final service = CloudinaryService(
      apiDio: dioWith(api),
      uploadDio: dioWith(FakeHttpAdapter(
        (_) => jsonBody(200, {'secure_url': 'https://res.cloudinary.com/x.jpg'}),
      )),
      now: () => now,
    );

    await service.uploadImage(image, folder: UploadFolder.businesses);

    final signed = (api.requests.single.data as Map)['paramsToSign'] as Map;
    expect(signed['timestamp'], now.millisecondsSinceEpoch ~/ 1000 - 60);
  });

  test('does not upload when signing is refused and keeps the reason',
      () async {
    final cdn = FakeHttpAdapter((_) => jsonBody(200, {}));
    final service = CloudinaryService(
      apiDio: dioWith(FakeHttpAdapter(
        (_) => jsonBody(429, {'error': 'Has subido demasiadas imágenes.'}),
      )),
      uploadDio: dioWith(cdn),
    );

    await expectLater(
      service.uploadImage(image, folder: UploadFolder.events),
      throwsA(isA<CloudinaryException>().having(
        (e) => e.message,
        'message',
        'Has subido demasiadas imágenes.',
      )),
    );
    expect(cdn.requests, isEmpty);
  });
}
