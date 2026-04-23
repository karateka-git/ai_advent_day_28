package ru.compadre.indexer.llm

import ru.compadre.indexer.llm.model.ChatMessage

/**
 * Адаптер локального `Ollama` к общему контракту `ChatCompletionClient`.
 */
class LocalChatCompletionClient(
    private val baseUrl: String,
    private val model: String,
    private val ollamaLlmClient: OllamaLlmClient = OllamaLlmClient(),
) : ChatCompletionClient {
    override fun complete(messages: List<ChatMessage>): String =
        ollamaLlmClient.complete(
            baseUrl = baseUrl,
            model = model,
            messages = messages,
        )
}
