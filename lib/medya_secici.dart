import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import 'app_theme.dart';

enum MediaChoice { gallery, camera, files }

class SelectedMedia {
  const SelectedMedia({
    required this.name,
    required this.path,
    required this.bytes,
    required this.mimeType,
  });

  final String name;
  final String path;
  final Uint8List bytes;
  final String mimeType;
}

Future<MediaChoice?> showMediaPickerSheet(
  BuildContext context, {
  bool includeFiles = true,
}) {
  return showModalBottomSheet<MediaChoice>(
    context: context,
    backgroundColor: AppColors.kartYuzey,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: Icon(
              Icons.photo_library_outlined,
              color: AppColors.anaRenk,
            ),
            title: const Text('Galeriden Seç'),
            onTap: () => Navigator.pop(context, MediaChoice.gallery),
          ),
          ListTile(
            leading: Icon(Icons.camera_alt_outlined, color: AppColors.anaRenk),
            title: const Text('Kameradan Çek'),
            onTap: () => Navigator.pop(context, MediaChoice.camera),
          ),
          if (includeFiles)
            ListTile(
              leading: Icon(Icons.attach_file, color: AppColors.anaRenk),
              title: const Text('Dosyalardan Seç'),
              onTap: () => Navigator.pop(context, MediaChoice.files),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

Future<SelectedMedia?> pickMedia(
  BuildContext context,
  MediaChoice choice,
) async {
  try {
    if (choice == MediaChoice.files) {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const [
          'pdf',
          'zip',
          'dart',
          'js',
          'ts',
          'py',
          'java',
          'html',
          'css',
          'txt',
          'md',
          'png',
          'jpg',
          'jpeg',
          'webp',
        ],
      );
      if (file == null) return null;
      final fileSize = await file.length();
      if (fileSize == null) {
        _showMessage(context, 'Dosyanın boyutu okunamadı.');
        return null;
      }
      if (fileSize > 1024 * 1024) {
        _showMessage(context, 'Dosya boyutu 1 MB sınırını aşamaz.');
        return null;
      }
      final bytes = await file.readAsBytes();
      if (bytes.lengthInBytes > 1024 * 1024) {
        _showMessage(context, 'Dosya boyutu 1 MB sınırını aşamaz.');
        return null;
      }
      return SelectedMedia(
        name: file.name,
        path: file.path ?? '',
        bytes: bytes,
        mimeType: _mimeType(file.extension ?? ''),
      );
    }

    if (choice == MediaChoice.camera) {
      final permission = await Permission.camera.request();
      if (!permission.isGranted) {
        _showMessage(
          context,
          permission.isPermanentlyDenied
              ? 'Kamera izni kapalı. Ayarlardan izin verip tekrar deneyin.'
              : 'Kamera izni verilmedi.',
        );
        return null;
      }
    }

    final image = await ImagePicker().pickImage(
      source: choice == MediaChoice.camera
          ? ImageSource.camera
          : ImageSource.gallery,
      imageQuality: 80,
      maxWidth: 1600,
      maxHeight: 1600,
    );
    if (image == null) return null;
    final bytes = await image.readAsBytes();
    if (bytes.lengthInBytes > 1024 * 1024) {
      _showMessage(context, 'Fotoğraf boyutu 1 MB sınırını aşamaz.');
      return null;
    }
    return SelectedMedia(
      name: image.name,
      path: image.path,
      bytes: bytes,
      mimeType: _mimeType(image.name.split('.').last),
    );
  } on PlatformException catch (error) {
    _showMessage(
      context,
      error.code == 'camera_access_denied'
          ? 'Kamera izni verilmedi.'
          : 'Medya seçilemedi. İzinleri kontrol edip tekrar deneyin.',
    );
    return null;
  } on Exception {
    _showMessage(
      context,
      'Dosya açılamadı. Başka bir dosya seçip tekrar deneyin.',
    );
    return null;
  }
}

String _mimeType(String extension) => switch (extension.toLowerCase()) {
  'pdf' => 'application/pdf',
  'zip' => 'application/zip',
  'dart' => 'text/x-dart',
  'js' => 'text/javascript',
  'ts' => 'text/typescript',
  'py' => 'text/x-python',
  'java' => 'text/x-java-source',
  'html' => 'text/html',
  'css' => 'text/css',
  'txt' => 'text/plain',
  'md' => 'text/markdown',
  'png' => 'image/png',
  'jpg' || 'jpeg' => 'image/jpeg',
  'webp' => 'image/webp',
  _ => 'application/octet-stream',
};

void _showMessage(BuildContext context, String message) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}
