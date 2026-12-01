// SPDX-License-Identifier: GPL-3.0-only
// Generated from packages/lingo_protocol/schema/*.schema.json.
// Do not edit by hand. Regenerate with:
//
//   python3 packages/lingo_protocol/tool/generate_types.py
//
// CI runs that script with --check and fails when this file is stale.

import 'dart:convert';

import '../decode.dart';
import 'common.dart';
import 'enums.dart';

/// 实例不可变，相等性按字段值比较。
final class TurnOutputLine {
  factory TurnOutputLine({
    required String lineId,
    required String lang,
    required String text,
    required TurnOutputLineExpression expression,
    String? translation,
  }) {
    checkIdToken(lineId, 'lineId');
    checkLanguageCode(lang, 'lang');
    validateString(text, 'text', minLength: 1, maxLength: 480);
    if (translation != null) {
      validateString(translation, 'translation', minLength: 1, maxLength: 480);
    }
    return TurnOutputLine._(
      lineId: lineId,
      lang: lang,
      text: text,
      expression: expression,
      translation: translation,
    );
  }

  const TurnOutputLine._({
    required this.lineId,
    required this.lang,
    required this.text,
    required this.expression,
    this.translation,
  });

  factory TurnOutputLine.fromJson(Object? json, {String path = ''}) {
    final jsonMap = readObject(json, path, const {
      'line_id',
      'lang',
      'text',
      'expression',
      'translation',
    });
    final lineId = readRequiredString(
      jsonMap,
      'line_id',
      path,
      check: checkIdToken,
    );
    final lang = readRequiredString(
      jsonMap,
      'lang',
      path,
      check: checkLanguageCode,
    );
    final text = readRequiredString(
      jsonMap,
      'text',
      path,
      minLength: 1,
      maxLength: 480,
    );
    final expression = readRequiredEnum(
      jsonMap,
      'expression',
      path,
      TurnOutputLineExpression.byWire,
    );
    final translation = readOptionalString(
      jsonMap,
      'translation',
      path,
      minLength: 1,
      maxLength: 480,
    );
    return TurnOutputLine._(
      lineId: lineId,
      lang: lang,
      text: text,
      expression: expression,
      translation: translation,
    );
  }

  /// 台词 id，供 proposed_events.evidence_line_ids 引用。方案页提案，v0 必填。
  final String lineId;

  /// 这句 text 的语言。
  final String lang;

  /// 玩家可见的台词。学习回合里这是目标语文本。文档没有字数上限，480 是工程护栏，按 Unicode 码点计。
  final String text;

  /// 本句的表情标签，同时给立绘使用。提案，待评审。技术方案示例在台词上写了 emotion=warm，在 image_requests 上写了
  /// expression=smile，两处不一致，而且文档没有已定的表情枚举（表情数量待美术确定）。v0 只保留这一个表情字段，不再设置
  /// emotion。warm 不是合法值。代码如何把枚举映射到立绘资源键，不在本 schema 里。
  final TurnOutputLineExpression expression;

  /// 可选，不在 required 里。待定：译文由谁生成。省略表示本句不带译文。不另设译文语言字段。文档没有字数上限，480 是工程护栏，按 Unicode
  /// 码点计。
  final String? translation;

  Map<String, Object?> toJson() {
    return {
      'line_id': lineId,
      'lang': lang,
      'text': text,
      'expression': expression.wire,
      'translation': ?translation,
    };
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is TurnOutputLine &&
            lineId == other.lineId &&
            lang == other.lang &&
            text == other.text &&
            expression == other.expression &&
            translation == other.translation;
  }

  @override
  int get hashCode =>
      Object.hashAll([lineId, lang, text, expression, translation]);

  @override
  String toString() => '$runtimeType(${jsonEncode(toJson())})';
}

/// 实例不可变，相等性按字段值比较。
final class TurnOutputChoice {
  factory TurnOutputChoice({
    required String id,
    required String lang,
    required String text,
    required String intent,
  }) {
    checkIdToken(id, 'id');
    checkLanguageCode(lang, 'lang');
    validateString(text, 'text', minLength: 1, maxLength: 240);
    checkIdToken(intent, 'intent');
    return TurnOutputChoice._(id: id, lang: lang, text: text, intent: intent);
  }

