import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import 'auth_service.dart';
import 'school_directory.dart';

/// A school's own name and logo, shown in every app header instead of "School Platform".
///
///   schools/{schoolId} { name, logo (base64 PNG, shrunk to fit), phone, address, contactEmail }
///
/// The logo is stored inside the school record (a small PNG), so no file storage plan is needed.
/// The owner sets it when adding a school; the school admin can change it under School profile.
class SchoolBrand {
  static const defaultName = 'School Platform';

  /// Longest side of a stored logo, in pixels.
  static const logoSide = 256;

  /// A stored logo is at most this many base64 characters (the database rules enforce the same).
  static const maxLogoChars = 200000;

  static String name = defaultName;
  static Uint8List? logo;

  /// Bumped whenever the name or logo changes, so headers redraw.
  static final changed = ValueNotifier<int>(0);

  /// Reads the brand from a school record. A school with no name or logo keeps the defaults.
  static void load(Map<String, dynamic>? school) {
    final n = '${school?['name'] ?? ''}'.trim();
    name = n.isEmpty ? defaultName : n;
    logo = decode('${school?['logo'] ?? ''}');
    changed.value++;
  }

  static void reset() => load(null);

  /// base64 text from the database to image bytes; null when empty or not valid.
  static Uint8List? decode(String data) {
    if (data.isEmpty) return null;
    try {
      return base64Decode(data);
    } catch (_) {
      return null;
    }
  }

  /// Shrinks a picked picture to a small PNG and returns it as base64 text ready to store.
  /// Throws a readable [FormatException] when the file is not a picture or is still too large.
  static Future<String> prepareLogo(Uint8List picked) async {
    ui.Codec codec;
    try {
      codec = await ui.instantiateImageCodec(picked, targetWidth: logoSide);
    } catch (_) {
      throw const FormatException(
        'That file is not a picture. Please choose a PNG or JPG.',
      );
    }
    final frame = await codec.getNextFrame();
    final img = frame.image;
    // A wide picture is shrunk by width; a tall one is shrunk again by height.
    ui.Image fitted = img;
    if (img.height > logoSide) {
      final c2 = await ui.instantiateImageCodec(picked, targetHeight: logoSide);
      fitted = (await c2.getNextFrame()).image;
    }
    final bytes = (await fitted.toByteData(format: ui.ImageByteFormat.png))
        ?.buffer
        .asUint8List();
    if (bytes == null)
      throw const FormatException('That picture could not be read.');
    final text = base64Encode(bytes);
    if (text.length > maxLogoChars) {
      throw const FormatException(
        'That logo is too detailed. Please choose a simpler or smaller picture.',
      );
    }
    return text;
  }

  /// Saves the school's details. [logoBase64] null keeps the logo; '' removes it.
  /// Used by the school admin (the database rules allow only these fields).
  static Future<void> save(
    String schoolId, {
    required String name,
    String phone = '',
    String address = '',
    String contactEmail = '',
    String? logoBase64,
  }) async {
    if (name.trim().isEmpty)
      throw ArgumentError('Please enter the school name.');
    final data = <String, dynamic>{
      'name': name.trim(),
      'phone': phone.trim(),
      'address': address.trim(),
      'contactEmail': contactEmail.trim(),
    };
    if (logoBase64 != null) data['logo'] = logoBase64;
    final ref = AuthService.db.collection('schools').doc(schoolId);
    await ref.update(data);
    await SchoolDirectory.rename(schoolId, name.trim());
    // The signed-in admin sees the change straight away.
    if (AuthService.profile?.schoolId == schoolId)
      load((await ref.get()).data());
  }
}
