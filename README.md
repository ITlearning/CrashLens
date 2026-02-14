# CrashLens

Swift CLI that turns unsymbolicated iOS crash logs into structured RCA reports.

Deterministic parsing + rule-based hypothesis scoring + optional LLM report generation. **LLM is optional — the tool is useful without it.**

## Why

Crash triage is slow. Logs are long, context is scattered, and the "what happened → why → what to do next" loop depends on senior engineers. CrashLens automates the structured parts of that loop:

1. **Facts extraction** — parse crash logs and app logs into evidence with unique IDs
2. **Hypothesis scoring** — rule-based scoring across 6 categories (memory, watchdog, OOM, concurrency, network, assertion)
3. **Report generation** — markdown report ready for Jira/Slack, with optional LLM-powered structured JSON

```
.crash + .log → [Parser] → [HypothesisEngine] → [Renderer] → report.md
                                                     ↓
                                              (optional LLM)
                                                     ↓
                                               report.json
```

## Install

```bash
git clone https://github.com/YOUR_USERNAME/CrashLens.git
cd CrashLens
swift build -c release
# Binary at .build/release/crashlens
```

Requires: macOS 14+, Swift 6

## Usage

### Analyze a crash log

```bash
# Without LLM (deterministic only)
crashlens analyze \
  --crash ./samples/crash_01.crash \
  --logs ./samples/app_01.log \
  --out ./out

# With mock LLM
crashlens analyze \
  --crash ./samples/crash_01.crash \
  --logs ./samples/app_01.log \
  --out ./out \
  --llm mock
```

**Output:**

```
CrashLens v0.1.0
Analyzing: ./samples/crash_01.crash
Logs: ./samples/app_01.log
LLM: mock
Redaction: enabled
Output: ./out
---
Exception: EXC_BAD_ACCESS (SIGSEGV)
Triggered Thread: 0
Evidence count: 26
Hypotheses: 4
  [H1] memory (score: 0.90): Invalid memory access (use-after-free, null pointer, or dangling reference)
  [H2] network (score: 0.50): Network instability (reconnect storm, timeout)
  [H3] oom (score: 0.30): Out of memory (excessive allocation or leak)
---
Output files:
  facts.json
  hypotheses.json
  report.md
  report.json
Done.
```

### Run regression tests (eval)

```bash
crashlens eval --suite ./golden --llm mock
```

```
CrashLens Eval v0.1.0
Suite: ./golden
Cases: 5
---
PASS case_01_exc_bad_access
PASS case_02_sigabrt_fatalerror
PASS case_03_watchdog_mainthread
PASS case_04_oom
PASS case_05_network_reconnect
---
Results: 5 passed, 0 failed, 5 total
```

### Options

| Option | Default | Description |
|--------|---------|-------------|
| `--crash` | required | Path to `.crash` file |
| `--logs` | none | Path to app log file |
| `--out` | `./out` | Output directory |
| `--llm` | `none` | LLM mode: `none`, `mock` |
| `--no-redact` | redact on | Disable PII masking |

## Output Files

| File | LLM required | Description |
|------|-------------|-------------|
| `facts.json` | No | Extracted evidence with unique IDs (E*, F*, L*) |
| `hypotheses.json` | No | Scored hypotheses with evidence references |
| `report.md` | No | Human-readable report for Jira/Slack |
| `report.json` | Yes (mock/provider) | LLM-generated structured RCA with next steps |

## Architecture

```
Sources/
  CrashLensCore/           # Library
    Models/                 # Codable structs (Facts, Evidence, Hypothesis, Report)
    Parser/
      CrashParser.swift     # .crash file → evidence (E*, F*)
      LogParser.swift       # App logs → evidence (L*)
    Engine/
      HypothesisEngine.swift # Rule-based scoring → hypotheses (H*)
    LLM/
      LLMProvider.swift     # Protocol for LLM abstraction
      MockProvider.swift    # Deterministic mock for testing/CI
    Renderer/
      MarkdownRenderer.swift # facts + hypotheses → report.md
    Redaction/
      Redactor.swift        # PII masking (paths, emails, tokens, IPs)
    Pipeline.swift          # Orchestration
  CrashLensCLI/            # Executable (analyze, eval commands)
```

### Pipeline Design

The pipeline separates concerns so LLM is never the single point of failure:

- **Parser** (deterministic): extracts facts from crash/log text
- **Redactor** (deterministic): masks PII before any output
- **HypothesisEngine** (deterministic): scores root-cause candidates using rules
- **MarkdownRenderer** (deterministic): generates report.md — always works
- **LLMProvider** (optional): generates report.json — fails gracefully

LLM receives only pre-extracted evidence (not raw logs), must output JSON with evidence ID references, and falls back to deterministic report on any failure.

## Hypothesis Categories

| Category | Signals |
|----------|---------|
| memory | EXC_BAD_ACCESS, SIGSEGV, KERN_INVALID_ADDRESS |
| watchdog | 0x8badf00d termination, main thread hang |
| oom | Jetsam, RESOURCE_LIMIT, memory warnings |
| concurrency | Race conditions, reconnect during processing |
| network | Connection timeout, reconnect storm |
| assertion | SIGABRT, fatalError, precondition failure |

## Testing

```bash
swift test           # 45 unit tests
crashlens eval --suite ./golden --llm mock  # 5 golden set cases
```

## License

MIT
