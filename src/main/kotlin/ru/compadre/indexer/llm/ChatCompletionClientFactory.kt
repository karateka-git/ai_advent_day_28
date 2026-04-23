package ru.compadre.indexer.llm

import ru.compadre.indexer.config.LlmSection

/**
 * Фабрика выбора реализации `ChatCompletionClient`.
 */
class ChatCompletionClientFactory {
    fun create(
        provider: LlmProvider,
        cloudConfig: LlmSection,
        ollamaBaseUrl: String,
        ollamaChatModel: String,
    ): ChatCompletionClient =
        when (provider) {
            LlmProvider.CLOUD -> CloudChatCompletionClient(cloudConfig)
            LlmProvider.LOCAL -> LocalChatCompletionClient(
                baseUrl = ollamaBaseUrl,
                model = ollamaChatModel,
            )
        }
}
