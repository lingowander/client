// SPDX-License-Identifier: GPL-3.0-only

import '../provider/model_provider.dart';
import '../task_type.dart';

/// Where a model task runs.
///
/// Every task type is [client] in this version: the official path is still a
/// client call, later pointed at a gateway provider. [serverWorker] is the
/// seam for moving a task onto a server worker without rewriting the turn loop.
enum ExecutionSite { client, serverWorker }

typedef SitePolicy = ExecutionSite Function(TaskType taskType);

/// The only door story code uses to call a model.
class ModelCaller {
  ModelCaller({required this.provider, SitePolicy? siteFor})
    : siteFor = siteFor ?? _clientOnly;

  final ModelProvider provider;
  final SitePolicy siteFor;

  static ExecutionSite _clientOnly(TaskType taskType) => ExecutionSite.client;

  Stream<LlmChunk> complete(ChatRequest request) {
    switch (siteFor(request.taskType)) {
      case ExecutionSite.client:
        return provider.chat(request);
      case ExecutionSite.serverWorker:
        throw ModelProviderException(
          '任务 ${request.taskType.wire} 被分配给服务端 worker，当前没有实现。'
          '剧情模型调用仍由客户端发起。',
        );
    }
  }
}
