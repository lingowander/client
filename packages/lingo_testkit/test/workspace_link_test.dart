// SPDX-License-Identifier: GPL-3.0-only

import 'package:lingo_testkit/lingo_testkit.dart';
import 'package:test/test.dart';

void main() {
  test('workspace 已链接 lingo_core 与 lingo_protocol', () {
    expect(linkedPlaceholderPackages, <String>['lingo_core', 'lingo_protocol']);
  });
}
