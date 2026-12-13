import 'package:flutter/material.dart';

import '../services/file_service.dart';
import '../theme.dart';

/// Attached files as tappable chips (opens the file). [onRemove] adds a delete cross.
class FileChips extends StatelessWidget {
  const FileChips({super.key, required this.files, this.onRemove});
  final List<StoredFile> files;
  final void Function(StoredFile f)? onRemove;

  Future<void> _open(BuildContext context, StoredFile f) async {
    try {
      await FileService.open(f);
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not open the file: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (files.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final f in files)
            InputChip(
              avatar: Icon(f.isImage ? Icons.image_outlined : Icons.attach_file_rounded, size: 16, color: AppColors.teal),
              label: Text('${f.name} · ${f.sizeText}', overflow: TextOverflow.ellipsis),
              onPressed: () => _open(context, f),
              onDeleted: onRemove == null ? null : () => onRemove!(f),
            ),
        ],
      ),
    );
  }
}

/// Photo thumbnails; tap to open full size. [onRemove] adds a delete button on each.
class PhotoStrip extends StatelessWidget {
  const PhotoStrip({super.key, required this.photos, this.onRemove});
  final List<StoredFile> photos;
  final void Function(StoredFile f)? onRemove;

  @override
  Widget build(BuildContext context) {
    if (photos.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: SizedBox(
        height: 84,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (final p in photos)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Stack(
                  children: [
                    GestureDetector(
                      onTap: () => FileService.open(p),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: FutureBuilder<String>(
                          future: FileService.url(p),
                          builder: (context, u) => u.hasData
                              ? Image.network(u.data!, width: 110, height: 84, fit: BoxFit.cover)
                              : Container(width: 110, height: 84, color: AppColors.tealSoft),
                        ),
                      ),
                    ),
                    if (onRemove != null)
                      Positioned(
                        top: 2,
                        right: 2,
                        child: InkWell(
                          onTap: () => onRemove!(p),
                          child: const CircleAvatar(radius: 11, backgroundColor: Colors.black54, child: Icon(Icons.close, size: 14, color: Colors.white)),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
