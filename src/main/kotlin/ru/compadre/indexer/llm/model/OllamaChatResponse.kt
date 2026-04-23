package ru.compadre.indexer.llm.model

import kotlinx.serialization.Serializable

/**
 * Ответ локального `Ollama /api/chat`.
 */
@Serializable
data class OllamaChatResponse(
    val message: ChatMessage? = null,
    val error: String? = null,
)