  const TurnOutputChoice._({
    required this.id,
    required this.lang,
    required this.text,
    required this.intent,
  });

  factory TurnOutputChoice.fromJson(Object? json, {String path = ''}) {
    final jsonMap = readObject(json, path, const {
      'id',
      'lang',
      'text',
      'intent',
    });
    final id = readRequiredString(jsonMap, 'id', path, check: checkIdToken);
    final lang = readRequiredString(
      jsonMap,
      'lang',
      path,
      check: checkLanguageCode,
    );
    final text = readRequiredString(
      jsonMap,
      'text',
      path,
      minLength: 1,
      maxLength: 240,
    );
    final intent = readRequiredString(
      jsonMap,
      'intent',
      path,
      check: checkIdToken,
    );
    return TurnOutputChoice._(id: id, lang: lang, text: text, intent: intent);
  }

  /// 小写标识。用于角色、台词、选项、节拍、薄弱点、语义键、descriptor、intent
  /// 和镜头标签。不是封闭词表。TurnId、ProfileId、EventId、SceneId 和 PromptId 不用这个定义。
  final String id;

  /// 选项文本的语言。技术方案示例没有这个字段，方案页提案补上。v0 在选项对象里定为必填，因为选项和台词一样是玩家可见文本。
  final String lang;

  /// 玩家可见的选项文本。文档没有字数上限，240 是工程护栏，按 Unicode 码点计。
  final String text;

  /// 选项意图标签，例如 order_drink。不是封闭词表。
  final String intent;

  Map<String, Object?> toJson() {
    return {'id': id, 'lang': lang, 'text': text, 'intent': intent};
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is TurnOutputChoice &&
            id == other.id &&
            lang == other.lang &&
            text == other.text &&
            intent == other.intent;
  }

  @override
  int get hashCode => Object.hashAll([id, lang, text, intent]);

  @override
  String toString() => '$runtimeType(${jsonEncode(toJson())})';
}

/// 实例不可变，相等性按字段值比较。
final class TurnOutputSceneState {
  factory TurnOutputSceneState({
    required String beatId,
    String? nextBeatHint,
    required TurnOutputSceneStateGoalProgress goalProgress,
    required double tension,
  }) {
    checkIdToken(beatId, 'beatId');
    if (nextBeatHint != null) {
      checkIdToken(nextBeatHint, 'nextBeatHint');
    }
    checkUnitInterval(tension, 'tension');
    return TurnOutputSceneState._(
      beatId: beatId,
      nextBeatHint: nextBeatHint,
      goalProgress: goalProgress,
      tension: tension,
    );
  }

  const TurnOutputSceneState._({
    required this.beatId,
    this.nextBeatHint,
    required this.goalProgress,
    required this.tension,
  });

  factory TurnOutputSceneState.fromJson(Object? json, {String path = ''}) {
    final jsonMap = readObject(json, path, const {
      'beat_id',
      'next_beat_hint',
      'goal_progress',
      'tension',
    });
    final beatId = readRequiredString(
      jsonMap,
      'beat_id',
      path,
      check: checkIdToken,
    );
    final nextBeatHint = readOptionalString(
      jsonMap,
      'next_beat_hint',
      path,
      check: checkIdToken,
    );
    final goalProgress = readRequiredEnum(
      jsonMap,
      'goal_progress',
      path,
      TurnOutputSceneStateGoalProgress.byWire,
    );
    final tension = readRequiredNumber(
      jsonMap,
      'tension',
      path,
      check: checkUnitInterval,
    );
    return TurnOutputSceneState._(
      beatId: beatId,
      nextBeatHint: nextBeatHint,
      goalProgress: goalProgress,
      tension: tension,
    );
  }

  /// 当前节拍 id。
  final String beatId;

  /// 可选。模型建议的下一节拍。是否转场由代码决定。方案页提案。
  final String? nextBeatHint;

