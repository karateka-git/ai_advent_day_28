package ru.compadre.indexer.llm

import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import ru.compadre.indexer.llm.model.ChatMessage
import ru.compadre.indexer.llm.model.OllamaChatRequest
import ru.compadre.indexer.llm.model.OllamaChatResponse
import java.net.URI
import java.net.http.HttpClient
import java.net.http.HttpRequest
import java.net.http.HttpResponse
import java.nio.charset.StandardCharsets

/**
 * Минимальный HTTP-клиент локального `Ollama /api/chat`.
 */
class OllamaLlmClient(
    private val httpClient: HttpClient = HttpClient.newHttpClient(),
    private val json: Json = Json { ignoreUnknownKeys = true },
) {
    fun complete(
        baseUrl: String,
        model: String,
        messages: List<ChatMessage>,
    ): String {
        val requestBody = json.encodeToString(
            OllamaChatRequest(
                model = model,
                messages = messages,
            ),
        )
        val request = HttpRequest.newBuilder()
            .uri(URI.create("${baseUrl.trimEnd('/')}/api/chat"))
            .header("Content-Type", "application/json; charset=UTF-8")
            .POST(HttpRequest.BodyPublishers.ofString(requestBody, StandardCharsets.UTF_8))
            .build()
        val response = httpClient.send(
            request,
            HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8),
        )

        if (response.statusCode() !in 200..299) {
            error("Ollama API вернул статус ${response.statusCode()}: ${response.body()}")
        }

        val completion = json.decodeFromString<OllamaChatResponse>(response.body())
        return completion.message?.content
            ?: error("Ответ Ollama API не содержит message.content")
    }
}
