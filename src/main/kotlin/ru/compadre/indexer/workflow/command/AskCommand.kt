package ru.compadre.indexer.workflow.command

import ru.compadre.indexer.model.ChunkingStrategy
import ru.compadre.indexer.llm.LlmProvider

/**
 * Команда запроса ответа у модели.
 */
data class AskCommand(
    val query: String,
    val mode: String,
    val provider: LlmProvider? = null,
    val strategy: ChunkingStrategy? = null,
    val topK: Int? = null,
) : WorkflowCommand
