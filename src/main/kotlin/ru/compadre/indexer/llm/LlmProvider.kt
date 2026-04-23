package ru.compadre.indexer.llm

/**
 * Поддерживаемые provider-ы генерации ответа.
 */
enum class LlmProvider(val id: String) {
    CLOUD("cloud"),
    LOCAL("local"),
    ;

    companion object {
        fun fromCli(rawValue: String): LlmProvider? =
            entries.firstOrNull { provider -> provider.id.equals(rawValue.trim(), ignoreCase = true) }
    }
}