  /// 本场目标推进，取自技术方案示例。
  final TurnOutputSceneStateGoalProgress goalProgress;

  /// 场面张力。示例值为 0.4。不向玩家展示。
  final double tension;

  Map<String, Object?> toJson() {
    return {
      'beat_id': beatId,
      'next_beat_hint': ?nextBeatHint,
      'goal_progress': goalProgress.wire,
      'tension': tension,
    };
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is TurnOutputSceneState &&
            beatId == other.beatId &&
            nextBeatHint == other.nextBeatHint &&
            goalProgress == other.goalProgress &&
            tension == other.tension;
  }

  @override
  int get hashCode =>
      Object.hashAll([beatId, nextBeatHint, goalProgress, tension]);

  @override
  String toString() => '$runtimeType(${jsonEncode(toJson())})';
}

/// 实例不可变，相等性按字段值比较。
final class TurnOutputProposedEvent {
  factory TurnOutputProposedEvent({
    required String eventKey,
    List<String>? evidenceLineIds,
    required String evidence,
  }) {
    checkEventKey(eventKey, 'eventKey');
    final frozenEvidenceLineIds = evidenceLineIds == null
        ? null
        : List<String>.unmodifiable(evidenceLineIds);
    if (frozenEvidenceLineIds != null) {
      if (frozenEvidenceLineIds.length > 8) {
        throw LingoProtocolException(
          path: 'evidenceLineIds',
          message: '最多允许 8 项，实际有 ${frozenEvidenceLineIds.length} 项。',
        );
      }
      for (final item in frozenEvidenceLineIds) {
        checkIdToken(item, 'evidenceLineIds');
      }
    }
    validateString(evidence, 'evidence', minLength: 1, maxLength: 800);
    return TurnOutputProposedEvent._(
      eventKey: eventKey,
      evidenceLineIds: frozenEvidenceLineIds,
      evidence: evidence,
    );
  }

  const TurnOutputProposedEvent._({
    required this.eventKey,
    this.evidenceLineIds,
    required this.evidence,
  });

  factory TurnOutputProposedEvent.fromJson(Object? json, {String path = ''}) {
    final jsonMap = readObject(json, path, const {
      'event_key',
      'evidence_line_ids',
      'evidence',
    });
    final eventKey = readRequiredString(
      jsonMap,
      'event_key',
      path,
      check: checkEventKey,
    );
    final evidenceLineIds = readOptionalList(
      jsonMap,
      'evidence_line_ids',
      path,
      (item, itemPath) => readStringItem(item, itemPath, check: checkIdToken),
      maxItems: 8,
    );
    final evidence = readRequiredString(
      jsonMap,
      'evidence',
      path,
      minLength: 1,
      maxLength: 800,
    );
    return TurnOutputProposedEvent._(
      eventKey: eventKey,
      evidenceLineIds: evidenceLineIds,
      evidence: evidence,
    );
  }

  /// 故事事件键，至少两段、用点分开，例如 cafe.remembered_order。这不是
  /// EventId。是否落在本场允许结算的事件键里，由代码做后续语义校验，不在本 schema 里列白名单。
  final String eventKey;

  /// 可选。支撑这条提议的台词 id，最多 8 个。方案页提案。schema 不要求这些 id 一定出现在 lines 里。文档没有个数上限，这是工程护栏。
  final List<String>? evidenceLineIds;

  /// 提议这条事件的依据。不是玩家可见文本。文档没有字数上限，800 是工程护栏，按 Unicode 码点计。
  final String evidence;

  Map<String, Object?> toJson() {
    return {
      'event_key': eventKey,
      if (evidenceLineIds != null) 'evidence_line_ids': [...evidenceLineIds!],
      'evidence': evidence,
    };
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is TurnOutputProposedEvent &&
            eventKey == other.eventKey &&
            deepListEquals(evidenceLineIds, other.evidenceLineIds) &&
            evidence == other.evidence;
  }

  @override
  int get hashCode =>
      Object.hashAll([eventKey, deepListHash(evidenceLineIds), evidence]);

  @override
  String toString() => '$runtimeType(${jsonEncode(toJson())})';
}

