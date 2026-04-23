package ru.compadre.indexer.llm.model

import kotlinx.serialization.Serializable

/**
 * Тело запроса к локальному `Ollama /api/chat`.
 */
@Serializable
data class OllamaChatRequest(
    val model: String,
    val messages: List<ChatMessage>,
    val stream: Boolean = false,
    val think: Boolean = false,
)
