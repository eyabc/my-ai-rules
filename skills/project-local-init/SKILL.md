---
name: project-local-init
description: >-
  Bootstrap a fresh repository or worktree with the minimal local toolchain,
  dependencies, and fastest runnable dev profile so fixes can be verified
  locally before PR. Use at project init, fresh worktree setup, or whenever
  local build/runtime tools (rustup/cargo, pnpm/corepack, uv/python, node_modules)
  are missing.
---

# project-local-init — Minimal Local Init & Run Bootstrap

첫 줄 알림:
```text
Used the project-local-init skill
```

## 목적
- 신규 클론·워크트리 init 시 누락 툴체인·의존성 자동 판별 후 최소 세팅으로 로컬 테스트·앱 기동 확보함
- 전체 릴리즈 빌드·무거운 선택 기능(ML/C++/네이티브 부가 모듈) 배제, 검증에 필요한 최소 프로파일 우선 적용함

## 실행 흐름
```mermaid
flowchart LR
    P1["1. 환경·스택 진단\n(디스크 · 툴체인 · lockfile)"] --> P2["2. 누락 툴체인 설치\n(비대화형 · 버전 고정 우선)"]
    P2 --> P3["3. 의존성 설치\n(frozen lockfile)"]
    P3 --> P4["4. 최소 프로파일 검증\n(단위 테스트 → 최소 dev 기동)"]
```

## Step 1. 환경 · 스택 진단 (1회 배치)
```bash
df -h /
which git node pnpm corepack bun cargo rustc rustup uv python3 brew cmake protoc 2>&1 || true
ls -la package.json pnpm-lock.yaml Cargo.toml src-tauri/Cargo.toml pyproject.toml .env.example 2>&1 || true
```

- **디스크 여유 확인**: Rust/Tauri 빌드 시 최소 15GiB 이상 확인함
- **레포 고정 버전 우선**: `package.json#packageManager`, `rust-toolchain.toml`, `.nvmrc`, `.python-version`, `docs/ops/build-strategy.md` 우선 준수함

## Step 2. 누락 툴체인 비대화형 설치
| 스택 감지 기준 | 누락 툴 | 비대화형 설치 커맨드 |
| :--- | :--- | :--- |
| `Cargo.toml` / `src-tauri/Cargo.toml` | `rustup` / `cargo` | `curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs \| sh -s -- -y --default-toolchain <레포고정버전\|stable>` → `source "$HOME/.cargo/env"` |
| `packageManager: pnpm@*` | Corepack 프롬프트 차단 | `COREPACK_ENABLE_DOWNLOAD_PROMPT=0 pnpm --version` |
| `pyproject.toml` / `requirements.txt` | `uv` | `curl -LsSf https://astral.sh/uv/install.sh \| sh` |
| C/C++ 네이티브 크레이트 | `xcode-select` / `cmake` / `protoc` | `xcode-select --install` / `brew install cmake protobuf` (최소 프로파일에서 회피 가능 시 생략) |

## Step 3. 의존성 설치 (Frozen Lockfile 원칙)
- **Node/pnpm**: `COREPACK_ENABLE_DOWNLOAD_PROMPT=0 pnpm install --frozen-lockfile`
- **Node/npm**: `npm ci`
- **Node/bun**: `bun install --frozen-lockfile`
- **Python/uv**: `uv sync --frozen`
- **주의**: 수동 패치 금지, lockfile 변조 금지

## Step 4. 최소 프로파일 테스트 · 로컬 앱 기동
| 프로젝트 유형 | 최소 단위 테스트 | 최소 로컬 기동 |
| :--- | :--- | :--- |
| **Tauri (Rust + Web)** | `cargo test --lib --no-default-features <filter>` (레포 래퍼 존재 시 래퍼 우선) | 무거운 선택 피처(ML/LanceDB/Whisper 등) 제외 `--no-default-features`로 `tauri dev` 기동 (UI/창 동작 검증) |
| **Next.js / Vite Web** | `pnpm test <spec>` | `pnpm dev` + 대상 라우트 헬스/렌더 확인 |
| **Python / FastAPI** | `uv run pytest <target>` | `uv run uvicorn ... --reload` |

### Tauri 최소 로컬 기동 체크리스트
1. `src-tauri/Cargo.toml` `[features]` 확인 → `default` 중 무거운 선택 피처(DB/ML/음성/OCR 등) 파악
2. `cargo check --manifest-path src-tauri/Cargo.toml --no-default-features`로 최소 피처 컴파일 가능 여부 먼저 확인
3. `pnpm exec tauri dev --no-default-features` (또는 레포 전용 래퍼)로 실제 창 기동 후 동작·시각 확인
4. 검증 종료 후 백그라운드 dev 프로세스 정리

## 금지 사항
- 인터랙티브 프롬프트 방치 금지 (`-y`, `COREPACK_ENABLE_DOWNLOAD_PROMPT=0` 필수)
- 시크릿(`.env.local` 키/토큰) 로그 출력·커밋 금지
- 레포 전용 빌드/락 래퍼 우회 금지 (단, `cargo`/`node_modules` 부재 시 설치 후 래퍼 사용)