/// 实例不可变，相等性按字段值比较。
final class TurnOutputImageRequest {
  factory TurnOutputImageRequest({
    required TurnOutputImageRequestSlot slot,
    required TurnOutputImageRequestPriority priority,
    String? npcId,
    String? semanticKey,
    String? camera,
  }) {
    if (npcId != null) {
      checkIdToken(npcId, 'npcId');
    }
    if (semanticKey != null) {
      checkIdToken(semanticKey, 'semanticKey');
    }
    if (camera != null) {
      checkIdToken(camera, 'camera');
    }
    return TurnOutputImageRequest._(
      slot: slot,
      priority: priority,
      npcId: npcId,
      semanticKey: semanticKey,
      camera: camera,
    );
  }

  const TurnOutputImageRequest._({
    required this.slot,
    required this.priority,
    this.npcId,
    this.semanticKey,
    this.camera,
  });

  factory TurnOutputImageRequest.fromJson(Object? json, {String path = ''}) {
    final jsonMap = readObject(json, path, const {
      'slot',
      'priority',
      'npc_id',
      'semantic_key',
      'camera',
    });
    final slot = readRequiredEnum(
      jsonMap,
      'slot',
      path,
      TurnOutputImageRequestSlot.byWire,
    );
    final priority = readRequiredEnum(
      jsonMap,
      'priority',
      path,
      TurnOutputImageRequestPriority.byWire,
    );
    final npcId = readOptionalString(
      jsonMap,
      'npc_id',
      path,
      check: checkIdToken,
    );
    final semanticKey = readOptionalString(
      jsonMap,
      'semantic_key',
      path,
      check: checkIdToken,
    );
    final camera = readOptionalString(
      jsonMap,
      'camera',
      path,
      check: checkIdToken,
    );
    return TurnOutputImageRequest._(
      slot: slot,
      priority: priority,
      npcId: npcId,
      semanticKey: semanticKey,
      camera: camera,
    );
  }

  /// 槽位类型：背景、立绘、关键 CG。取自技术方案示例和图像管线说明。这里的 expression 是槽位种类，不是表情取值；表情取值只在
  /// lines[].expression。
  final TurnOutputImageRequestSlot slot;

  /// 优先级。技术方案示例只有 low 和 normal，v0 不另加取值。
  final TurnOutputImageRequestPriority priority;

  /// 相关角色。技术方案示例里的字段名是 npc，数据模型用 npc_id。v0 用 npc_id。立绘槽位预期会带它，但 schema 不对槽位做条件必填。
  final String? npcId;

  /// 资产语义键。技术方案示例里的字段名是 key，资产库字段是 semantic_key。v0 用 semantic_key。背景和 CG 预期会带它。
  final String? semanticKey;

  /// 可选镜头标签。图像管线说明 image_requests 包含镜头，但没有词表，示例里也没有具体取值。v0 只限制标识形态，不枚举景别。
  final String? camera;

  Map<String, Object?> toJson() {
    return {
      'slot': slot.wire,
      'priority': priority.wire,
      'npc_id': ?npcId,
      'semantic_key': ?semanticKey,
      'camera': ?camera,
    };
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is TurnOutputImageRequest &&
            slot == other.slot &&
            priority == other.priority &&
            npcId == other.npcId &&
            semanticKey == other.semanticKey &&
            camera == other.camera;
  }

  @override
  int get hashCode =>
      Object.hashAll([slot, priority, npcId, semanticKey, camera]);

  @override
  String toString() => '$runtimeType(${jsonEncode(toJson())})';
}

/// 实例不可变，相等性按字段值比较。
final class TurnOutputMemoryNote {
  factory TurnOutputMemoryNote({
    required TurnOutputMemoryNoteKind kind,
    required String text,
    required List<String> entities,
    double? confidence,
  }) {
    validateString(text, 'text', minLength: 1, maxLength: 800);
    final frozenEntities = List<String>.unmodifiable(entities);
    if (frozenEntities.length > 12) {
      throw LingoProtocolException(
        path: 'entities',
        message: '最多允许 12 项，实际有 ${frozenEntities.length} 项。',
      );
    }
    for (final item in frozenEntities) {
      checkIdToken(item, 'entities');
    }
    if (confidence != null) {
      checkUnitInterval(confidence, 'confidence');
    }
    return TurnOutputMemoryNote._(
      kind: kind,
      text: text,
      entities: frozenEntities,
      confidence: confidence,
    );
  }

