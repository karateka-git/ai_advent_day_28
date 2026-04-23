package ru.compadre.indexer.llm

import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.JsonDecodingException
import kotlinx.serialization.json.Json
import ru.compadre.indexer.llm.model.ChatMessage
import ru.compadre.indexer.llm.model.OllamaChatRequest
import ru.compadre.indexer.llm.model.OllamaChatResponse
import java.net.URI
import java.net.ConnectException
import java.net.http.HttpClient
import java.net.http.HttpRequest
import java.net.http.HttpResponse
import java.nio.charset.StandardCharsets

/**
 * Минимальный HTTP-клиент локального `Ollama /api/chat`.
 */
class OllamaLlmClient(
    private val httpClient: HttpClient = HttpClient.newHttpClient(),
    private val json: Json = Json {
        ignoreUnknownKeys = true
        encodeDefaults = true
    },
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
        val response = try {
            httpClient.send(
                request,
                HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8),
            )
        } catch (exception: Exception) {
            error(formatConnectionError(baseUrl, exception))
        }

        if (response.statusCode() !in 200..299) {
            error(formatHttpError(response.statusCode(), response.body(), model))
        }

        val completion = decodeCompletion(response.body())
        if (!completion.error.isNullOrBlank()) {
            error("Ollama вернул ошибку: ${completion.error}")
        }

        return completion.message?.content
            ?.takeIf { it.isNotBlank() }
            ?: error("Ответ Ollama API не содержит message.content")
    }

    private fun formatConnectionError(
        baseUrl: String,
        exception: Exception,
    ): String {
        val cause = exception.cause
        val connectionUnavailable = exception is ConnectException || cause is ConnectException
        val apiUrl = "${baseUrl.trimEnd('/')}/api/chat"

        val baseMessage = if (connectionUnavailable) {
            "Нет подключения к Ollama. Похоже, сервер не запущен или не слушает $apiUrl."
        } else {
            "Не удалось обратиться к Ollama по адресу $apiUrl."
        }

        return "$baseMessage Проверьте, что `ollama serve` запущен. " +
            "Детали: ${exception.message ?: cause?.message ?: "нет описания"}"
    }

    private fun formatHttpError(
        statusCode: Int,
        responseBody: String,
        model: String,
    ): String {
        val normalizedBody = responseBody.lowercase()
        return when {
            statusCode == 404 && normalizedBody.contains("model") && normalizedBody.contains("not found") ->
                "Модель `$model` не найдена в Ollama. Сначала загрузите её командой `ollama pull $model`."

            statusCode == 404 ->
                "Ollama вернул 404. Проверьте корректность базового URL и доступность `/api/chat`."

            statusCode >= 500 ->
                "Ollama вернул серверную ошибку ($statusCode). Можно попробовать перезапустить `ollama serve`."

            else ->
                "Ошибка запроса к Ollama API. Статус $statusCode. Тело ответа: $responseBody"
        }
    }

    private fun decodeCompletion(responseBody: String): OllamaChatResponse =
        try {
            json.decodeFromString<OllamaChatResponse>(responseBody)
        } catch (_: JsonDecodingException) {
            val jsonLines = responseBody
                .lineSequence()
                .map { it.trim() }
                .filter { it.isNotEmpty() }
                .toList()

            if (jsonLines.isEmpty()) {
                error("Ollama вернул пустой ответ.")
            }

            json.decodeFromString<OllamaChatResponse>(jsonLines.last())
        }
}
