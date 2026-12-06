import 'package:dio/dio.dart';

import 'ai_client.dart';
import 'ai_models.dart';

/// 可替换的 embedding 网关，便于 fixture 测试请求内容与降级路径。
abstract interface class AiEmbeddingGateway {
  Future<List<List<double>>> embedTexts({
    required AiProviderConfig provider,
    required AiModelConfig model,
    required String apiKey,
    required List<String> inputs,
    CancelToken? cancelToken,
  });
}

/// 复用现有 AI 客户端与供应商配置的默认网关。
class AiClientEmbeddingGateway implements AiEmbeddingGateway {
  const AiClientEmbeddingGateway(this.client);

  final AiClient client;

  @override
  Future<List<List<double>>> embedTexts({
    required AiProviderConfig provider,
    required AiModelConfig model,
    required String apiKey,
    required List<String> inputs,
    CancelToken? cancelToken,
  }) => client.embedTexts(
    provider: provider,
    model: model,
    apiKey: apiKey,
    inputs: inputs,
    cancelToken: cancelToken,
  );
}
