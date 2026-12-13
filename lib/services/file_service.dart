import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:url_launcher/url_launcher.dart';

import 'auth_service.dart';

/// A file stored in Firebase Storage and listed on a homework or event document.
class StoredFile {
  StoredFile({required this.name, required this.path, required this.size, required this.contentType});

  factory StoredFile.fromMap(Map<String, dynamic> m) => StoredFile(
        name: '${m['name'] ?? ''}',
        path: '${m['path'] ?? ''}',
        size: (m['size'] as num?)?.toInt() ?? 0,
        contentType: '${m['contentType'] ?? ''}',
      );

  Map<String, dynamic> toMap() => {'name': name, 'path': path, 'size': size, 'contentType': contentType};

  final String name;

  /// Storage path, e.g. schools/{schoolId}/homework/{homeworkId}/1712345678_worksheet.pdf
  final String path;
  final int size;
  final String contentType;

  bool get isImage => contentType.startsWith('image/');
  String get sizeText => size >= 1 << 20 ? '${(size / (1 << 20)).toStringAsFixed(1)} MB' : '${(size / 1024).ceil()} KB';

  static List<StoredFile> listFrom(dynamic raw) =>
      [for (final m in (raw as List<dynamic>? ?? const [])) if (m is Map<String, dynamic>) StoredFile.fromMap(m)];
}

/// Homework files and event photos in Firebase Storage.
///
///   Storage  schools/{schoolId}/homework/{homeworkId}/{time}_{name}   (PDF, image, Word, PowerPoint, Excel, text; up to 10 MB)
///   Storage  schools/{schoolId}/events/{eventId}/{time}_{name}        (images; up to 5 MB)
///   Firestore homework/{id}.attachments[] and events/{id}.photos[] list them ({name, path, size, contentType}).
///
/// storage.rules check the same people as Firestore: only the teacher who posted the homework (or the admin)
/// adds files to it, and only those who can read the homework (its class's teachers, parents and students)
/// can open them. Event photos: the event's author or the admin adds them; whoever can see the event opens them.
class FileService {
  /// Switched on once the project is on the Blaze plan and the Storage bucket exists
  /// (Firebase Console > Storage > Get started), then `firebase deploy --only storage`.
  static const enabled = false;

  static const maxHomeworkBytes = 10 * 1024 * 1024;
  static const maxPhotoBytes = 5 * 1024 * 1024;
  static const maxFilesPerItem = 5;

  static const _types = {
    'pdf': 'application/pdf',
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'webp': 'image/webp',
    'doc': 'application/msword',
    'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'ppt': 'application/vnd.ms-powerpoint',
    'pptx': 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    'xls': 'application/vnd.ms-excel',
    'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'txt': 'text/plain',
  };
  static const _imageExt = ['jpg', 'jpeg', 'png', 'webp'];

  static final _storage = FirebaseStorage.instance;

  static String _safe(String name) {
    final cleaned = name.replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '_');
    return cleaned.length > 80 ? cleaned.substring(cleaned.length - 80) : cleaned;
  }

  /// Lets the teacher pick a file and attaches it to their homework. Returns false if nothing was picked.
  static Future<bool> attachToHomework(String schoolId, String homeworkId, int alreadyAttached) => _pickAndUpload(
        schoolId: schoolId,
        folder: 'homework',
        docId: homeworkId,
        listField: 'attachments',
        allowed: _types.keys.toList(),
        maxBytes: maxHomeworkBytes,
        alreadyAttached: alreadyAttached,
      );

  /// Lets the event's author pick a photo and adds it to the event. Returns false if nothing was picked.
  static Future<bool> addEventPhoto(String schoolId, String eventId, int alreadyAttached) => _pickAndUpload(
        schoolId: schoolId,
        folder: 'events',
        docId: eventId,
        listField: 'photos',
        allowed: _imageExt,
        maxBytes: maxPhotoBytes,
        alreadyAttached: alreadyAttached,
      );

  static Future<bool> _pickAndUpload({
    required String schoolId,
    required String folder,
    required String docId,
    required String listField,
    required List<String> allowed,
    required int maxBytes,
    required int alreadyAttached,
  }) async {
    if (!enabled) throw StateError('File uploads are not switched on yet.');
    if (alreadyAttached >= maxFilesPerItem) throw StateError('Up to $maxFilesPerItem files can be added.');
    final picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: allowed);
    if (picked.isEmpty) return false;
    final f = picked.first;
    final ext = (f.extension ?? '').replaceFirst('.', '').toLowerCase();
    final type = _types[ext];
    if (type == null || !allowed.contains(ext)) throw StateError('That kind of file is not allowed.');
    final bytes = await f.readAsBytes();
    if (bytes.length > maxBytes) throw StateError('That file is too big. The limit is ${maxBytes >> 20} MB.');

    final path = 'schools/$schoolId/$folder/$docId/${DateTime.now().millisecondsSinceEpoch}_${_safe(f.name)}';
    await _storage.ref(path).putData(
          bytes,
          SettableMetadata(contentType: type, customMetadata: {'uploadedBy': AuthService.profile?.uid ?? ''}),
        );
    final file = StoredFile(name: f.name, path: path, size: bytes.length, contentType: type);
    try {
      await AuthService.db.collection('schools').doc(schoolId).collection(folder).doc(docId).update({
        listField: FieldValue.arrayUnion([file.toMap()]),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      await _storage.ref(path).delete().catchError((_) {});
      rethrow;
    }
    return true;
  }

  /// Removes a file from a homework or event (and from Storage).
  static Future<void> remove(String schoolId, String folder, String docId, String listField, StoredFile file) async {
    await AuthService.db.collection('schools').doc(schoolId).collection(folder).doc(docId).update({
      listField: FieldValue.arrayRemove([file.toMap()]),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await _storage.ref(file.path).delete().catchError((_) {});
  }

  /// Deletes every file of a homework or event that is being deleted.
  static Future<void> removeAll(List<StoredFile> files) async {
    for (final f in files) {
      await _storage.ref(f.path).delete().catchError((_) {});
    }
  }

  static final _urls = <String, Future<String>>{};

  /// A short-lived download link (cached while the app runs).
  static Future<String> url(StoredFile f) => _urls[f.path] ??= _storage.ref(f.path).getDownloadURL();

  /// Opens the file in a new tab / the device's viewer.
  static Future<void> open(StoredFile f) async {
    await launchUrl(Uri.parse(await url(f)), mode: LaunchMode.externalApplication);
  }
}
