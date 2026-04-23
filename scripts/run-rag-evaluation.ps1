param(
    [string]$ProjectRoot = (Split-Path -Parent $PSScriptRoot),
    [string]$DatasetPath = "",
    [string]$InputDir = "./docs/articles/doroshevich",
    [int]$TopK = 3,
    [string]$OutputPath = "",
    [string[]]$Providers = @("local", "cloud")
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
[Console]::InputEncoding = [System.Text.Encoding]::UTF8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8

if (-not $DatasetPath) {
    $DatasetPath = Join-Path $ProjectRoot "docs\control-questions.json"
}

if (-not $OutputPath) {
    $OutputPath = Join-Path $ProjectRoot "data\rag-evaluation.md"
}

function Get-CliBatPath {
    param([string]$WorkingDirectory)
    Join-Path $WorkingDirectory "build\install\ai_advent_day_28\bin\local-document-indexer.bat"
}

function Invoke-CliCommand {
    param(
        [string]$WorkingDirectory,
        [string]$BatPath,
        [string[]]$Arguments
    )

    $escapedArgs = $Arguments | ForEach-Object {
        if ($_ -match '\s|"') {
            '"' + ($_ -replace '"', '\"') + '"'
        } else {
            $_
        }
    }
    $joinedArgs = [string]::Join(" ", $escapedArgs)

    $psi = [System.Diagnostics.ProcessStartInfo]::new()
    $psi.FileName = "cmd.exe"
    $psi.Arguments = "/c chcp 65001>nul && `"$BatPath`" $joinedArgs"
    $psi.WorkingDirectory = $WorkingDirectory
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
    $psi.StandardErrorEncoding = [System.Text.Encoding]::UTF8

    $process = [System.Diagnostics.Process]::new()
    $process.StartInfo = $psi

    try {
        $startedAt = Get-Date
        $process.Start() | Out-Null
        $stdout = $process.StandardOutput.ReadToEnd()
        $stderr = $process.StandardError.ReadToEnd()
        $process.WaitForExit()
        $elapsedMs = [int]((Get-Date) - $startedAt).TotalMilliseconds

        return [PSCustomObject]@{
            ExitCode = $process.ExitCode
            Stdout = $stdout
            Stderr = $stderr
            ElapsedMs = $elapsedMs
        }
    } finally {
        $process.Dispose()
    }
}

function Remove-LoadingIndicatorArtifacts {
    param([string]$Text)

    $cleaned = [regex]::Replace($Text, "Ответ модели\.{0,3}\s*", "")
    return $cleaned.Trim()
}

function Extract-AnswerBody {
    param([string]$Output)

    $normalized = Remove-LoadingIndicatorArtifacts -Text $Output
    $lines = $normalized -split "\r?\n"
    $answerIndex = [Array]::LastIndexOf($lines, "Ответ:")
    if ($answerIndex -lt 0) {
        return $normalized.Trim()
    }

    $collected = New-Object System.Collections.Generic.List[string]
    for ($i = $answerIndex + 1; $i -lt $lines.Length; $i++) {
        if ($lines[$i] -eq "Retrieval-сводка:") {
            break
        }
        $collected.Add($lines[$i])
    }

    return ([string]::Join("`n", $collected)).Trim()
}

function Extract-RetrievalBody {
    param([string]$Output)

    $normalized = Remove-LoadingIndicatorArtifacts -Text $Output
    $lines = $normalized -split "\r?\n"
    $retrievalIndex = [Array]::LastIndexOf($lines, "Retrieval-сводка:")
    if ($retrievalIndex -lt 0) {
        return ""
    }

    $collected = New-Object System.Collections.Generic.List[string]
    for ($i = $retrievalIndex + 1; $i -lt $lines.Length; $i++) {
        $collected.Add($lines[$i])
    }

    return ([string]::Join("`n", $collected)).Trim()
}

function Invoke-AskScenario {
    param(
        [string]$WorkingDirectory,
        [string]$BatPath,
        [string]$Question,
        [string]$Provider,
        [string]$Mode,
        [string]$Strategy = "",
        [int]$Top = 0
    )

    $arguments = New-Object System.Collections.Generic.List[string]
    $arguments.Add("ask")
    $arguments.Add("--query")
    $arguments.Add($Question)
    $arguments.Add("--mode")
    $arguments.Add($Mode)
    $arguments.Add("--provider")
    $arguments.Add($Provider)

    if ($Strategy) {
        $arguments.Add("--strategy")
        $arguments.Add($Strategy)
    }

    if ($Top -gt 0) {
        $arguments.Add("--top")
        $arguments.Add("$Top")
    }

    $result = Invoke-CliCommand -WorkingDirectory $WorkingDirectory -BatPath $BatPath -Arguments $arguments
    $success = $result.ExitCode -eq 0
    $rawOutput = @($result.Stdout, $result.Stderr) -join "`n"
    $normalizedOutput = Remove-LoadingIndicatorArtifacts -Text $rawOutput

    return [PSCustomObject]@{
        Provider = $Provider
        Mode = $Mode
        Strategy = $Strategy
        Success = $success
        ExitCode = $result.ExitCode
        DurationMs = $result.ElapsedMs
        Answer = if ($success) { Extract-AnswerBody -Output $result.Stdout } else { "" }
        Retrieval = if ($success) { Extract-RetrievalBody -Output $result.Stdout } else { "" }
        ErrorText = if ($success) { "" } else { $normalizedOutput }
    }
}

function Add-ScenarioBlock {
    param(
        [System.Collections.Generic.List[string]]$Lines,
        [string]$Title,
        [pscustomobject]$Scenario
    )

    $Lines.Add("### $Title")
    $Lines.Add("- provider = $($Scenario.Provider)")
    $Lines.Add("- durationMs = $($Scenario.DurationMs)")
    $Lines.Add("- status = $(if ($Scenario.Success) { 'ok' } else { 'error' })")
    $Lines.Add("")

    if ($Scenario.Success) {
        $Lines.Add($Scenario.Answer)
        if ($Scenario.Retrieval) {
            $Lines.Add("")
            $Lines.Add("Retrieval:")
            $Lines.Add('```text')
            $Lines.Add(($Scenario.Retrieval | Out-String).Trim())
            $Lines.Add('```')
        }
    } else {
        $Lines.Add("Ошибка сценария:")
        $Lines.Add('```text')
        $Lines.Add(($Scenario.ErrorText | Out-String).Trim())
        $Lines.Add('```')
    }

    $Lines.Add("")
}

function New-QuestionSection {
    param(
        [pscustomobject]$Question,
        [hashtable]$ScenarioResults
    )

    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add("## $($Question.id). $($Question.question)")
    $lines.Add("")
    $lines.Add("Ожидание:")
    foreach ($item in $Question.expectation) {
        $lines.Add("- $item")
    }
    $lines.Add("Ожидаемые источники:")
    foreach ($item in $Question.expectedSources) {
        $lines.Add('- `' + $item + '`')
    }
    $lines.Add("")

    foreach ($provider in $Providers) {
        $lines.Add("### Provider: ${provider}")
        $lines.Add("")
        Add-ScenarioBlock -Lines $lines -Title "Plain" -Scenario $ScenarioResults["${provider}|plain|"]
        Add-ScenarioBlock -Lines $lines -Title "RAG Fixed" -Scenario $ScenarioResults["${provider}|rag|fixed"]
        Add-ScenarioBlock -Lines $lines -Title "RAG Structured" -Scenario $ScenarioResults["${provider}|rag|structured"]
    }

    return [string]::Join("`n", $lines)
}

Set-Location $ProjectRoot

$cliBatPath = Get-CliBatPath -WorkingDirectory $ProjectRoot
if (-not (Test-Path -LiteralPath $cliBatPath)) {
    throw "Built CLI launcher not found: $cliBatPath. Run start-manual-check or installDist first."
}

$questions = Get-Content -LiteralPath $DatasetPath -Encoding UTF8 | ConvertFrom-Json

$indexCommands = @(
    @("index", "--input", $InputDir, "--strategy", "fixed"),
    @("index", "--input", $InputDir, "--strategy", "structured")
)

foreach ($commandArgs in $indexCommands) {
    $result = Invoke-CliCommand -WorkingDirectory $ProjectRoot -BatPath $cliBatPath -Arguments $commandArgs
    if ($result.ExitCode -ne 0) {
        throw "Indexing failed for command: $($commandArgs -join ' ')`n$result.Stdout`n$result.Stderr"
    }
}

$providerSummary = [ordered]@{}
$sections = New-Object System.Collections.Generic.List[string]
foreach ($question in $questions) {
    $scenarioResults = @{}

    foreach ($provider in $Providers) {
        $plainScenario = Invoke-AskScenario `
            -WorkingDirectory $ProjectRoot `
            -BatPath $cliBatPath `
            -Question $question.question `
            -Provider $provider `
            -Mode "plain"
        $scenarioResults["${provider}|plain|"] = $plainScenario

        $ragFixedScenario = Invoke-AskScenario `
            -WorkingDirectory $ProjectRoot `
            -BatPath $cliBatPath `
            -Question $question.question `
            -Provider $provider `
            -Mode "rag" `
            -Strategy "fixed" `
            -Top $TopK
        $scenarioResults["${provider}|rag|fixed"] = $ragFixedScenario

        $ragStructuredScenario = Invoke-AskScenario `
            -WorkingDirectory $ProjectRoot `
            -BatPath $cliBatPath `
            -Question $question.question `
            -Provider $provider `
            -Mode "rag" `
            -Strategy "structured" `
            -Top $TopK
        $scenarioResults["${provider}|rag|structured"] = $ragStructuredScenario

        if (-not $providerSummary.Contains($provider)) {
            $providerSummary[$provider] = [ordered]@{
                Total = 0
                Success = 0
                Error = 0
                DurationMs = 0
            }
        }

        foreach ($scenario in @($plainScenario, $ragFixedScenario, $ragStructuredScenario)) {
            $providerSummary[$provider].Total++
            $providerSummary[$provider].DurationMs += $scenario.DurationMs
            if ($scenario.Success) {
                $providerSummary[$provider].Success++
            } else {
                $providerSummary[$provider].Error++
            }
        }
    }

    $sections.Add((New-QuestionSection -Question $question -ScenarioResults $scenarioResults))
}

$headerLines = New-Object System.Collections.Generic.List[string]
$headerLines.Add("# Сравнение local и cloud в plain/RAG")
$headerLines.Add("")
$headerLines.Add("Auto-generated report for control questions over docs/articles/doroshevich.")
$headerLines.Add("")
$headerLines.Add("Run parameters:")
$headerLines.Add("- input = $InputDir")
$headerLines.Add("- topK = $TopK")
$headerLines.Add("- providers = $([string]::Join(', ', $Providers))")
$headerLines.Add("")
$headerLines.Add("Техническая сводка:")

foreach ($provider in $Providers) {
    $stats = $providerSummary[$provider]
    if ($null -eq $stats) {
        continue
    }

    $averageDuration = if ($stats.Total -gt 0) {
        [math]::Round($stats.DurationMs / $stats.Total, 0)
    } else {
        0
    }

    $headerLines.Add("- ${provider}: success = $($stats.Success), error = $($stats.Error), avgDurationMs = $averageDuration")
}

$headerLines.Add("")
$report = ([string]::Join("`n", $headerLines)) + "`n" + ([string]::Join("`n`n", $sections))

$outputDirectory = Split-Path -Parent $OutputPath
if ($outputDirectory) {
    New-Item -ItemType Directory -Path $outputDirectory -Force | Out-Null
}

[System.IO.File]::WriteAllText($OutputPath, $report, [System.Text.Encoding]::UTF8)
[Console]::Out.WriteLine("Evaluation report written to: $OutputPath")
