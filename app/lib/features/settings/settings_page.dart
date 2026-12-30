// SPDX-License-Identifier: GPL-3.0-only

import 'package:lingo_protocol/lingo_protocol.dart';
import 'package:material_ui/material_ui.dart';

import 'language_settings.dart';

const _panelColor = Color(0xF2101820);

/// Overlay settings for the cafe opening. Changes stay in [settings] for
/// this run. Closing returns to the scene that is still in progress.
class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.settings,
    required this.onPairSelected,
    required this.onEffectiveFromSelected,
    required this.onClose,
  });

  final LanguageSettings settings;
  final ValueChanged<LangPair> onPairSelected;
  final ValueChanged<EffectiveFrom> onEffectiveFromSelected;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Material(
      key: const Key('settings-page'),
      color: const Color(0xCC000000),
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560, maxHeight: 360),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Material(
                color: _panelColor,
                borderRadius: const BorderRadius.all(Radius.circular(16)),
                child: SingleChildScrollView(
                  key: const Key('settings-scroll'),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              '设置',
                              key: Key('settings-title'),
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextButton(
                            key: const Key('settings-close'),
                            onPressed: onClose,
                            child: const Text('返回'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text('语言路径', key: Key('settings-pair-heading')),
                      const SizedBox(height: 8),
                      for (final pair in kLaunchLanguagePairs)
                        _ChoiceTile(
                          key: Key('settings-pair-${languagePairKey(pair)}'),
                          label: languagePairLabel(pair),
                          selected:
                              settings.selectedPair.src == pair.src &&
                              settings.selectedPair.tgt == pair.tgt,
                          onTap: () => onPairSelected(pair),
                        ),
                      const SizedBox(height: 12),
                      const Text(
                        '生效时机',
                        key: Key('settings-effective-heading'),
                      ),
                      const SizedBox(height: 8),
                      _ChoiceTile(
                        key: const Key('settings-effective-next-line'),
                        label: '下一句',
                        selected:
                            settings.effectiveFrom == EffectiveFrom.nextLine,
                        onTap: () =>
                            onEffectiveFromSelected(EffectiveFrom.nextLine),
                      ),
                      _ChoiceTile(
                        key: const Key('settings-effective-next-scene'),
                        label: '下一场',
                        selected:
                            settings.effectiveFrom == EffectiveFrom.nextScene,
                        onTap: () =>
                            onEffectiveFromSelected(EffectiveFrom.nextScene),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        '默认下一句生效。选「下一场」后，当前这一场仍用原来的语言对。',
                        key: Key('settings-effective-note'),
                        style: TextStyle(fontSize: 12),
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

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          alignment: Alignment.centerLeft,
          backgroundColor: selected
              ? const Color(0xFF245C66)
              : const Color(0x00000000),
          foregroundColor: const Color(0xFFF7F1E6),
        ),
        child: Text(selected ? '● $label' : '○ $label'),
      ),
    );
  }
}
