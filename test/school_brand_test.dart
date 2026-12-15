import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/services/school_brand.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a school with no name or logo keeps the default look', () {
    SchoolBrand.load({'name': '  '});
    expect(SchoolBrand.name, SchoolBrand.defaultName);
    expect(SchoolBrand.logo, isNull);
  });

  test('the school name and logo are read from the school record', () {
    SchoolBrand.load({'name': 'Green Valley School', 'logo': base64Encode([1, 2, 3])});
    expect(SchoolBrand.name, 'Green Valley School');
    expect(SchoolBrand.logo, [1, 2, 3]);
    SchoolBrand.reset();
    expect(SchoolBrand.name, SchoolBrand.defaultName);
  });

  test('a broken logo is ignored', () {
    expect(SchoolBrand.decode('%%%not base64'), isNull);
    expect(SchoolBrand.decode(''), isNull);
  });

  test('a picked picture is shrunk to a small PNG; a non-picture is refused', () async {
    final rec = ui.PictureRecorder();
    ui.Canvas(rec).drawRect(const ui.Rect.fromLTWH(0, 0, 800, 400), ui.Paint()..color = const ui.Color(0xFF9B1B3D));
    final img = await rec.endRecording().toImage(800, 400);
    final png = (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    final text = await SchoolBrand.prepareLogo(png);
    expect(text.length, lessThan(SchoolBrand.maxLogoChars));
    final out = await (await ui.instantiateImageCodec(base64Decode(text))).getNextFrame();
    expect(out.image.width, lessThanOrEqualTo(SchoolBrand.logoSide));
    expect(out.image.height, lessThanOrEqualTo(SchoolBrand.logoSide));
    await expectLater(SchoolBrand.prepareLogo(utf8.encode('hello')), throwsFormatException);
  });
}
