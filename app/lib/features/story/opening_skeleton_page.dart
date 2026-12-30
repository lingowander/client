// SPDX-License-Identifier: GPL-3.0-only

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'cafe_chrome.dart';

/// Placeholder identity shown on the mock default protagonist card.
const kMockSkeletonIdentity = '占位：身份待定';

/// Placeholder motive shown on the mock default protagonist card.
const kMockSkeletonMotive = '占位：动机待定';

const _cardColor = Color(0xB4101820);

/// First screen after launch. Shows a mock default protagonist card.
/// Nothing needs to be filled in. Confirming starts the existing cafe opening.
class OpeningSkeletonPage extends StatefulWidget {
  const OpeningSkeletonPage({super.key, required this.onConfirm});

  final VoidCallback onConfirm;

  @override
  State<OpeningSkeletonPage> createState() => _OpeningSkeletonPageState();
}

class _OpeningSkeletonPageState extends State<OpeningSkeletonPage> {
  @override
  void initState() {
    super.initState();
    unawaited(applyCafeChrome());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              child: Material(
                key: const Key('skeleton-card'),
                color: _cardColor,
                borderRadius: const BorderRadius.all(Radius.circular(16)),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        '默认主角卡',
                        key: Key('skeleton-title'),
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Color(0xFF245C66),
                            borderRadius: BorderRadius.all(Radius.circular(8)),
                          ),
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            child: Text('mock', key: Key('skeleton-mock')),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        '这是 mock 默认骨架，不是模型生成。',
                        key: Key('skeleton-note'),
                      ),
                      const SizedBox(height: 16),
                      const Text('身份', key: Key('skeleton-identity-label')),
                      const SizedBox(height: 4),
                      const Text(
                        kMockSkeletonIdentity,
                        key: Key('skeleton-identity'),
                        style: TextStyle(fontSize: 18),
                      ),
                      const SizedBox(height: 12),
                      const Text('动机', key: Key('skeleton-motive-label')),
                      const SizedBox(height: 4),
                      const Text(
                        kMockSkeletonMotive,
                        key: Key('skeleton-motive'),
                        style: TextStyle(fontSize: 18),
                      ),
                      const SizedBox(height: 16),
                      const Text('不填也可以开始。', key: Key('skeleton-skip-note')),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: FilledButton(
                          key: const Key('skeleton-confirm'),
                          onPressed: widget.onConfirm,
                          child: const Text('确认'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
