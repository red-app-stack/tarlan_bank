import 'dart:io';

import 'package:dio/dio.dart';

import 'package:tarlan_bank/core/errors/app_failure.dart';
import 'package:tarlan_bank/core/network/dio_manager.dart';

/// Server-owned profile photos.
///
/// The app never sees a bucket, object key or CDN base URL: it posts the picked
/// file in one multipart request and the bank server writes
/// `users/{uid}.profilePictureUrl` itself. `DioManager` supplies the base URL
/// and `AuthInterceptor` supplies the ID token, so no extra headers are added.
class ProfilePictureService {
  const ProfilePictureService({required this.dioManager});

  final DioManager dioManager;

  /// Uploads [file] and returns the public URL the server wrote to Firestore.
  /// Pass the current Firestore URL as [previousUrl] so the server can remove
  /// the old object; a non-R2 URL (e.g. a Google photo) is left alone.
  Future<String> upload(File file, {String previousUrl = ''}) async {
    final form = FormData.fromMap({
      'file': await MultipartFile.fromFile(
        file.path,
        filename: _uploadFilename(file.path),
      ),
      if (previousUrl.trim().isNotEmpty) 'previousUrl': previousUrl.trim(),
    });

    try {
      final response = await dioManager.post<Map<String, dynamic>>(
        '/api/profile/picture',
        data: form,
      );
      final url = response.data?['profilePictureUrl'];
      if (url is! String || url.isEmpty) {
        throw const ServerFailure(200, 'Missing profilePictureUrl');
      }
      return url;
    } on DioException catch (e) {
      throw _map(e);
    }
  }

  /// Clears `profilePictureUrl` on the server and deletes the R2 object.
  Future<void> remove({String previousUrl = ''}) async {
    try {
      await dioManager.delete<void>(
        '/api/profile/picture',
        queryParameters: previousUrl.trim().isEmpty
            ? null
            : {'previousUrl': previousUrl.trim()},
      );
    } on DioException catch (e) {
      throw _map(e);
    }
  }

  AppFailure _map(DioException e) {
    final status = e.response?.statusCode;
    final code = e.response?.data is Map
        ? (e.response!.data as Map)['error']?.toString()
        : null;
    return switch (code) {
      'app_auth_required' || 'invalid_app_token' => const AuthFailure(
        'Profile picture authorization failed',
      ),
      'file_too_large' ||
      'invalid_image' ||
      'invalid_upload' ||
      'unsupported_image_type' => const ValidationFailure(
        'Use a JPEG, PNG or WebP under 5 MB',
      ),
      'profile_storage_not_configured' => const ServerFailure(
        503,
        'Profile storage is not configured',
      ),
      _ => ServerFailure(status ?? 0, 'Profile picture request failed'),
    };
  }
}

/// Dio derives the multipart MIME type from the filename, and the server
/// chooses its stored extension from that MIME type. Keep the picked file's
/// real extension so a PNG stays a PNG and an unsupported type gets the
/// server's 415 instead of being mislabelled as a JPEG.
String _uploadFilename(String path) {
  final name = path.split(RegExp(r'[\\/]')).last;
  final dot = name.lastIndexOf('.');
  final ext = dot <= 0 ? '' : name.substring(dot).toLowerCase();
  return 'profile${ext.isEmpty ? '.jpg' : ext}';
}
