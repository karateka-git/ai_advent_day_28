package ru.compadre.indexer.config

import ru.compadre.indexer.llm.LlmProvider

/**
 * Корневая конфигурация приложения.
 */
data class AppConfig(
    val app: AppSection,
    val ollama: OllamaSection,
    val llm: LlmSection,
    val chunking: ChunkingSection,
    val search: SearchSection,
)

/**
 * Настройки путей приложения.
 */
data class AppSection(
    val inputDir: String,
    val outputDir: String,
)

/**
 * Настройки подключения к Ollama.
 */
data class OllamaSection(
    val baseUrl: String,
    val embeddingModel: String,
    val chatModel: String,
)

/**
 * Настройки LLM-слоя и облачного provider-а.
 */
data class LlmSection(
    val defaultProvider: LlmProvider,
    val agentId: String,
    val userToken: String,
    val model: String,
    val temperature: Double,
    val maxTokens: Int,
)

/**
 * Настройки chunking.
 */
data class ChunkingSection(
    val fixedSize: Int,
    val overlap: Int,
)

/**
 * Настройки будущего поиска.
 */
data class SearchSection(
    val topK: Int,
)

