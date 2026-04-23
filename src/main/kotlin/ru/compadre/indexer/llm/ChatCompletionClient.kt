package ru.compadre.indexer.llm

import ru.compadre.indexer.llm.model.ChatMessage

/**
 * Общий контракт генерации ответа через выбранный LLM-provider.
 */
fun interface ChatCompletionClient {
    fun complete(messages: List<ChatMessage>): String
}