  const TurnOutputMemoryNote._({
    required this.kind,
    required this.text,
    required this.entities,
    this.confidence,
  });

  factory TurnOutputMemoryNote.fromJson(Object? json, {String path = ''}) {
    final jsonMap = readObject(json, path, const {
      'kind',
      'text',
      'entities',
      'confidence',
    });
    final kind = readRequiredEnum(
      jsonMap,
      'kind',
      path,
      TurnOutputMemoryNoteKind.byWire,
    );
    final text = readRequiredString(
      jsonMap,
      'text',
      path,
      minLength: 1,
      maxLength: 800,
    );
    final entities = readRequiredList(
      jsonMap,
      'entities',
      path,
      (item, itemPath) => readStringItem(item, itemPath, check: checkIdToken),
      maxItems: 12,
    );
    final confidence = readOptionalNumber(
      jsonMap,
      'confidence',
      path,
      check: checkUnitInterval,
    );
    return TurnOutputMemoryNote._(
      kind: kind,
      text: text,
      entities: entities,
      confidence: confidence,
    );
  }

  /// 笔记种类。技术方案示例只给了 fact。方案页提案把种类收成这五项，v0 采纳该枚举。
  final TurnOutputMemoryNoteKind kind;

  /// 笔记正文。不是玩家可见台词。文档没有字数上限，800 是工程护栏，按 Unicode 码点计。
  final String text;

  /// 涉及的实体 id，最多 12 个。可以是空数组。文档没有个数上限，这是工程护栏。
  final List<String> entities;

  /// 可选。模型对这条笔记的置信度。方案页提案。阈值未定，schema 不解释这个数。
  final double? confidence;

  Map<String, Object?> toJson() {
    return {
      'kind': kind.wire,
      'text': text,
      'entities': [...entities],
      'confidence': ?confidence,
    };
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is TurnOutputMemoryNote &&
            kind == other.kind &&
            text == other.text &&
            deepListEquals(entities, other.entities) &&
            confidence == other.confidence;
  }

  @override
  int get hashCode =>
      Object.hashAll([kind, text, deepListHash(entities), confidence]);

  @override
  String toString() => '$runtimeType(${jsonEncode(toJson())})';
}

/// 实例不可变，相等性按字段值比较。
final class TurnOutputMeta {
  factory TurnOutputMeta({
    required String promptId,
    required String promptVersion,
  }) {
    checkPromptId(promptId, 'promptId');
    checkPromptVersion(promptVersion, 'promptVersion');
    return TurnOutputMeta._(promptId: promptId, promptVersion: promptVersion);
  }

  const TurnOutputMeta._({required this.promptId, required this.promptVersion});

  factory TurnOutputMeta.fromJson(Object? json, {String path = ''}) {
    final jsonMap = readObject(json, path, const {
      'prompt_id',
      'prompt_version',
    });
    final promptId = readRequiredString(
      jsonMap,
      'prompt_id',
      path,
      check: checkPromptId,
    );
    final promptVersion = readRequiredString(
      jsonMap,
      'prompt_version',
      path,
      check: checkPromptVersion,
    );
    return TurnOutputMeta._(promptId: promptId, promptVersion: promptVersion);
  }

  /// 提示词 id，不带版本后缀，例如 turn。技术方案示例把 id 和版本写成 turn@0.3.1。v0 拆开，版本放在 prompt_version。
  final String promptId;

  /// 提示词的语义化版本，例如 0.3.1。它和载荷里的 schema_version 是两套编号。文档里的 turn_output@1 不是本字段的取值。
  final String promptVersion;

