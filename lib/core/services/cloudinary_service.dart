import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latinterritory/core/constants/api_endpoints.dart';
import 'package:latinterritory/core/networking/api_exceptions.dart';
import 'package:latinterritory/features/auth/providers/auth_provider.dart';
import 'package:latinterritory/shared/utils/logger.dart';

/// Carpetas de Cloudinary que el backend acepta firmar.
enum UploadFolder { businesses, events }

/// Servicio para subir imágenes a Cloudinary con firma del backend.
///
/// El backend firma solo para cuentas autenticadas, así que [apiDio] debe ser
/// el cliente con sesión. [uploadDio] va directo a Cloudinary, sin el token.
class CloudinaryService {
  CloudinaryService({
    required Dio apiDio,
    Dio? uploadDio,
    DateTime Function() now = DateTime.now,
  })  : _apiDio = apiDio,
        _uploadDio = uploadDio ?? _buildUploadDio(),
        _now = now;

  final Dio _apiDio;
  final Dio _uploadDio;
  final DateTime Function() _now;

  static const String _cloudName = 'dflpxec6d';
  static const String _uploadPreset = 'latinterritory_signed';
  static const String _uploadUrl =
      'https://api.cloudinary.com/v1_1/$_cloudName/image/upload';

  /// El backend rechaza timestamps más de 30 s en el futuro pero acepta hasta
  /// 10 min en el pasado: restar un minuto tolera relojes algo adelantados.
  static const Duration _clockSkewMargin = Duration(minutes: 1);

  static Dio _buildUploadDio() => Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 30),
          receiveTimeout: const Duration(seconds: 60),
          sendTimeout: const Duration(seconds: 60),
        ),
      );

  /// Sube una imagen a Cloudinary y retorna la [secure_url].
  ///
  /// Lanza [CloudinaryException] con el mensaje real del servidor
  /// si la firma o la subida fallan.
  Future<String> uploadImage(
    File imageFile, {
    required UploadFolder folder,
  }) async {
    final params = <String, Object>{
      'timestamp':
          _now().subtract(_clockSkewMargin).millisecondsSinceEpoch ~/ 1000,
      'upload_preset': _uploadPreset,
      'folder': folder.name,
    };
    final credentials = await _sign(params);

    try {
      final formData = FormData.fromMap({
        ...params,
        ...credentials,
        'file': await MultipartFile.fromFile(
          imageFile.path,
          filename: imageFile.path.split('/').last,
        ),
      });

      final response = await _uploadDio.post<Map<String, dynamic>>(
        _uploadUrl,
        data: formData,
      );
      final secureUrl = response.data?['secure_url'];
      if (secureUrl is! String) {
        throw const CloudinaryException('Error al subir la imagen.');
      }
      return secureUrl;
    } on DioException catch (e) {
      // Extrae el mensaje real de la respuesta de Cloudinary.
      final body = e.response?.data;
      final error = body is Map ? body['error'] : null;
      final message = error is Map ? error['message'] : null;
      AppLogger.error(
        '[Cloudinary] Upload failed — status=${e.response?.statusCode} '
        'type=${e.type}',
      );
      throw CloudinaryException(
        message is String ? message : 'Error al subir la imagen.',
      );
    }
  }

  /// Pide al backend la firma de [params].
  Future<Map<String, String>> _sign(Map<String, Object> params) async {
    try {
      final response = await _apiDio.post<Map<String, dynamic>>(
        ApiEndpoints.signUpload,
        data: {'paramsToSign': params},
      );
      final signature = response.data?['signature'];
      final apiKey = response.data?['apiKey'];
      if (signature is! String || apiKey is! String) {
        throw const CloudinaryException('Error al subir la imagen.');
      }
      return {'signature': signature, 'api_key': apiKey};
    } on DioException catch (e) {
      throw CloudinaryException(resolveApiErrorMessage(e));
    }
  }
}

/// Excepción tipada para errores de Cloudinary.
class CloudinaryException implements Exception {
  const CloudinaryException(this.message);
  final String message;

  @override
  String toString() => 'CloudinaryException: $message';
}

/// Provider de CloudinaryService.
final cloudinaryServiceProvider = Provider<CloudinaryService>((ref) {
  return CloudinaryService(apiDio: ref.watch(dioProvider));
});
