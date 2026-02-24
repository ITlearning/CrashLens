# CrashLens Config & Init Design

Date: 2026-02-24

## Problem

API key를 매 실행마다 `--api-key` 플래그 또는 환경변수로 전달해야 함. 단독 CLI로 사용 시 불편.

## Goal

최초 1회 `crashlens init`으로 API key + default LLM을 설정하면 이후 `crashlens analyze --crash file.crash`만으로 실행 가능.

## UX Flow

```bash
# 최초 1회
crashlens init
# > Which LLM? [claude/gemini/openai/none]: claude
# > API key: sk-ant-...
# ✓ Saved to ~/.config/crashlens/config.json

# 이후 (플래그 불필요)
crashlens analyze --crash file.crash
# LLM: claude (from config)
```

## API Key 조회 우선순위

1. `--api-key` 플래그
2. 환경변수 (`ANTHROPIC_API_KEY` / `GEMINI_API_KEY` / `OPENAI_API_KEY`)
3. `~/.config/crashlens/config.json`
4. 에러

## New Commands

| Command | Description |
|---------|-------------|
| `crashlens init` | 인터랙티브 셋업 — LLM 선택 + key 입력 + config 저장 |
| `crashlens config set --llm claude --key sk-...` | 비인터랙티브 설정 (스크립트/CI용) |
| `crashlens config show` | 현재 config 출력 (key 마스킹) |

## Config File

경로: `~/.config/crashlens/config.json`

```json
{
  "default_llm": "claude",
  "claude_key": "sk-ant-...",
  "gemini_key": "AIza...",
  "openai_key": "sk-..."
}
```

- 파일 권한: `0600` (소유자만 읽기/쓰기)
- key 없는 provider는 필드 생략

## New Files

```
Sources/CrashLensCLI/
  InitCommand.swift         # crashlens init (인터랙티브)
  ConfigCommand.swift       # crashlens config set/show + ConfigSubcommand 그룹
Sources/CrashLensCore/
  Config/
    CrashLensConfig.swift   # Codable 모델 + configURL + load() + save()
```

## Modified Files

- `CrashLensCommand.swift` — subcommands에 `InitCommand`, `ConfigCommand` 추가
- `AnalyzeCommand.swift` — `resolveAPIKey`에 config 파일 조회 추가, `llm` 기본값을 config `default_llm`에서 읽도록 수정

## Out of Scope

- Keychain 저장 (v1에서는 제외)
- 다중 프로파일
