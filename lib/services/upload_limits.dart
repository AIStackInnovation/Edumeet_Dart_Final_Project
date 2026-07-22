// ============================================================
// EduMeet — Cloudinary free-plan upload limits
// !! Raise these constants if the Cloudinary account is upgraded !!
// Free plan hard limits (as of 2024):
//   Images / PDFs / raw files → 10 MB
//   Videos                    → 100 MB
// ============================================================

/// Max bytes for image uploads (jpg/png/webp/heic).
const int kMaxImageBytes = 10 * 1024 * 1024; // 10 MB

/// Max bytes for document uploads (pdf/doc/docx/ppt/zip/other).
const int kMaxDocBytes = 10 * 1024 * 1024; // 10 MB

/// Max bytes for video uploads (mp4/mov/mkv/webm).
const int kMaxVideoBytes = 100 * 1024 * 1024; // 100 MB

/// Chunk size for chunked uploads (always used for video).
const int kUploadChunkSize = 6 * 1024 * 1024; // 6 MB chunks

/// File category enum used to pick the right limit + Cloudinary resource_type.
enum FileCategory { image, video, doc }

/// Detect file category from extension.
FileCategory detectFileCategory(String filename) {
  final ext = filename.split('.').last.toLowerCase();
  const videoExts = {'mp4', 'mov', 'mkv', 'webm', 'avi', 'm4v'};
  const imageExts = {'jpg', 'jpeg', 'png', 'webp', 'heic', 'heif', 'gif', 'bmp'};
  if (videoExts.contains(ext)) return FileCategory.video;
  if (imageExts.contains(ext)) return FileCategory.image;
  return FileCategory.doc;
}

/// Returns the byte limit for a given category.
int limitForCategory(FileCategory cat) {
  switch (cat) {
    case FileCategory.video:
      return kMaxVideoBytes;
    case FileCategory.image:
      return kMaxImageBytes;
    case FileCategory.doc:
      return kMaxDocBytes;
  }
}

/// Returns the Cloudinary resource_type string for a given category.
String resourceTypeForCategory(FileCategory cat) {
  switch (cat) {
    case FileCategory.video:
      return 'video';
    case FileCategory.image:
      return 'image';
    case FileCategory.doc:
      return 'auto'; // 'auto' handles raw/pdf correctly with signed upload
  }
}

/// Human-readable size string, e.g. "14.3 MB".
String fmtBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
}

/// Friendly error message shown when a file exceeds the limit.
String fileTooLargeMessage(int fileBytes) =>
    'This file is ${fmtBytes(fileBytes)} — '
    'documents and images can be up to ${fmtBytes(kMaxDocBytes)} '
    '(videos up to ${fmtBytes(kMaxVideoBytes)}). '
    'Please compress or pick a smaller file.';
