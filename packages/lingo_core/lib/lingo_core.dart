/// Narrative turn loop for Lingowander (语遇).
///
/// Pure Dart. The cafe opening CLI drives the session in this library.
/// Model output is checked against the lingo_protocol JSON Schemas at runtime.
library;

export 'src/cafe/cafe_opening.dart';
export 'src/ids.dart';
export 'src/log/replay.dart';
export 'src/log/session_log.dart';
export 'src/orchestration/model_caller.dart';
export 'src/orchestration/turn_runner.dart';
export 'src/prompts/prompt_manifest.dart';
export 'src/provider/mock_provider.dart';
export 'src/provider/model_provider.dart';
export 'src/render.dart';
export 'src/repo.dart';
export 'src/schema/json_schema_validator.dart';
export 'src/schema/schema_catalog.dart';
export 'src/task_type.dart';

/// Package name, so the app can link this library before the UI exists.
const String lingoCoreName = 'lingo_core';
