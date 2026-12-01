// SPDX-License-Identifier: GPL-3.0-only

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:w1_06_gates/src/gate3_page.dart';
import 'package:w1_06_gates/src/placeholders.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('placeholder files keep grain and the agreed sizes', () async {
    final root = findPlaceholderRoot();
    expect(root, isNotNull);
    final mainSet = PlaceholderSet(root: root!, low: false);
    final lowSet = PlaceholderSet(root: root, low: true);
    final cafe = await decodeImageFile(mainSet.background('cafe'));
    expect(cafe.width, 1920);
    expect(cafe.height, 1080);
    expect(await _std(cafe), greaterThan(12));
    final low = await decodeImageFile(lowSet.background('street'));
    expect(low.width, 1280);
    expect(low.height, 720);
    final sprite = await decodeImageFile(mainSet.sprite('mika', 'smile'));
    expect(sprite.width, 720);
    expect(sprite.height, 1040);
    expect(await _hasFeather(sprite), isTrue);
    final lowSprite = await decodeImageFile(
      lowSet.sprite('protagonist', 'troubled'),
    );
    expect(lowSprite.width, 480);
    expect(lowSprite.height, 694);
  });

  testWidgets('crossfade swaps the named background without a solid fill', (
    tester,
  ) async {
    final root = findPlaceholderRoot();
    expect(root, isNotNull);
    late StageImages images;
    await tester.runAsync(() async {
      images = await StageImages.load(PlaceholderSet(root: root!, low: false));
    });
    await tester.pumpWidget(MaterialApp(home: Gate3Page(images: images)));
    await tester.pump();
    expect(find.textContaining('cafe · mika neutral'), findsOneWidget);
    expect(find.byKey(const Key('bg-to')), findsOneWidget);

    await tester.tap(find.byKey(const Key('gate3-next')));
    await tester.pump();
    expect(find.byKey(const Key('bg-from')), findsOneWidget);
    expect(find.byKey(const Key('bg-to')), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('street · mika smile'), findsOneWidget);
    expect(find.byKey(const Key('bg-from')), findsNothing);
  });
}

Future<double> _std(ui.Image image) async {
  final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  final bytes = data.buffer.asUint8List();
  var count = 0;
  var sum = 0.0;
  var sumSq = 0.0;
  for (var i = 0; i < bytes.length; i += 64 * 4) {
    final value = bytes[i].toDouble();
    sum += value;
    sumSq += value * value;
    count++;
  }
  final mean = sum / count;
  return math.sqrt(sumSq / count - mean * mean);
}

Future<bool> _hasFeather(ui.Image image) async {
  final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  final bytes = data.buffer.asUint8List();
  var clear = false;
  var opaque = false;
  var partial = false;
  for (var i = 3; i < bytes.length; i += 16 * 4) {
    final alpha = bytes[i];
    if (alpha == 0) clear = true;
    if (alpha == 255) opaque = true;
    if (alpha > 0 && alpha < 255) partial = true;
  }
  return clear && opaque && partial;
}
