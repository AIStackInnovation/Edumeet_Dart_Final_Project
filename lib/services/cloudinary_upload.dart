import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:async';

import 'package:dio/dio.dart' as dio;
import 'package:http/http.dart' as http;

import 'courses_api.dart';
import 'upload_limits.dart';

export 'upload_limits.dart';

enum UploadStatus { preparing, uploading, processing, done, error }

class UploadState {
  final String fileName;
  final int fileSize;
  final int bytesSent;
  final double percent; // 0.0 to 1.0
  final UploadStatus status;
  final String? error;
  final String? resultUrl;

  UploadState({
    required this.fileName,
    required this.fileSize,
    required this.bytesSent,
    required this.percent,
    required this.status,
    this.error,
    this.resultUrl,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// PRIMARY UPLOADER — streams from file path (Android / iOS / desktop)
// ─────────────────────────────────────────────────────────────────────────────
Future<String> uploadFileToCloudinary({
  required String filePath,
  required String filename,
  bool video = false,
  int? maxBytes,
  void Function(double progress)? onProgress,
  void Function(UploadState state)? onStateChange,
  dio.CancelToken? cancelToken,
}) async {
  final cat = video ? FileCategory.video : detectFileCategory(filename);
  final file = File(filePath);
  final fileSize = await file.length();
  final limit = maxBytes ?? limitForCategory(cat);

  if (fileSize > limit) {
    throw Exception(fileTooLargeMessage(fileSize));
  }

  onStateChange?.call(UploadState(
    fileName: filename,
    fileSize: fileSize,
    bytesSent: 0,
    percent: 0.0,
    status: UploadStatus.preparing,
  ));

  final sig = await CloudinaryApi.signature();
  final resourceType = resourceTypeForCategory(cat);
  final uploadUrl =
      'https://api.cloudinary.com/v1_1/${sig.cloudName}/$resourceType/upload';

  if (cat == FileCategory.video || fileSize > kUploadChunkSize) {
    return _chunkedUpload(
      file: file,
      fileSize: fileSize,
      filename: filename,
      sig: sig,
      uploadUrl: uploadUrl,
      onProgress: onProgress,
      onStateChange: onStateChange,
      cancelToken: cancelToken,
    );
  } else {
    return _singlePartUpload(
      bytes: await file.readAsBytes(),
      filename: filename,
      sig: sig,
      uploadUrl: uploadUrl,
      onProgress: onProgress,
      onStateChange: onStateChange,
      cancelToken: cancelToken,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// WEB FALLBACK — uploads from in-memory bytes
// ─────────────────────────────────────────────────────────────────────────────
Future<String> uploadBytesToCloudinary({
  required Uint8List bytes,
  required String filename,
  bool video = false,
  int? maxBytes,
  void Function(double progress)? onProgress,
  void Function(UploadState state)? onStateChange,
  dio.CancelToken? cancelToken,
}) async {
  final cat = video ? FileCategory.video : detectFileCategory(filename);
  final fileSize = bytes.length;
  final limit = maxBytes ?? limitForCategory(cat);

  if (fileSize > limit) {
    throw Exception(fileTooLargeMessage(fileSize));
  }

  onStateChange?.call(UploadState(
    fileName: filename,
    fileSize: fileSize,
    bytesSent: 0,
    percent: 0.0,
    status: UploadStatus.preparing,
  ));

  final sig = await CloudinaryApi.signature();
  final resourceType = resourceTypeForCategory(cat);
  final uploadUrl =
      'https://api.cloudinary.com/v1_1/${sig.cloudName}/$resourceType/upload';

  if (cat == FileCategory.video || fileSize > kUploadChunkSize) {
    return _chunkedUploadBytes(
      bytes: bytes,
      filename: filename,
      sig: sig,
      uploadUrl: uploadUrl,
      onProgress: onProgress,
      onStateChange: onStateChange,
      cancelToken: cancelToken,
    );
  } else {
    return _singlePartUpload(
      bytes: bytes,
      filename: filename,
      sig: sig,
      uploadUrl: uploadUrl,
      onProgress: onProgress,
      onStateChange: onStateChange,
      cancelToken: cancelToken,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// UNIVERSAL HELPER
// ─────────────────────────────────────────────────────────────────────────────
Future<String> uploadToCloudinaryUniversal({
  String? filePath,
  Uint8List? bytes,
  required String filename,
  bool video = false,
  int? maxBytes,
  void Function(double progress)? onProgress,
  void Function(UploadState state)? onStateChange,
  dio.CancelToken? cancelToken,
}) async {
  if (filePath != null) {
    return uploadFileToCloudinary(
      filePath: filePath,
      filename: filename,
      video: video,
      maxBytes: maxBytes,
      onProgress: onProgress,
      onStateChange: onStateChange,
      cancelToken: cancelToken,
    );
  } else if (bytes != null) {
    return uploadBytesToCloudinary(
      bytes: bytes,
      filename: filename,
      video: video,
      maxBytes: maxBytes,
      onProgress: onProgress,
      onStateChange: onStateChange,
      cancelToken: cancelToken,
    );
  }
  throw Exception('Either filePath or bytes must be provided.');
}

// ─────────────────────────────────────────────────────────────────────────────
// BACKWARD-COMPATIBLE ALIAS
// ─────────────────────────────────────────────────────────────────────────────
Future<String> uploadToCloudinary({
  required Uint8List bytes,
  required String filename,
  bool video = false,
  void Function(double progress)? onProgress,
}) =>
    uploadBytesToCloudinary(
      bytes: bytes,
      filename: filename,
      video: video,
      onProgress: onProgress,
    );

// ─────────────────────────────────────────────────────────────────────────────
// INTERNALS
// ─────────────────────────────────────────────────────────────────────────────

Future<String> _singlePartUpload({
  required Uint8List bytes,
  required String filename,
  required CloudinarySignature sig,
  required String uploadUrl,
  void Function(double)? onProgress,
  void Function(UploadState)? onStateChange,
  dio.CancelToken? cancelToken,
}) async {
  final dioClient = dio.Dio();
  final formData = dio.FormData.fromMap({
    'api_key': sig.apiKey,
    'timestamp': sig.timestamp.toString(),
    'signature': sig.signature,
    'file': dio.MultipartFile.fromBytes(bytes, filename: filename),
  });

  onStateChange?.call(UploadState(
    fileName: filename,
    fileSize: bytes.length,
    bytesSent: 0,
    percent: 0.0,
    status: UploadStatus.uploading,
  ));

  final res = await dioClient.post(
    uploadUrl,
    data: formData,
    cancelToken: cancelToken,
    onSendProgress: (sent, total) {
      final isDone = sent == total;
      onProgress?.call(sent / total);
      onStateChange?.call(UploadState(
        fileName: filename,
        fileSize: bytes.length,
        bytesSent: sent,
        percent: sent / total,
        status: isDone ? UploadStatus.processing : UploadStatus.uploading,
      ));
    },
  );

  onProgress?.call(1.0);

  if (res.statusCode == null || res.statusCode! >= 400) {
    throw Exception(_friendlyCloudinaryError(res.statusCode ?? 500, res.data.toString()));
  }

  final data = res.data is Map ? res.data : jsonDecode(res.data.toString());
  final url = data['secure_url']?.toString();
  if (url == null || url.isEmpty) throw Exception('Upload returned no URL.');

  onStateChange?.call(UploadState(
    fileName: filename,
    fileSize: bytes.length,
    bytesSent: bytes.length,
    percent: 1.0,
    status: UploadStatus.done,
    resultUrl: url,
  ));

  return url;
}

Future<String> _chunkedUpload({
  required File file,
  required int fileSize,
  required String filename,
  required CloudinarySignature sig,
  required String uploadUrl,
  void Function(double)? onProgress,
  void Function(UploadState)? onStateChange,
  dio.CancelToken? cancelToken,
}) async {
  final uploadId =
      '${DateTime.now().millisecondsSinceEpoch}-${filename.hashCode}';
  String? secureUrl;
  final dioClient = dio.Dio();

  onStateChange?.call(UploadState(
    fileName: filename,
    fileSize: fileSize,
    bytesSent: 0,
    percent: 0.0,
    status: UploadStatus.uploading,
  ));

  for (int start = 0; start < fileSize; start += kUploadChunkSize) {
    if (cancelToken?.isCancelled == true) {
      throw dio.DioException(
        requestOptions: dio.RequestOptions(path: uploadUrl),
        type: dio.DioExceptionType.cancel,
      );
    }
    final end =
        (start + kUploadChunkSize < fileSize) ? start + kUploadChunkSize : fileSize;
    final chunkLen = end - start;

    final raf = await file.open(mode: FileMode.read);
    Uint8List chunkBytes;
    try {
      await raf.setPosition(start);
      chunkBytes = await raf.read(chunkLen);
    } finally {
      await raf.close();
    }

    final formData = dio.FormData.fromMap({
      'api_key': sig.apiKey,
      'timestamp': sig.timestamp.toString(),
      'signature': sig.signature,
      'file': dio.MultipartFile.fromBytes(chunkBytes, filename: filename),
    });

    final headers = {
      'X-Unique-Upload-Id': uploadId,
      'Content-Range': 'bytes $start-${end - 1}/$fileSize',
    };

    final res = await dioClient.post(
      uploadUrl,
      data: formData,
      options: dio.Options(headers: headers),
      cancelToken: cancelToken,
      onSendProgress: (sent, total) {
        final chunkProgress = sent;
        final totalSentBytes = start + chunkProgress;
        final totalPercent = totalSentBytes / fileSize;
        onProgress?.call(totalPercent);
        onStateChange?.call(UploadState(
          fileName: filename,
          fileSize: fileSize,
          bytesSent: totalSentBytes,
          percent: totalPercent,
          status: (totalSentBytes >= fileSize) ? UploadStatus.processing : UploadStatus.uploading,
        ));
      },
    );

    if (res.statusCode == null || res.statusCode! >= 400) {
      throw Exception(_friendlyCloudinaryError(res.statusCode ?? 500, res.data.toString()));
    }

    if (end >= fileSize) {
      final data = res.data is Map ? res.data : jsonDecode(res.data.toString());
      secureUrl = data['secure_url']?.toString();
    }
  }

  if (secureUrl == null || secureUrl.isEmpty) {
    throw Exception('Chunked upload returned no URL.');
  }

  onStateChange?.call(UploadState(
    fileName: filename,
    fileSize: fileSize,
    bytesSent: fileSize,
    percent: 1.0,
    status: UploadStatus.done,
    resultUrl: secureUrl,
  ));

  return secureUrl;
}

Future<String> _chunkedUploadBytes({
  required Uint8List bytes,
  required String filename,
  required CloudinarySignature sig,
  required String uploadUrl,
  void Function(double)? onProgress,
  void Function(UploadState)? onStateChange,
  dio.CancelToken? cancelToken,
}) async {
  final fileSize = bytes.length;
  final uploadId =
      '${DateTime.now().millisecondsSinceEpoch}-${filename.hashCode}';
  String? secureUrl;
  final dioClient = dio.Dio();

  onStateChange?.call(UploadState(
    fileName: filename,
    fileSize: fileSize,
    bytesSent: 0,
    percent: 0.0,
    status: UploadStatus.uploading,
  ));

  for (int start = 0; start < fileSize; start += kUploadChunkSize) {
    if (cancelToken?.isCancelled == true) {
      throw dio.DioException(
        requestOptions: dio.RequestOptions(path: uploadUrl),
        type: dio.DioExceptionType.cancel,
      );
    }
    final end =
        (start + kUploadChunkSize < fileSize) ? start + kUploadChunkSize : fileSize;
    final chunk = bytes.sublist(start, end);

    final formData = dio.FormData.fromMap({
      'api_key': sig.apiKey,
      'timestamp': sig.timestamp.toString(),
      'signature': sig.signature,
      'file': dio.MultipartFile.fromBytes(chunk, filename: filename),
    });

    final headers = {
      'X-Unique-Upload-Id': uploadId,
      'Content-Range': 'bytes $start-${end - 1}/$fileSize',
    };

    final res = await dioClient.post(
      uploadUrl,
      data: formData,
      options: dio.Options(headers: headers),
      cancelToken: cancelToken,
      onSendProgress: (sent, total) {
        final chunkProgress = sent;
        final totalSentBytes = start + chunkProgress;
        final totalPercent = totalSentBytes / fileSize;
        onProgress?.call(totalPercent);
        onStateChange?.call(UploadState(
          fileName: filename,
          fileSize: fileSize,
          bytesSent: totalSentBytes,
          percent: totalPercent,
          status: (totalSentBytes >= fileSize) ? UploadStatus.processing : UploadStatus.uploading,
        ));
      },
    );

    if (res.statusCode == null || res.statusCode! >= 400) {
      throw Exception(_friendlyCloudinaryError(res.statusCode ?? 500, res.data.toString()));
    }

    if (end >= fileSize) {
      final data = res.data is Map ? res.data : jsonDecode(res.data.toString());
      secureUrl = data['secure_url']?.toString();
    }
  }

  if (secureUrl == null || secureUrl.isEmpty) {
    throw Exception('Upload did not return a URL');
  }

  onStateChange?.call(UploadState(
    fileName: filename,
    fileSize: fileSize,
    bytesSent: fileSize,
    percent: 1.0,
    status: UploadStatus.done,
    resultUrl: secureUrl,
  ));

  return secureUrl;
}

String _friendlyCloudinaryError(int statusCode, String body) {
  String short;
  try {
    final data = jsonDecode(body) as Map<String, dynamic>;
    final msg = (data['error']?['message'] ?? '').toString();
    if (msg.toLowerCase().contains('file size too large')) {
      short = 'File exceeds the server size limit';
    } else if (msg.toLowerCase().contains('invalid') ||
        msg.toLowerCase().contains('signature')) {
      short = 'Authentication error — please retry';
    } else if (msg.isNotEmpty) {
      final sentence = msg.split('.').first.trim();
      short = sentence.length > 80 ? '${sentence.substring(0, 77)}…' : sentence;
    } else {
      short = 'Server error ($statusCode)';
    }
  } catch (_) {
    short = 'Server error ($statusCode)';
  }
  return 'Upload failed — $short. Try again.';
}

class ProgressMultipartRequest extends http.MultipartRequest {
  final void Function(int bytesSent, int totalBytes)? onProgress;

  ProgressMultipartRequest(
    String method,
    Uri url, {
    this.onProgress,
  }) : super(method, url);

  @override
  http.ByteStream finalize() {
    final byteStream = super.finalize();
    if (onProgress == null) return byteStream;

    final total = contentLength;
    int bytesSent = 0;

    final transformer = StreamTransformer<List<int>, List<int>>.fromHandlers(
      handleData: (data, sink) {
        bytesSent += data.length;
        onProgress!(bytesSent, total);
        sink.add(data);
      },
    );

    return http.ByteStream(byteStream.transform(transformer));
  }
}

Future<String> uploadFileToCloudinaryUnsigned({
  required String filePath,
  required String cloudName,
  required String uploadPreset,
  void Function(double progress)? onProgress,
}) async {
  final file = File(filePath);
  final fileSize = await file.length();
  if (fileSize == 0) {
    throw Exception('Upload rejected: captured file is empty (0 bytes).');
  }

  final uri = Uri.parse('https://api.cloudinary.com/v1_1/$cloudName/video/upload');
  final request = ProgressMultipartRequest(
    'POST',
    uri,
    onProgress: (sent, total) {
      if (total > 0) {
        onProgress?.call(sent / total);
      }
    },
  );

  request.fields['upload_preset'] = uploadPreset;
  request.fields['resource_type'] = 'video';

  final multipartFile = await http.MultipartFile.fromPath(
    'file',
    filePath,
  );
  request.files.add(multipartFile);

  final streamedResponse = await request.send();
  final response = await http.Response.fromStream(streamedResponse);

  if (response.statusCode >= 400) {
    throw Exception('Cloudinary upload failed (${response.statusCode}): ${response.body}');
  }

  final responseData = jsonDecode(response.body);
  final secureUrl = responseData['secure_url']?.toString();
  if (secureUrl == null || secureUrl.isEmpty) {
    throw Exception('Cloudinary upload returned no secure_url.');
  }

  return secureUrl;
}
