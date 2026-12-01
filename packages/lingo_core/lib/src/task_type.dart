// SPDX-License-Identifier: GPL-3.0-only

/// Wire values of `task_type` in lingo_protocol common.
///
/// These strings are the contract. The schema definition that holds the enum
/// may be renamed; callers do not look up a `$defs` entry by name.
enum TaskType {
  scenePlan('scene_plan'),
  turn('turn'),
  bridge('bridge'),
  turnAnalysis('turn_analysis'),
  summarize('summarize'),
  skeleton('skeleton');

  const TaskType(this.wire);

  final String wire;

  static TaskType parse(String wire) {
    for (final type in TaskType.values) {
      if (type.wire == wire) return type;
    }
    throw FormatException('unknown task_type: $wire');
  }

  static Set<String> get wires =>
      TaskType.values.map((type) => type.wire).toSet();
}
