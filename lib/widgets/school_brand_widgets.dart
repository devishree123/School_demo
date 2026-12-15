import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../services/school_brand.dart';
import '../theme.dart';

/// The 44-pixel badge in an app header: the school's logo, or the plain school icon when none is set.
class SchoolLogoBox extends StatelessWidget {
  const SchoolLogoBox({super.key, this.size = 44});
  final double size;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: SchoolBrand.changed,
        builder: (context, _, _) {
          final logo = SchoolBrand.logo;
          if (logo == null) {
            return Icon(Icons.school, color: Colors.white, size: size * 0.55);
          }
          return Container(
            width: size,
            height: size,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
            child: Image.memory(logo, fit: BoxFit.contain, gaplessPlayback: true, errorBuilder: (_, _, _) => const Icon(Icons.school)),
          );
        },
      );
}

/// The school's name in a header; "School Platform" until a school has a name.
class SchoolNameText extends StatelessWidget {
  const SchoolNameText({super.key, required this.style});
  final TextStyle style;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: SchoolBrand.changed,
        builder: (context, _, _) => Text(SchoolBrand.name, style: style, maxLines: 1, overflow: TextOverflow.ellipsis),
      );
}

/// Pick, preview and remove a school logo. [value] is the base64 text to store ('' = none).
class LogoField extends StatefulWidget {
  const LogoField({super.key, required this.value, required this.onChanged});
  final String value;
  final ValueChanged<String> onChanged;

  @override
  State<LogoField> createState() => _LogoFieldState();
}

class _LogoFieldState extends State<LogoField> {
  String? _error;
  bool _busy = false;

  Future<void> _pick() async {
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      final picked = await FilePicker.pickFiles(type: FileType.image);
      if (picked.isEmpty) return;
      final Uint8List bytes = await picked.first.readAsBytes();
      widget.onChanged(await SchoolBrand.prepareLogo(bytes));
    } on FormatException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = 'Could not use that picture: $e';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bytes = SchoolBrand.decode(widget.value);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.tealSoft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.teal.withValues(alpha: 0.25)),
            ),
            clipBehavior: Clip.antiAlias,
            child: bytes == null
                ? const Icon(Icons.school_rounded, color: AppColors.teal, size: 30)
                : Padding(padding: const EdgeInsets.all(4), child: Image.memory(bytes, fit: BoxFit.contain)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Wrap(spacing: 8, runSpacing: 4, children: [
              OutlinedButton.icon(
                onPressed: _busy ? null : _pick,
                icon: const Icon(Icons.upload_rounded, size: 18),
                label: Text(bytes == null ? 'Choose logo' : 'Change logo'),
              ),
              if (bytes != null) TextButton(onPressed: () => widget.onChanged(''), child: const Text('Remove')),
            ]),
          ),
        ]),
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text('A square PNG or JPG works best. It is shown in every app of this school.',
              style: TextStyle(color: AppColors.muted, fontSize: 12)),
        ),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(_error!, style: const TextStyle(color: AppColors.danger))),
      ],
    );
  }
}
