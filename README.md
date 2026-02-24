# CrashLens

심볼이 없는(unsymbolicated) iOS 크래시 로그를 구조화된 RCA 리포트로 변환하는 Swift CLI.

결정론적 파싱 + 룰 기반 가설 점수화 + 선택적 LLM 리포트 생성. **LLM은 선택 사항이며, LLM 없이도 유용합니다.**

> [English version below](#english)

## 왜 만들었나

크래시 대응(triage)은 느립니다. 로그는 길고, 맥락은 흩어져 있고, "무슨 일이 일어났는가 -> 왜 -> 다음에 뭘 해야 하는가" 루프는 숙련된 엔지니어에게 집중됩니다. CrashLens는 이 루프의 구조화 가능한 부분을 자동화합니다:

1. **사실 추출(Facts)** -- 크래시 로그와 앱 로그에서 고유 ID가 부여된 증거(Evidence)를 파싱
2. **가설 점수화(Hypothesis)** -- 6개 카테고리(memory, watchdog, OOM, concurrency, network, assertion)에 대한 룰 기반 점수화
3. **리포트 생성** -- Jira/Slack에 바로 붙일 수 있는 마크다운 리포트 + 선택적 LLM 구조화 JSON

```
.crash + .log -> [Parser] -> [HypothesisEngine] -> [Renderer] -> report.md
                                                        |
                                                  (선택: LLM)
                                                        |
                                                   report.json
```

## 설치

```bash
git clone https://github.com/YOUR_USERNAME/CrashLens.git
cd CrashLens
swift build -c release
# 바이너리 위치: .build/release/crashlens
```

요구 사항: macOS 14+, Swift 6

## 사용법

### 초기 설정 (최초 1회)

```bash
# 인터랙티브 설정
crashlens init

# 또는 비인터랙티브
crashlens config set --llm claude --key sk-ant-...

# 현재 설정 확인
crashlens config show
```

설정 후 `--llm`, `--api-key` 플래그 없이 바로 실행 가능:

```bash
crashlens analyze --crash ./samples/crash_01.crash --out ./out
```

### 크래시 로그 분석

```bash
# LLM 없이 (결정론적 분석만)
crashlens analyze \
  --crash ./samples/crash_01.crash \
  --logs ./samples/app_01.log \
  --out ./out

# Claude
ANTHROPIC_API_KEY=sk-ant-... crashlens analyze \
  --crash ./samples/crash_01.crash \
  --logs ./samples/app_01.log \
  --out ./out \
  --llm claude

# Gemini
GEMINI_API_KEY=AIza... crashlens analyze \
  --crash ./samples/crash_01.crash \
  --out ./out \
  --llm gemini

# OpenAI (모델 지정 가능)
OPENAI_API_KEY=sk-... crashlens analyze \
  --crash ./samples/crash_01.crash \
  --out ./out \
  --llm openai \
  --model gpt-4o

# API 키를 플래그로 직접 전달
crashlens analyze \
  --crash ./samples/crash_01.crash \
  --out ./out \
  --llm claude \
  --api-key sk-ant-...

# 부분 크래시 조각도 분석 가능 (LLM이 raw text에서 추론)
crashlens analyze \
  --crash ./samples/shoplive_fragment.crash \
  --out ./out \
  --llm claude
```

**출력 예시:**

```
CrashLens v0.1.0
Analyzing: ./samples/crash_01.crash
Logs: ./samples/app_01.log
LLM: claude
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

### 회귀 테스트 (eval)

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

### 옵션

| 옵션 | 기본값 | 설명 |
|------|--------|------|
| `--crash` | 필수 | `.crash` 파일 경로 |
| `--logs` | 없음 | 앱 로그 파일 경로 |
| `--out` | `./out` | 출력 디렉토리 |
| `--llm` | `none` | LLM 모드: `none`, `mock`, `claude`, `gemini`, `openai` |
| `--api-key` | 없음 | API 키 (없으면 환경변수 사용) |
| `--model` | provider 기본값 | 모델 오버라이드 (예: `gpt-5.2-codex`, `claude-opus-4-6`) |
| `--no-redact` | 기본 켜짐 | 민감정보 마스킹 비활성화 |

### 서브커맨드

| 커맨드 | 설명 |
|--------|------|
| `analyze` | 크래시 로그 분석 (기본) |
| `init` | 인터랙티브 초기 설정 |
| `config set` | 비인터랙티브 설정 (`--llm`, `--key`) |
| `config show` | 현재 설정 확인 (키 마스킹) |
| `eval` | 골든셋 회귀 테스트 |

**LLM별 환경변수:**

| LLM | 환경변수 | 기본 모델 |
|-----|----------|-----------|
| `claude` | `ANTHROPIC_API_KEY` | `claude-sonnet-4-6` |
| `gemini` | `GEMINI_API_KEY` | `gemini-2.0-flash` |
| `openai` | `OPENAI_API_KEY` | `gpt-4o` |

## 출력 파일

| 파일 | LLM 필요 | 설명 |
|------|----------|------|
| `facts.json` | 아니오 | 고유 ID가 부여된 증거 (E*, F*, L*) |
| `hypotheses.json` | 아니오 | 증거 참조가 포함된 점수화된 가설 |
| `report.md` | 아니오 | Jira/Slack에 붙일 수 있는 사람이 읽을 수 있는 리포트 |
| `report.json` | 예 (mock/provider) | LLM이 생성한 구조화된 RCA + 다음 액션 |

## 아키텍처

```
Sources/
  CrashLensCore/           # 라이브러리
    Models/                 # Codable 구조체 (Facts, Evidence, Hypothesis, Report)
    Parser/
      CrashParser.swift     # .crash 파일 -> 증거 (E*, F*)
      LogParser.swift       # 앱 로그 -> 증거 (L*)
    Engine/
      HypothesisEngine.swift # 룰 기반 점수화 -> 가설 (H*)
    LLM/
      LLMProvider.swift     # LLM 추상화 Protocol
      MockProvider.swift    # 테스트/CI용 결정론적 mock
    Renderer/
      MarkdownRenderer.swift # facts + hypotheses -> report.md
    Redaction/
      Redactor.swift        # 민감정보 마스킹 (경로, 이메일, 토큰, IP)
    Pipeline.swift          # 오케스트레이션
  CrashLensCLI/            # 실행 파일 (analyze, eval 커맨드)
```

### 파이프라인 설계 원칙

LLM이 단일 장애 지점(single point of failure)이 되지 않도록 관심사를 분리했습니다:

- **Parser** (결정론적): 크래시/로그 텍스트에서 사실을 추출
- **Redactor** (결정론적): 출력 전 민감정보 마스킹
- **HypothesisEngine** (결정론적): 룰 기반으로 원인 후보 점수화
- **MarkdownRenderer** (결정론적): report.md 생성 -- 항상 동작
- **LLMProvider** (선택적): report.json 생성 -- 실패 시 graceful fallback

LLM은 사전 추출된 증거(evidence)와 raw 크래시 텍스트를 함께 받아 파서가 뽑지 못한 정보도 추론합니다. evidence ID 참조가 포함된 JSON만 출력하며, 실패 시 결정론적 리포트로 폴백합니다.

## 가설 카테고리

| 카테고리 | 시그널 |
|----------|--------|
| memory | EXC_BAD_ACCESS, SIGSEGV, KERN_INVALID_ADDRESS |
| watchdog | 0x8badf00d 종료, 메인 스레드 행 |
| oom | Jetsam, RESOURCE_LIMIT, 메모리 경고 |
| concurrency | Race condition, 재연결 중 처리 경합 |
| network | 연결 타임아웃, 재연결 폭주 |
| assertion | SIGABRT, fatalError, precondition 실패 |

## 테스트

```bash
swift test                                    # 유닛 테스트 53개
crashlens eval --suite ./golden --llm mock    # 골든셋 5개 케이스
```

---

<a id="english"></a>

## English

Swift CLI that turns unsymbolicated iOS crash logs into structured RCA reports.

Deterministic parsing + rule-based hypothesis scoring + optional LLM report generation. **LLM is optional -- the tool is useful without it.**

### Install

```bash
git clone https://github.com/YOUR_USERNAME/CrashLens.git
cd CrashLens
swift build -c release
```

Requires: macOS 14+, Swift 6

### Quick Start

```bash
# Without LLM
crashlens analyze --crash ./samples/crash_01.crash --logs ./samples/app_01.log --out ./out

# Claude
ANTHROPIC_API_KEY=sk-ant-... crashlens analyze --crash my.crash --out ./out --llm claude

# Gemini
GEMINI_API_KEY=AIza... crashlens analyze --crash my.crash --out ./out --llm gemini

# OpenAI (with model override)
OPENAI_API_KEY=sk-... crashlens analyze --crash my.crash --out ./out --llm openai --model gpt-5.2-codex

# Partial crash fragment -- LLM reasons from raw text even without full format
crashlens analyze --crash fragment.crash --out ./out --llm claude

# Eval
crashlens eval --suite ./golden --llm mock
```

### Options

| Option | Default | Description |
|--------|---------|-------------|
| `--crash` | required | Path to `.crash` file |
| `--logs` | none | Path to app log file |
| `--out` | `./out` | Output directory |
| `--llm` | `none` | LLM mode: `none`, `mock`, `claude`, `gemini`, `openai` |
| `--api-key` | none | API key (falls back to env var) |
| `--model` | provider default | Model override (e.g. `gpt-5.2-codex`, `claude-opus-4-6`) |
| `--no-redact` | on | Disable PII redaction |

### Pipeline

```
.crash + .log -> [Parser] -> [HypothesisEngine] -> [Renderer] -> report.md
                                                        |
                                                  (optional LLM)
                                                        |
                                                   report.json
```

- Parser, Redactor, HypothesisEngine, MarkdownRenderer are fully deterministic
- LLM receives pre-extracted evidence **and** raw crash text — can reason beyond what the parser extracted
- Supports Claude, Gemini, OpenAI (URLSession only, no external SDKs)
- 53 unit tests + 5 golden set eval cases

## License

MIT
