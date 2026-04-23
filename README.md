# AI Advent Day 28: Local LLM + RAG

Учебный Kotlin-проект, в котором RAG-пайплайн работает локально:

- индекс строится по локальному корпусу;
- retrieval выполняется локально через `SQLite + cosine similarity`;
- embeddings строятся через локальный `Ollama`;
- генерация ответа может идти через:
  - `local` provider;
  - `cloud` provider;
- provider можно явно выбрать через CLI: `--provider local|cloud`.

Итоговый рабочий сценарий:

- `локальные документы -> локальный индекс -> локальный retrieval -> локальная LLM -> ответ`

Что реализовано в текущей версии:

- индекс строится по локальному корпусу;
- retrieval выполняется локально через `SQLite + cosine similarity`;
- embeddings строятся через локальный `Ollama`;
- генерация ответа может идти через:
  - `local` provider;
  - `cloud` provider;
- provider можно явно выбрать через CLI: `--provider local|cloud`.

База проекта была перенесена из `day_22`, а в `day_28` поверх неё добавлен локальный LLM-provider через `Ollama` и переключение provider-а в CLI.

## Что умеет проект

- загружать локальный корпус документов;
- извлекать текст;
- разбивать документы на чанки стратегиями `fixed` и `structured`;
- получать embeddings через локальный `Ollama`;
- сохранять индекс в `SQLite`;
- выполнять semantic search локально;
- отвечать в режимах:
  - `plain`
  - `rag`
- переключать генерацию ответа между `local` и `cloud`;
- сравнивать ответы и техническое поведение двух provider-ов через evaluation script;
- отдельно сравнивать только `rag-structured` для `local` и `cloud`.

## Архитектура

Текущий пайплайн:

- `документы -> chunking -> embeddings -> SQLite -> retrieval -> prompt -> LLM answer`

Что уже локально:

- индекс;
- embeddings;
- retrieval;
- `local` генерация ответа через `Ollama`.

Что остаётся опциональным:

- `cloud` provider для сравнительного прогона, если внешний агент доступен.

## Стек

- Kotlin/JVM
- Gradle
- kotlinx.serialization
- Java `HttpClient`
- Ktor Client
- SQLite (`sqlite-jdbc`)
- Apache PDFBox
- Ollama

## Корпус

Используется учебный русский корпус на основе текстов Власа Дорошевича:

- `docs/articles/doroshevich/`

Контрольные вопросы для evaluation:

- [control-questions.md](/C:/Users/compadre/Downloads/Projects/AiAdvent/day_28/docs/control-questions.md)
- [control-questions.json](/C:/Users/compadre/Downloads/Projects/AiAdvent/day_28/docs/control-questions.json)

## Конфиг

Базовый конфиг:

- [application.conf](/C:/Users/compadre/Downloads/Projects/AiAdvent/day_28/src/main/resources/application.conf)

Локальный секретный конфиг:

- `config/app_secrets.conf`

Шаблон:

- [app_secrets_example.conf](/C:/Users/compadre/Downloads/Projects/AiAdvent/day_28/config/app_secrets_example.conf)

Основные параметры:

- `ollama.baseUrl`
- `ollama.embeddingModel`
- `ollama.chatModel`
- `llm.defaultProvider`
- `llm.agentId`
- `llm.userToken`
- `llm.model`

Пример:

```hocon
ollama {
  baseUrl = "http://localhost:11434"
  embeddingModel = "nomic-embed-text"
  chatModel = "qwen3.5:4b"
}

llm {
  defaultProvider = "local"
  agentId = "your-agent-id"
  userToken = "your-token"
  model = "DeepSeek V3.2"
}
```

Правило выбора provider-а:

- если `--provider` передан в CLI, используется он;
- если `--provider` не передан, используется `llm.defaultProvider`.

## Подготовка

### 1. Поднять Ollama

Нужно, чтобы `Ollama` был установлен и доступен локально.

Проверка:

```powershell
curl http://localhost:11434/api/tags
```

Если сервер не запущен:

```powershell
ollama serve
```

### 2. Скачать модели

Embedding-модель:

```powershell
ollama pull nomic-embed-text
```

Chat-модель:

```powershell
ollama pull qwen3.5:4b
```

### 3. Подготовить локальный конфиг

Создайте `config/app_secrets.conf` по шаблону `config/app_secrets_example.conf`.

Важно:

- для полностью локального сценария достаточно настроенного `Ollama`;
- `cloud` provider требует рабочих значений `llm.agentId` и `llm.userToken`.

## Сборка и запуск

### Рекомендуемый сценарий ручной проверки

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\start-manual-check.ps1
```

Если проект уже собран:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\start-manual-check.ps1 -SkipBuild
```

## Команды CLI

```text
index --input ./docs --strategy fixed
index --input ./docs --strategy structured
index --input ./docs --all-strategies
compare --input ./docs
search --query "..." --strategy <fixed|structured> --top <N>
ask --query "..." --mode plain --provider <local|cloud>
ask --query "..." --mode rag --strategy <fixed|structured> --top <N> --provider <local|cloud>
help
exit
```

Если ты уже находишься в корне проекта, то для копируемых команд ниже используется короткий путь:

