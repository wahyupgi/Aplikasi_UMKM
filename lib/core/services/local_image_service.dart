import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../utils/id_generator.dart';

/// Layanan penyimpanan gambar lokal terkompresi (logo usaha & foto produk).
/// Gambar disimpan sebagai file di direktori dokumen aplikasi, bukan BLOB SQLite.
class LocalImageService {
  LocalImageService({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  Future<String?> pickAndSaveImage({
    required String subfolder,
    ImageSource source = ImageSource.gallery,
  }) async {
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 600,
      maxHeight: 600,
      imageQuality: 80,
    );
    if (picked == null) return null;

    final appDocDir = await getApplicationDocumentsDirectory();
    final targetDir = Directory(p.join(appDocDir.path, 'media', subfolder));
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }

    final ext = p.extension(picked.path).isNotEmpty
        ? p.extension(picked.path)
        : '.jpg';
    final fileName = '${IdGenerator.newUuid()}$ext';
    final targetPath = p.join(targetDir.path, fileName);

    final copiedFile = await File(picked.path).copy(targetPath);
    return copiedFile.path;
  }

  Future<void> deleteImageIfExists(String? path) async {
    if (path == null || path.trim().isEmpty) return;
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  }
}
