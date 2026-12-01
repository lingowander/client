// SPDX-License-Identifier: GPL-3.0-only

import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'placeholders.dart';

class Gate3Page extends StatefulWidget {
  const Gate3Page({super.key, required this.images});

  final StageImages images;

  @override
  State<Gate3Page> createState() => _Gate3PageState();
}

class _Gate3PageState extends State<Gate3Page>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 400),
  )..value = 1;
  var _place = 0;
  var _fromPlace = 0;
  var _mika = 0;
  var _hero = 0;

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    setState(() {
      _fromPlace = _place;
      _place = (_place + 1) % kPlaces.length;
      _mika = (_mika + 1) % kExpressions.length;
      _hero = (_hero + 2) % kExpressions.length;
    });
    await _fade.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final from = widget.images.backgrounds[kPlaces[_fromPlace]]!;
    final to = widget.images.backgrounds[kPlaces[_place]]!;
    return Scaffold(
      body: AnimatedBuilder(
        animation: _fade,
        builder: (context, _) {
          final t = _fade.value;
          return Stack(
            fit: StackFit.expand,
            children: [
              if (t < 1)
                Opacity(
                  opacity: (1 - t).clamp(0, 1),
                  child: _layer(from, ImageFit.cover, const Key('bg-from')),
                ),
              Opacity(
                opacity: t.clamp(0, 1),
                child: _layer(to, ImageFit.cover, const Key('bg-to')),
              ),
              _sprite(const Alignment(-0.8, 0.2), 'mika', _mika, 0.34),
              _sprite(
                const Alignment(0, 0.05),
                'mika',
                (_mika + 3) % kExpressions.length,
                0.28,
              ),
              _sprite(const Alignment(0.8, 0.2), 'protagonist', _hero, 0.34),
              Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  height: 120,
                  width: double.infinity,
                  color: const Color(0xCC101820),
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.all(16),
                  child: const Text(
                    '对白在走，立绘和背景交叉淡入。',
                    style: TextStyle(fontSize: 22),
                  ),
                ),
              ),
              Positioned(
                left: 16,
                top: 16,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xAA101820),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(
                      '${kPlaces[_place]} · mika ${kExpressions[_mika]} · protagonist ${kExpressions[_hero]}',
                      key: const Key('gate3-label'),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 16,
                top: 16,
                child: TextButton(
                  key: const Key('gate3-next'),
                  onPressed: _next,
                  child: const Text('切换'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _sprite(
    Alignment alignment,
    String character,
    int expression,
    double widthFactor,
  ) {
    final image =
        widget.images.sprites['$character:${kExpressions[expression]}']!;
    return Align(
      alignment: alignment,
      child: FractionallySizedBox(
        widthFactor: widthFactor,
        heightFactor: 0.8,
        child: _layer(
          image,
          ImageFit.contain,
          Key('sprite-$character-$expression'),
        ),
      ),
    );
  }

  Widget _layer(ui.Image image, ImageFit fit, Key key) {
    return RepaintBoundary(
      key: key,
      child: CustomPaint(
        painter: _ImagePainter(image, fit),
        child: const SizedBox.expand(),
      ),
    );
  }
}

enum ImageFit { cover, contain }

class _ImagePainter extends CustomPainter {
  _ImagePainter(this.image, this.fit);

  final ui.Image image;
  final ImageFit fit;

  @override
  void paint(Canvas canvas, Size size) {
    final src = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    final scale = fit == ImageFit.cover
        ? _max(size.width / src.width, size.height / src.height)
        : _min(size.width / src.width, size.height / src.height);
    final width = src.width * scale;
    final height = src.height * scale;
    final dst = fit == ImageFit.cover
        ? Rect.fromLTWH(
            (size.width - width) / 2,
            (size.height - height) / 2,
            width,
            height,
          )
        : Rect.fromLTWH(
            (size.width - width) / 2,
            size.height - height,
            width,
            height,
          );
    canvas.drawImageRect(
      image,
      src,
      dst,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(_ImagePainter oldDelegate) =>
      oldDelegate.image != image || oldDelegate.fit != fit;
}

double _max(double a, double b) => a > b ? a : b;

double _min(double a, double b) => a < b ? a : b;