```powershell
build\install\ai_advent_day_28\bin\local-document-indexer.bat
```

## Примеры использования

### Полностью локальный plain

```powershell
build\install\ai_advent_day_28\bin\local-document-indexer.bat ask --query "Напиши одно короткое предложение о том, что ты отвечаешь локально." --mode plain --provider local
```

### Полностью локальный RAG

Сначала построить индексы:

```powershell
build\install\ai_advent_day_28\bin\local-document-indexer.bat index --input ./docs/articles/doroshevich --strategy fixed
build\install\ai_advent_day_28\bin\local-document-indexer.bat index --input ./docs/articles/doroshevich --strategy structured
```

Затем задать вопрос:

```powershell
build\install\ai_advent_day_28\bin\local-document-indexer.bat ask --query "Что говорится об аденских цистернах в тексте «Аден»?" --mode rag --strategy structured --top 3 --provider local
```

### Сравнение local и cloud на одном вопросе

```powershell
build\install\ai_advent_day_28\bin\local-document-indexer.bat ask --query "Что говорится об аденских цистернах в тексте «Аден»?" --mode rag --strategy structured --top 3 --provider local
build\install\ai_advent_day_28\bin\local-document-indexer.bat ask --query "Что говорится об аденских цистернах в тексте «Аден»?" --mode rag --strategy structured --top 3 --provider cloud
```

## Evaluation

Полный сравнительный прогон:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\run-rag-evaluation.ps1 -ProjectRoot .
```

Сырые результаты:

- `data/rag-evaluation.md`

Краткий итог:

- [docs/rag-evaluation.md](/C:/Users/compadre/Downloads/Projects/AiAdvent/day_28/docs/rag-evaluation.md)

Отдельный точечный прогон только для `rag-structured`:

- [data/rag-structured-compare.md](/C:/Users/compadre/Downloads/Projects/AiAdvent/day_28/data/rag-structured-compare.md)

Как проводилось сравнение:

- для `local` и `cloud` использовались одни и те же `10` контрольных вопросов;
- режим был одинаковый: `mode = rag`, `strategy = structured`, `topK = 3`;
- retrieval оставался общим и локальным, поэтому сравнивалась именно генерация ответа поверх одного и того же найденного контекста;
- для каждого вопроса в отчёт сохранялись `status`, `durationMs`, сам ответ модели и блок `Retrieval` с `score`, `title`, `filePath`, `section` и `preview`.

Фрагмент из реального отчёта:

```text
# Сравнение только rag-structured: local vs cloud

- mode = rag
- strategy = structured
- topK = 3

- local success = 10/10, avgDurationMs = 14773
- cloud success = 10/10, avgDurationMs = 13628

## 3. Что говорится об аденских цистернах в тексте «Аден»?

### Local
- status = ok
- durationMs = 17454

### Cloud
- status = ok
- durationMs = 25185

Retrieval:
1. score = 0,8311
   title = aden
2. score = 0,8203
   title = agasfer
3. score = 0,8086
   title = aden
```

Что получилось по `rag-structured`:

- `local`: `10/10` успешных прогонов, среднее время около `14.8` сек
- `cloud`: `10/10` успешных прогонов, среднее время около `13.6` сек

Вывод по сравнению:

- retrieval у `local` и `cloud` одинаковый, потому что он локальный и использует один и тот же `structured`-индекс;
- `cloud` в среднем отвечает чуть быстрее;
- `cloud` чаще формулирует ответ компактнее и строже по найденному контексту;
- `local` тоже рабочий для задания, но местами отвечает более многословно;
- если retrieval промахивается, обе модели одинаково упираются в качество найденного контекста, а не в сам provider.

Практический вывод:

- задание про полностью локальный RAG выполнено;
- локальный сценарий стабилен и пригоден для демонстрации;
- `cloud` полезен как сравнительный режим, но не нужен для основного локального результата.

## Что уже проверено

- проект собирается через `build` и `installDist`;
- `plain --provider local` работает;
- `plain --provider cloud` работает при доступном облачном агенте;
- `rag --provider local --strategy structured` работает;
- `rag --provider cloud --strategy structured` работает при доступном облачном агенте;
- локальный `Ollama` provider корректно обрабатывает не только обычный JSON-ответ, но и NDJSON/stream-like ответ;
- evaluation script умеет прогонять оба provider-а и фиксировать ошибки отдельно от успешных ответов;
- отдельно выполнено сравнение только по `rag-structured` для `local` и `cloud`.

## Артефакты

После работы проекта могут появляться:

- `data/index-fixed.db`
- `data/index-structured.db`
- `data/comparison.md`
- `data/rag-evaluation.md`
- `data/rag-structured-compare.md`

Документационные файлы:

- [local-llm-rag-task-spec.md](/C:/Users/compadre/Downloads/Projects/AiAdvent/day_28/docs/local-llm-rag-task-spec.md)
- [rag-evaluation.md](/C:/Users/compadre/Downloads/Projects/AiAdvent/day_28/docs/rag-evaluation.md)

## Что пока не входит в проект

- `FAISS`
- reranking
- hybrid search
- web UI

Текущая архитектура остаётся `SQLite-first`, чтобы следующий шаг можно было делать поверх уже работающего локального сценария, а не вместо него.
