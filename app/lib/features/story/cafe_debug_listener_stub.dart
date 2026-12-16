// SPDX-License-Identifier: GPL-3.0-only

import 'cafe_debug_types.dart';

/// Web and other builds without `dart:io` have no debug listener.
Future<CafeDebugControl?> openCafeDebugListener({int? port}) async => null;
