---
name: work-impact-logger
description: >-
  Log verified engineering achievements — explicitly separating developer
  leading (prompts, judgment, pushbacks) from agent execution (investigation,
  implementation, measurements) — with AS-IS vs TO-BE metrics, Mermaid
  diagrams, and Issue/PR/Commit links into
  ~/IdeaProjects/my-ai-study/.project/<project>/ after any completed
  PR, issue fix, feature, refactor, harness build, or perf-fix-cycle Step 6
  across any repository. Enforces ultra-concise Korean phrase-based output,
  zero secrets/PII, and no auto-push.
---

# work-impact-logger — Post-Work Achievement & Impact Archiver

첫 줄 알림:
```text
Used the work-impact-logger skill
```

## 1. 목적 · 트리거

- **목적**: 모든 프로젝트의 완료된 엔지니어링 성과를 **`내가 Agent를 이끈 내용 (프롬프트·판단)`**과 **`Agent가 수행한 성과 (구현·실측·산출물)`**로 명확히 분리하여 `~/IdeaProjects/my-ai-study/.project/<project>/`에 영구 자산화함
- **트리거**:
  - PR 생성·머지 완료 시
  - 이슈 버그 수정·성능 최적화 완료 시 (`perf-fix-cycle` Step 6 포함)
  - 신규 기능 구현·리팩터링·아키텍처 개선 완료 시
  - 전역/로컬 에이전트 하네스·스킬·가드 구축 완료 시

## 2. 실행 흐름

```mermaid
flowchart LR
    L1["1. 프로젝트명 감지\n(git remote / 워크스페이스)"] --> L2["2. 대상 디렉터리 점검\n(.project/<project>/)"]
    L2 --> L3["3. 사실 분리 수집\n(내 리딩 vs Agent 성과)"]
    L3 --> L4["4. 성과 마크다운 기록\n(역할 분리 표 + Mermaid)"]
    L4 --> L5["5. 체크리스트 · 보안 검증\n(개조식 · PII/경로 0건 · push 금지)"]
```

## 3. 실행 절차

### Step 1. 프로젝트명 정규화
1. `git remote get-url origin`에서 레포명 추출 후 소문자 `kebab-case` 정규화함 (`.git` 제거)
   - 예: `.../sample-app.git` 또는 워크트리 `/.../sample-app/worktree-a` → `sample-app`
2. git 원격 미존재 시 워크스페이스 상위 프로젝트 디렉터리명을 소문자 `kebab-case`로 사용함

### Step 2. 대상 디렉터리 · 기존 컨벤션 점검
1. 대상 경로 확인 및 생성: `~/IdeaProjects/my-ai-study/.project/<project-name>/`
2. 기존 파일 목록 점검:
   - 기존 파일이 이미 있으면 동일 네이밍·섹션 컨벤션 계승함
   - 기본 파일명: `YYYY-MM-DD_<kebab-slug>.md` (예: `2026-12-24_macos-maximize-fix-and-agent-harness.md`)
   - 동일 날짜·동일 세션의 연계 성과: 당일 기존 파일에 번호 섹션(`## N. ...`) 및 상단 요약표 행 추가함
   - 별도 독립 주제/이슈: 신규 `YYYY-MM-DD_<kebab-slug>.md` 생성함

### Step 3. 검증된 사실 분리 수집 (추측·날조 금지)
- **① 내가 Agent를 이끈 내용 (프롬프트 · 판단 · 리딩)**:
  - 사용자가 최초 포착한 문제/리스크, 정적 추정에 대한 실측 푸시백, 범위·아키텍처 의사결정, 품질/크로스플랫폼/보안 감사 질의, 자산화·프로세스 지시 (실제 세션 프롬프트·결정 근거만 기록함)
- **② Agent가 수행한 성과 (구현 · 실측 · 산출물)**:
  - 근본 원인 분석(파일·라인·업스트림 메커니즘), Git 메타(`Branch`, `Commit SHA`, 변경 파일 수 및 `+add/-del`), 실제 실행한 테스트/린트/빌드/벤치마크/실앱 실측 결과 (`AS-IS` vs `TO-BE`), 트래킹 링크(Issue/PR) 및 생성 자산
- 미실측 항목은 `미측정` 명시 (수치 추정·프롬프트 날조 금지)

### Step 4. 표준 성과 기록 템플릿 작성 (역할 분리 필수)

```markdown
# <Project> 기여 · 성과 기록 (YYYY-MM-DD)

> **일자:** YYYY-MM-DD · **범위:** <핵심 작업 범위> · **참조:** Issue `#<N>` / PR `#<M>` / commit `<sha>` · **구조:** 내 리딩(프롬프트·판단) vs Agent 실행 성과 분리 기록

## 1. 핵심 성과 요약 (내 리딩 vs Agent 실행 성과)

| 트랙 | 대상 | 내가 Agent를 이끈 내용 (프롬프트·판단) | Agent가 수행한 성과 (구현·실측·산출물) | 검증 지표 |
|---|---|---|---|---|
| **<트랙명>** | <프로젝트 (`#N` → PR `#M`)> | <핵심 프롬프트 · 푸시백 · 의사결정> | commit `<sha>` (`<F>파일 +<A>/-<D>`) · <원인 규명 · 산출물> | <실측·테스트 PASS 수치> |