  Map<String, Object?> toJson() {
    return {'prompt_id': promptId, 'prompt_version': promptVersion};
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is TurnOutputMeta &&
            promptId == other.promptId &&
            promptVersion == other.promptVersion;
  }

  @override
  int get hashCode => Object.hashAll([promptId, promptVersion]);

  @override
  String toString() => '$runtimeType(${jsonEncode(toJson())})';
}

/// 对白模型每一回合的输出契约，schema_version 0。lines 与 choices 的 text
/// 是玩家可见内容，里面不得出现学习元信息；这条约束要靠后续语义校验，JSON Schema 查不了自然语言。proposed_events
/// 只是提议，奖励和阶段推进由代码裁决。 实例不可变，相等性按字段值比较。
final class TurnOutput {
  factory TurnOutput({
    SchemaName schemaName = SchemaName.turnOutput,
    int schemaVersion = 0,
    required String turnId,
    required LangPair pair,
    required String speaker,
    required List<TurnOutputLine> lines,
    List<TurnOutputChoice>? choices,
    TurnOutputInputModeHint? inputModeHint,
    required TurnOutputSceneState sceneState,
    List<TurnOutputProposedEvent>? proposedEvents,
    List<TurnOutputImageRequest>? imageRequests,
    List<TurnOutputMemoryNote>? memoryNotes,
    required TurnOutputMeta meta,
  }) {
    if (schemaName != SchemaName.turnOutput) {
      throw LingoProtocolException(
        path: 'schemaName',
        message: 'schema_name 必须是 turn_output。共享枚举里的其他取值也不能写入这份契约。',
      );
    }
    if (schemaVersion != 0) {
      throw LingoProtocolException(
        path: 'schemaVersion',
        message:
            'schema_version 必须是 0，实际是 $schemaVersion。不认识的契约版本会被拒绝，不会按别的版本猜测。',
      );
    }
    checkTurnId(turnId, 'turnId');
    checkIdToken(speaker, 'speaker');
    final frozenLines = List<TurnOutputLine>.unmodifiable(lines);
    if (frozenLines.isEmpty) {
      throw LingoProtocolException(
        path: 'lines',
        message: '至少需要 1 项，实际有 ${frozenLines.length} 项。',
      );
    }
    if (frozenLines.length > 8) {
      throw LingoProtocolException(
        path: 'lines',
        message: '最多允许 8 项，实际有 ${frozenLines.length} 项。',
      );
    }
    final frozenChoices = choices == null
        ? null
        : List<TurnOutputChoice>.unmodifiable(choices);
    if (frozenChoices != null) {
      if (frozenChoices.length > 6) {
        throw LingoProtocolException(
          path: 'choices',
          message: '最多允许 6 项，实际有 ${frozenChoices.length} 项。',
        );
      }
    }
    final frozenProposedEvents = proposedEvents == null
        ? null
        : List<TurnOutputProposedEvent>.unmodifiable(proposedEvents);
    if (frozenProposedEvents != null) {
      if (frozenProposedEvents.length > 8) {
        throw LingoProtocolException(
          path: 'proposedEvents',
          message: '最多允许 8 项，实际有 ${frozenProposedEvents.length} 项。',
        );
      }
    }
    final frozenImageRequests = imageRequests == null
        ? null
        : List<TurnOutputImageRequest>.unmodifiable(imageRequests);
    if (frozenImageRequests != null) {
      if (frozenImageRequests.length > 6) {
        throw LingoProtocolException(
          path: 'imageRequests',
          message: '最多允许 6 项，实际有 ${frozenImageRequests.length} 项。',
        );
      }
    }
    final frozenMemoryNotes = memoryNotes == null
        ? null
        : List<TurnOutputMemoryNote>.unmodifiable(memoryNotes);
    if (frozenMemoryNotes != null) {
      if (frozenMemoryNotes.length > 8) {
        throw LingoProtocolException(
          path: 'memoryNotes',
          message: '最多允许 8 项，实际有 ${frozenMemoryNotes.length} 项。',
        );
      }
    }
    return TurnOutput._(
      schemaName: schemaName,
      schemaVersion: schemaVersion,
      turnId: turnId,
      pair: pair,
      speaker: speaker,
      lines: frozenLines,
      choices: frozenChoices,
      inputModeHint: inputModeHint,
      sceneState: sceneState,
      proposedEvents: frozenProposedEvents,
      imageRequests: frozenImageRequests,
      memoryNotes: frozenMemoryNotes,
      meta: meta,
    );
  }

