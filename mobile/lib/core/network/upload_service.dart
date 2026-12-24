import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';

import 'api_client.dart';

class UploadService {
  UploadService({required this._apiClient});

  final ApiClient _apiClient;

  /// Uploads a receipt/UPI screenshot from Android or Web and returns its relative server URL.
  Future<String> uploadProofImage(XFile file) async {
    try {
      final bytes = await file.readAsBytes();
      final name = file.name.isNotEmpty ? file.name : 'proof.jpg';
      final contentType = _guessContentType(name);

      final formData = FormData.fromMap({
        'file': MultipartFile.fromBytes(
          bytes,
          filename: name,
          contentType: DioMediaType.parse(contentType),
        ),
      });

      final response = await _apiClient.dio.post<Map<String, dynamic>>(
        '/api/v1/uploads/proof',
        data: formData,
      );
      final url = response.data?['url'] as String?;
      if (url == null || url.isEmpty) {
        throw ApiException(message: 'Server did not return proof URL');
      }
      return url;
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  String _guessContentType(String filename) {
    final lower = filename.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }
}