---

## 2. <작업 제목> (`#<N>` → PR `#<M>`)

### 2.1 협업 흐름 (Human Leading → Agent Execution → Verified Impact)

```mermaid
flowchart LR
    subgraph H["내가 Agent를 이끈 내용 (프롬프트 · 판단)"]
        H1["문제 포착 · 방향 지시"]
        H2["실측/품질/리스크 푸시백"]
    end
    subgraph A["Agent가 수행한 성과 (구현 · 실측 · 산출물)"]
        A1["원인 규명 · 최소 구현"]
        A2["실측 · 회귀 테스트 · PR/산출물"]
    end
    subgraph V["검증된 최종 임팩트"]
        V1["AS-IS → TO-BE 정량 개선"]
    end
    H1 --> A1 --> V1
    H2 --> A2 --> V1
```

### 2.2 단계별 역할 분리 (내 리딩 vs Agent 성과)

| 단계 / 영역 | 내가 Agent를 이끈 내용 (프롬프트·판단) | Agent가 수행한 성과 (구현·실측·산출물) |
|---|---|---|
| **1. 원인 조사 · 방향 설정** | <사용자 제기 증상 · 제약 · 판단> (~음) | <실제 파일·라인·메커니즘 규명> (~음) |
| **2. 구현 · 품질 검증** | <최소 변경 · SOLID · 크로스플랫폼 지시> (~음) | `<path>` (`+<a1>/-<d1>`) · <회귀/가드 테스트 PASS> (~음) |

### 2.3 AS-IS vs TO-BE 실측 · 검증 지표

| 항목 | AS-IS | TO-BE | 근거 (커맨드/대상) |
|---|---|---|---|
| **핵심 지표** | `<Before 수치/현상>` | `<After 수치/결과>` | `<실행 커맨드/조건>` |
| **회귀 테스트** | `<기준>` | `<PASS 건수>` | `<테스트 커맨드>` |
| **SOLID · 범위** | `-` | `PASS` | `<최소 diff · hack 0건>` |

### 2.4 참조 링크
- **Issue**: `<URL>`
- **PR**: `<URL>`
- **Branch / Commit**: `<branch>` / `<sha>`
```

### Step 5. 최종 검증 체크리스트 · 보고
기록 완료 직전 아래 6항목 전수 확인함:
- [ ] **역할 분리 완결**: 모든 트랙·항목에 **`내가 Agent를 이끈 내용 (프롬프트·판단)`**과 **`Agent가 수행한 성과 (구현·실측·산출물)`** 명시 분리 여부 확인
- [ ] **Mermaid 포함**: `Human Leading → Agent Execution → Verified Impact` 흐름도 포함 최소 1개 이상 Mermaid 다이어그램 존재 여부 확인
- [ ] **개조식 준수**: 서술형(`~합니다`, `~입니다`) `0건` · 명사구 + `~음`/`~임` 종결 여부 확인
- [ ] **보안 · 프라이버시 무오염**: 시크릿·고객 PII·미정제 프로바이더 원문·로컬 사용자 경로(`/Users/...`, `C:\Users\...`) `0건` 확인
- [ ] **제품 레포 무오염**: 작업 대상 제품 레포 무변경 확인 (기록 파일은 `my-ai-study/.project/<project>/`에만 생성함)
- [ ] **무단 push 금지**: `my-ai-study` 및 작업 대상 레포 모두 원격 `git push` 미실행 상태 확인

최종 보고 시 생성·갱신된 성과 로그 파일의 클릭 가능한 링크 포함함

## 4. 필수 가드 · 금지 사항

- **리딩 vs 실행 분리 필수**: 모든 성과 항목은 `내가 Agent를 이끈 내용 (프롬프트·판단)`과 `Agent가 수행한 성과 (구현·실측·산출물)`을 반드시 분리 기록함 (단일 서술 혼재 금지 · 실제 대화에 없는 프롬프트 날조 금지)
- **문장 금지 · 개조식 고정**: 서술형(`~합니다`, `~입니다`) 금지, 명사구 + `~음`/`~임` 종결 사용함
- **Mermaid 필수**: 최소 1개 이상의 Mermaid 다이어그램(`flowchart`, `sequenceDiagram` 등) 포함함
- **시크릿 · 고객 PII · 로컬 경로 0건**: API 키, 토큰, 비밀번호, 고객/볼트 데이터, 비공개 개인정보, 비정제 프로바이더 원문, 로그 파일 내 로컬 사용자 절대경로(`/Users/...`) 기록 금지
- **자동 `git push` 금지**: `my-ai-study` 및 작업 대상 레포 모두 원격 push 자동 실행 금지 (로컬 파일 기록까지만 수행함)
- **허위 지표 금지**: 미실행 검증을 `PASS`로 표기하거나 미측정 수치를 추정 기입 금지