  const TurnOutput._({
    required this.schemaName,
    required this.schemaVersion,
    required this.turnId,
    required this.pair,
    required this.speaker,
    required this.lines,
    this.choices,
    this.inputModeHint,
    required this.sceneState,
    this.proposedEvents,
    this.imageRequests,
    this.memoryNotes,
    required this.meta,
  });

  factory TurnOutput.fromJson(Object? json, {String path = ''}) {
    final jsonMap = readObject(json, path, const {
      'schema_name',
      'schema_version',
      'turn_id',
      'pair',
      'speaker',
      'lines',
      'choices',
      'input_mode_hint',
      'scene_state',
      'proposed_events',
      'image_requests',
      'memory_notes',
      'meta',
    });
    final schemaName = readRequiredConstEnum(
      jsonMap,
      'schema_name',
      path,
      SchemaName.byWire,
      'turn_output',
    );
    final schemaVersion = readConstInt(jsonMap, 'schema_version', path, 0);
    final turnId = readRequiredString(
      jsonMap,
      'turn_id',
      path,
      check: checkTurnId,
    );
    final pair = readRequiredModel(jsonMap, 'pair', path, LangPair.fromJson);
    final speaker = readRequiredString(
      jsonMap,
      'speaker',
      path,
      check: checkIdToken,
    );
    final lines = readRequiredList(
      jsonMap,
      'lines',
      path,
      (item, itemPath) => TurnOutputLine.fromJson(item, path: itemPath),
      minItems: 1,
      maxItems: 8,
    );
    final choices = readOptionalList(
      jsonMap,
      'choices',
      path,
      (item, itemPath) => TurnOutputChoice.fromJson(item, path: itemPath),
      maxItems: 6,
    );
    final inputModeHint = readOptionalEnum(
      jsonMap,
      'input_mode_hint',
      path,
      TurnOutputInputModeHint.byWire,
    );
    final sceneState = readRequiredModel(
      jsonMap,
      'scene_state',
      path,
      TurnOutputSceneState.fromJson,
    );
    final proposedEvents = readOptionalList(
      jsonMap,
      'proposed_events',
      path,
      (item, itemPath) =>
          TurnOutputProposedEvent.fromJson(item, path: itemPath),
      maxItems: 8,
    );
    final imageRequests = readOptionalList(
      jsonMap,
      'image_requests',
      path,
      (item, itemPath) => TurnOutputImageRequest.fromJson(item, path: itemPath),
      maxItems: 6,
    );
    final memoryNotes = readOptionalList(
      jsonMap,
      'memory_notes',
      path,
      (item, itemPath) => TurnOutputMemoryNote.fromJson(item, path: itemPath),
      maxItems: 8,
    );
    final meta = readRequiredModel(
      jsonMap,
      'meta',
      path,
      TurnOutputMeta.fromJson,
    );
    return TurnOutput._(
      schemaName: schemaName,
      schemaVersion: schemaVersion,
      turnId: turnId,
      pair: pair,
      speaker: speaker,
      lines: lines,
      choices: choices,
      inputModeHint: inputModeHint,
      sceneState: sceneState,
      proposedEvents: proposedEvents,
      imageRequests: imageRequests,
      memoryNotes: memoryNotes,
      meta: meta,
    );
  }

  /// 载荷类型名。类型来自 SchemaName，同时用 const 锁成 turn_output，避免把别的契约名写进这份载荷还能通过校验。
  final SchemaName schemaName;

  /// turn_output 自己的契约版本，整数，从 0 起独立递增，不跟着另外两份契约走。文档写法 turn_output@1
  /// 不是这个字段的值。演进规则见 packages/lingo_protocol/README.md。这不是存档迁移版本。
  final int schemaVersion;

