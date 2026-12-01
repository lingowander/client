// SPDX-License-Identifier: GPL-3.0-only

import 'dart:io';
import 'dart:ui' as ui;

const kPlaces = ['cafe', 'street', 'home'];
const kCharacters = ['mika', 'protagonist'];
const kExpressions = [
  'neutral',
  'smile',
  'happy',
  'surprised',
  'sad',
  'troubled',
];

class PlaceholderSet {
  const PlaceholderSet({required this.root, required this.low});

  final String root;
  final bool low;

  String background(String place) =>
      '$root/bg_${place}_${low ? '1280x720' : '1920x1080'}.webp';

  String sprite(String character, String expression) =>
      '${low ? '$root/low' : root}/${character}_$expression.png';
}

String? findPlaceholderRoot() {
  const fromEnv = String.fromEnvironment('ASSET_DIR');
  final candidates = <String>[
    if (fromEnv.isNotEmpty) fromEnv,
    '../../assets/placeholder',
    '../assets/placeholder',
    'assets/placeholder',
  ];
  for (final candidate in candidates) {
    if (File('$candidate/bg_cafe_1920x1080.webp').existsSync()) {
      return candidate;
    }
  }
  return null;
}

Future<ui.Image> decodeImageFile(String path) async {
  final bytes = await File(path).readAsBytes();
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  codec.dispose();
  return frame.image;
}

class StageImages {
  StageImages(this.backgrounds, this.sprites);

  final Map<String, ui.Image> backgrounds;
  final Map<String, ui.Image> sprites;

  static Future<StageImages> load(PlaceholderSet set) async {
    final backgrounds = <String, ui.Image>{};
    final sprites = <String, ui.Image>{};
    for (final place in kPlaces) {
      backgrounds[place] = await decodeImageFile(set.background(place));
    }
    for (final character in kCharacters) {
      for (final expression in kExpressions) {
        sprites['$character:$expression'] = await decodeImageFile(
          set.sprite(character, expression),
        );
      }
    }
    return StageImages(backgrounds, sprites);
  }
}
