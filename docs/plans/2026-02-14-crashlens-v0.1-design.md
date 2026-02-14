# CrashLens v0.1 Design

## Goal

Swift CLI that turns unsymbolicated iOS crash logs into structured RCA reports using hybrid deterministic parsing + LLM. LLM is optional — the tool is useful without it.

## Architecture: Layered Library + Thin CLI

```
Sources/
  CrashLensCore/       ← Core logic (library)
  CrashLensCLI/        ← ArgumentParser entry point
Tests/
  CrashLensCoreTests/  ← Unit tests + golden set eval
```

### Module Breakdown

```
CrashLensCore/
  Models/
    Facts.swift          ← facts.json structs
    Hypothesis.swift     ← hypotheses.json structs
    Report.swift         ← report.json structs
  Parser/
    CrashParser.swift    ← .crash file parsing
    LogParser.swift      ← App log parsing
  Engine/
    HypothesisEngine.swift ← Rule-based hypothesis scoring
  LLM/
    LLMProvider.swift    ← Protocol (abstraction)
    MockProvider.swift   ← Fixed responses for test/CI
  Renderer/
    MarkdownRenderer.swift ← report.md (always generated, no LLM needed)
    JSONRenderer.swift     ← report.json output
  Redaction/
    Redactor.swift       ← PII masking
  Pipeline.swift         ← Orchestration
```

## Pipeline

```
Input (.crash + .log)
  |
  v
[CrashParser] --> crash evidence (E*, F*)
[LogParser]   --> log evidence (L*)
  |
  v
[Redactor] --> PII masking (paths/emails/tokens/IPs)
  |
  v
[Facts assembly] --> facts.json
  |
  v
[HypothesisEngine] --> hypotheses.json (rule-based scoring)
  |
  v
[MarkdownRenderer] --> report.md (always, no LLM)
  |
  v (only when --llm is mock/provider)
[LLMProvider] --> report.json (schema validation -> fallback on failure)
```

### Key Principles

- facts.json + hypotheses.json + report.md always generated without LLM
- LLM only produces report.json; failure falls back gracefully
- Evidence ID system controls LLM hallucination

## Data Models

### Facts (Parser output)

- `CrashFacts`: process, bundleID, appVersion, osVersion, device, exceptionType, terminationReason, triggeredThread
- `Evidence`: id (E1, F1, L1...), type (exception/frame/log_event), text, thread/index/timestamp
- `RedactionNotes`: redacted flag, applied rules

### Hypotheses (Engine output)

- `Hypothesis`: id (H1...), category (memory/watchdog/oom/concurrency/network/assertion), title, score (0-1), evidenceIDs, deterministicRationale

### Report (LLM output)

- `Report`: summary, topHypotheses (hypothesis_id + confidence + evidence), nextSteps (action + detail + why + evidence), unknowns

## CLI Interface

```bash
# Basic (no LLM)
crashlens analyze --crash ./crash.crash --logs ./app.log --out ./out

# With mock LLM
crashlens analyze --crash ./crash.crash --logs ./app.log --out ./out --llm mock

# Eval
crashlens eval --suite ./golden --llm mock
```

Options:
- `--llm`: `none` (default) | `mock` | `claude` | `openai`
- `--format`: `md` (default) | `json` | `both`
- `--redact`: on by default, `--no-redact` to disable

## Hypothesis Engine Rules (v0.1)

| Signal | Category | Score |
|--------|----------|-------|
| EXC_BAD_ACCESS / SIGSEGV | memory | +0.6 |
| KERN_INVALID_ADDRESS | memory | +0.2 |
| App module in top frame | (relevant) | +0.1 |
| Termination reason watchdog | watchdog | +0.7 |
| Jetsam / memory warning | oom | +0.6 |
| Reconnect/retry pattern before crash | network +0.3, concurrency +0.2 |
| SIGABRT + fatalError | assertion | +0.7 |

## Error Handling

- Parse failure: extract what's possible, record gaps in `unknowns`
- LLM failure (timeout/429/empty/schema mismatch): skip report.json, report.md still generated
- File not found: clear error message + exit code

## Dependencies

- `swift-argument-parser`: CLI parsing
- `Foundation`: File I/O, JSON, Regex
- No external LLM SDK in v0.1 (direct HTTP via URLSession)

## Platform

- macOS only (v0.1)

## Non-Goals (v0.1)

- Full symbolication (dSYM restoration)
- Crashlytics/Sentry API integration
- UI app
- RAG / vector DB / agent orchestration
- "100% accurate root cause"