  /// 回合 id。由客户端生成，放进请求，用于幂等和重放。turn_output 与 turn_analysis 必须回显同一个值。weakness_plan
  /// 不是单回合模型回显，不带这个字段。
  final String turnId;

  /// 本回合语言对。台词语言应等于 pair.tgt；是否相等留给语义校验。
  final LangPair pair;

  /// 说话角色 id，对应 NPC 的 npc_id，例如 npc_mika。
  final String speaker;

  /// 角色台词。至少一句，最多 8 句。文档没有句数上限，这是工程护栏。每句的 lang 是该句文本的语言，学习回合里应等于 pair.tgt；纯游戏时
  /// src 与 tgt 相同。
  final List<TurnOutputLine> lines;

  /// 可选的玩家选项，最多 6 项。自由输入的回合可以不给这个字段。选项是否必须出现，文档没有规定，所以 v0 不强制非空。文档没有项数上限，这是工程护栏。
  final List<TurnOutputChoice>? choices;

  /// 可选的输入方式提示，对应已定的三种输入：voice 语音、typing 打字、word_choice
  /// 选字。技术方案的对白示例没有这个字段，三种输入是玩法而不是模型输出，因此这里只是提案，并且可选。schema 不规定它和 choices 必须如何搭配。
  final TurnOutputInputModeHint? inputModeHint;

  final TurnOutputSceneState sceneState;

  /// 模型提议的故事事件，最多 8 条。可以没有。不在本场允许列表里的事件由代码降级，不在本 schema 里拒绝。文档没有条数上限，这是工程护栏。
  final List<TurnOutputProposedEvent>? proposedEvents;

  /// 异步出图或换立绘的槽位请求，最多 6 条。模型不在这里写图像提示词。表情取值不在本数组里重复，见
  /// lines[].expression。文档没有条数上限，这是工程护栏。
  final List<TurnOutputImageRequest>? imageRequests;

  /// 模型提议的记忆笔记，最多 8 条。写入事实表前要由代码校验。可以没有。文档没有条数上限，这是工程护栏。
  final List<TurnOutputMemoryNote>? memoryNotes;

  final TurnOutputMeta meta;

  Map<String, Object?> toJson() {
    return {
      'schema_name': schemaName.wire,
      'schema_version': schemaVersion,
      'turn_id': turnId,
      'pair': pair.toJson(),
      'speaker': speaker,
      'lines': [for (final item in lines) item.toJson()],
      if (choices != null)
        'choices': [for (final item in choices!) item.toJson()],
      if (inputModeHint != null) 'input_mode_hint': inputModeHint!.wire,
      'scene_state': sceneState.toJson(),
      if (proposedEvents != null)
        'proposed_events': [for (final item in proposedEvents!) item.toJson()],
      if (imageRequests != null)
        'image_requests': [for (final item in imageRequests!) item.toJson()],
      if (memoryNotes != null)
        'memory_notes': [for (final item in memoryNotes!) item.toJson()],
      'meta': meta.toJson(),
    };
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is TurnOutput &&
            schemaName == other.schemaName &&
            schemaVersion == other.schemaVersion &&
            turnId == other.turnId &&
            pair == other.pair &&
            speaker == other.speaker &&
            deepListEquals(lines, other.lines) &&
            deepListEquals(choices, other.choices) &&
            inputModeHint == other.inputModeHint &&
            sceneState == other.sceneState &&
            deepListEquals(proposedEvents, other.proposedEvents) &&
            deepListEquals(imageRequests, other.imageRequests) &&
            deepListEquals(memoryNotes, other.memoryNotes) &&
            meta == other.meta;
  }

  @override
  int get hashCode => Object.hashAll([
    schemaName,
    schemaVersion,
    turnId,
    pair,
    speaker,
    deepListHash(lines),
    deepListHash(choices),
    inputModeHint,
    sceneState,
    deepListHash(proposedEvents),
    deepListHash(imageRequests),
    deepListHash(memoryNotes),
    meta,
  ]);

  @override
  String toString() => '$runtimeType(${jsonEncode(toJson())})';
}
