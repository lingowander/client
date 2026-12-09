// SPDX-License-Identifier: GPL-3.0-only

/// OpenAI-compatible streaming provider.
///
/// Kept out of `lingo_core.dart` so the core library does not import the HTTP
/// client. Import this library only from the CLI or a caller that has dart:io.
library;

export 'src/provider/openai_compatible_provider.dart';
