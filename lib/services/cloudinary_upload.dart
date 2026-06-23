import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'courses_api.dart';

/// Chunked Cloudinary upload — ported from the web app's uploader.
/// Uses the signed params from `GET /cloudinary/signature` and uploads in
/// 10MB chunks with `X-Unique-Upload-Id` + `Content-Range` headers.
Future<String> uploadToCloudinary({
  required Uint8List bytes,
  required String filename,
  bool video = false,
  void Function(double progress)? onProgress,
}) async {
  final sig = await CloudinaryApi.signature();
  final resourceType = video ? 'video' : 'auto';
  final url = 'https://api.cloudinary.com/v1_1/' + sig.cloudName + '/' + resourceType + '/upload';

  const chunkSize = 10 * 1024 * 1024; // 10MB
  final total = bytes.length;
  final uploadId =
      '${DateTime.now().millisecondsSinceEpoch}-${filename.hashCode}';
  String? secureUrl;

  for (int start = 0; start < total; start += chunkSize) {
    final end = (start + chunkSize < total) ? start + chunkSize : total;
    final chunk = bytes.sublist(start, end);

    final req = http.MultipartRequest('POST', Uri.parse(url));
    req.fields['api_key'] = sig.apiKey;
    req.fields['timestamp'] = sig.timestamp.toString();
    req.fields['signature'] = sig.signature;
    req.headers['X-Unique-Upload-Id'] = uploadId;
    req.headers['Content-Range'] = 'bytes $start-${end - 1}/$total';
    req.files
        .add(http.MultipartFile.fromBytes('file', chunk, filename: filename));

    final streamed = await req.send();
    final res = await http.Response.fromStream(streamed);
    if (res.statusCode >= 400) {
      throw Exception('Cloudinary upload failed (${res.statusCode})');
    }
    onProgress?.call(end / total);
    if (end >= total) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      secureUrl = data['secure_url']?.toString();
    }
  }

  if (secureUrl == null || secureUrl.isEmpty) {
    throw Exception('Upload did not return a URL');
  }
  return secureUrl;
}
