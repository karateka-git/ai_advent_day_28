package ru.compadre.indexer.llm

import ru.compadre.indexer.config.LlmSection
import ru.compadre.indexer.llm.model.ChatMessage

/**
 * Адаптер облачного LLM API к общему контракту `ChatCompletionClient`.
 */
class CloudChatCompletionClient(
    private val config: LlmSection,
    private val externalLlmClient: ExternalLlmClient = ExternalLlmClient(),
) : ChatCompletionClient {
    override fun complete(messages: List<ChatMessage>): String =
        externalLlmClient.complete(
            config = config,
            messages = messages,
        )
}
