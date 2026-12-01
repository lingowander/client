// SPDX-License-Identifier: GPL-3.0-only

import 'package:lingo_core/lingo_core.dart';
import 'package:test/test.dart';

void main() {
  test(
    'story calls stay on the client until a site policy says otherwise',
    () async {
      final caller = ModelCaller(
        provider: MockProvider(respond: (_) => 'token', chunkSize: 3),
        siteFor: (taskType) => taskType == TaskType.summarize
            ? ExecutionSite.serverWorker
            : ExecutionSite.client,
      );
      final chunks = await caller
          .complete(
            const ChatRequest(
              taskType: TaskType.turn,
              turnId: '00000000-0000-4000-8000-000000000001',
              attempt: 1,
              turnIndex: 0,
              playerInput: '',
              messages: [],
            ),
          )
          .toList();
      expect(chunks.map((chunk) => chunk.text).join(), 'token');

      expect(
        () => caller.complete(
          const ChatRequest(
            taskType: TaskType.summarize,
            turnId: '00000000-0000-4000-8000-000000000001',
            attempt: 1,
            turnIndex: 0,
            playerInput: '',
            messages: [],
          ),
        ),
        throwsA(isA<ModelProviderException>()),
      );
    },
  );
}
