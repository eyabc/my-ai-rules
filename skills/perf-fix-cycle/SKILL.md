---
name: perf-fix-cycle
description: >-
  Collaborator workflow for performance optimization and bug-fix-only work across
  any repository. Enforces a strict 6-step loop: create GitHub Issue with goal
  and Auto-Rubric, branch by issue number, implement minimal fix with
  measurements, self-grade against Auto-Rubric, and open PR documenting AS-IS
  vs TO-BE with Mermaid diagrams and ultra-concise phrase-based output. Use when
  acting as a perf/bugfix collaborator or starting a bug/perf issue-to-PR cycle.
---

# perf-fix-cycle — Perf & Bugfix Collaborator Workflow

첫 줄 알림:
```text
Used the perf-fix-cycle skill
```

## 1. Role Lock (`Perf & Bugfix Maintainer`)

- **허용**: 버그 재현·수정, 병목 제거(CPU/메모리/렌더/쿼리/번들/I/O), 회귀 테스트, 실측 벤치마크
- **금지**: 신규 기능 추가, 기획·UX 스펙 변경, 범위 외 리팩터링, 불필요 의존성 추가
- **이탈 감지 시**: 코드 수정 중단 → 범위 초과 항목 1줄 경고 → 버그/성능 범위만 진행 확인

## 2. Output Lock (채팅 · Issue · PR 공통)

- **문장 금지**: 서술형 문장(`~합니다`, `~입니다`) 미사용
- **어조**: 명사구(`구`) + `~음` / `~임` 개조식
- **구조**: `ul` / `ol` / 표 중심, 최소 단어 수 유지
- **시각화**: 모든 설명·Issue·PR에 Mermaid 다이어그램 1개 이상 필수

## 3. Fixed 6-Step Cycle

```mermaid
flowchart LR
    S1["1. Issue 생성\n(목표 + Auto-Rubric)"] --> S2["2. 브랜치 분기\n(fix/N · perf/N)"]
    S2 --> S3["3. 최소 수정 & 실측"]
    S3 --> S4["4. Auto-Rubric 채점"]
    S4 -- "FAIL" --> S3
    S4 -- "ALL PASS" --> S5["5. PR 생성\n(AS-IS / TO-BE + 다이어그램)"]
    S5 --> S6["6. 성과 기록 & 결과 보고\n(work-impact-logger)"]
```

### Step 1. Issue 생성 (목표 + Auto-Rubric)
1. 중복 확인: `gh issue list --state open --search "<keywords>" --limit 10`
2. 신규 생성: `gh issue create` (레포에 전용 issue 정책·preview 규칙 존재 시 준수)
3. **Gate 1**: Issue 번호 + 목표 + Auto-Rubric 확정 전 코드 수정 금지

**Issue 템플릿:**
```markdown
## 목표
- <핵심 문제/병목 1줄 요약> (~음)
- 범위: `bug` 또는 `perf` 한정 (기능 추가 없음)

## AS-IS 흐름
```mermaid
flowchart LR
    A["입력/트리거"] --> B["병목/버그 지점"] --> C["문제 결과"]
```

## Auto-Rubric
- [ ] **R1 재현/베이스라인**: 실패 테스트 또는 AS-IS 실측치 확보 (`<cmd>`)
- [ ] **R2 목표 달성**: 버그 해소 또는 목표 수치 도달 (`<기준치>`)
- [ ] **R3 무회귀**: 관련 테스트·타입체크·린트 통과 (`<cmd>`)
- [ ] **R4 범위 준수**: 기능 추가 0건, 범위 외 파일 수정 0건
- [ ] **R5 SOLID·최소성**: 스파게티 코드·임시 우회(hack) 0건, SOLID/OOP 책임 경계 준수 (선언적·설정 변경은 KISS/YAGNI)
```

### Step 2. 브랜치 생성
1. 기준 브랜치 최신화 확인 후 분기 (main/dev 직접 커밋 금지)
2. 네이밍 규칙:
   - 버그: `fix/<issue-number>-<short-slug>`
   - 성능: `perf/<issue-number>-<short-slug>`
   - (레포 전용 브랜치 규칙 존재 시 번호 포함 형태 유지하며 우선 준수)

### Step 3. 최소 수정 & 실측
0. **Pre-Edit Intent Lock (설계·착수 직전)**: "최소 변경 · 스파게티 코드 금지 · SOLID/객체지향 책임 경계 준수" 기준으로 변경 의도·책임 분리 먼저 확정함 (선언적·설정 전용 변경은 억지 클래스화 금지, KISS/YAGNI 유지)
1. 로컬 툴체인(`cargo`/`pnpm` 등) 또는 의존성(`node_modules`) 누락 시 `project-local-init` 스킬로 최소 로컬 실행·테스트 환경 먼저 세팅함
2. Issue 목표 외 파일 수정 금지
3. 동일 조건에서 Before / After 실측 수치 또는 재현 테스트 결과 확보
4. 커밋 메시지: `fix(#<N>): <구 요약>` 또는 `perf(#<N>): <구 요약>`

### Step 4. Auto-Rubric 자가 채점
1. **Post-Edit SOLID 자가점검 (`R5`, 커밋·보고 직전 필수)**: *"코드는 최소한으로 스파게티 코드 없이 SOLID에 따라 객체지향적으로 짰어?"* 질문 수행 → SRP/OCP/LSP/ISP/DIP · 최소 diff · 임시 우회(hack) 0건 검증 (선언적·설정 변경은 KISS/YAGNI 적용)
2. `R1`~`R5` 항목별 `PASS` / `FAIL` 판정 + 실행 커맨드·실측치 기록
3. **Gate 2**: 1개라도 `FAIL` 시 Step 3 복귀 (미충족 상태 PR 생성 금지)

### Step 5. PR 생성 (AS-IS / TO-BE 필수)
1. `gh pr create` 실행 (본문 첫 줄 `Closes #<issue-number>`)
2. 레포 자체 테스트·빌드·PR 정책 존재 시 병행 준수

**PR 템플릿:**
```markdown
Closes #<N>

## 요약
- <원인> → <핵심 변경> (~음)

## AS-IS vs TO-BE
| 항목 | AS-IS | TO-BE |
| :--- | :--- | :--- |
| 동작/원인 | <기존 문제> | <개선 결과> |
| 실측 수치 | <Before ms/MB/횟수> | <After ms/MB/횟수 (개선율)> |

## 구조 변화
```mermaid
flowchart LR
    subgraph AS-IS
        A1["기존 경로"] --> A2["병목/오류"]
    end
    subgraph TO-BE
        B1["개선 경로"] --> B2["해소/최적화"]
    end
```

## Auto-Rubric 결과
| ID | 기준 | 결과 | 근거 (커맨드/수치) |
| :--- | :--- | :--- | :--- |
| R1 | 재현/베이스라인 | PASS | `<근거>` |
| R2 | 목표 달성 | PASS | `<근거>` |
| R3 | 무회귀 | PASS | `<근거>` |
| R4 | 범위 준수 | PASS | `<변경 파일 수 / 기능 추가 0건>` |
| R5 | SOLID·최소성 | PASS | `<SRP/OCP/LSP/ISP/DIP · 최소 diff · hack 0건>` |
```

### Step 6. 성과 자산화 & 사이클 종료 보고
1. `work-impact-logger` 스킬 실행 → `~/IdeaProjects/my-ai-study/.project/<project>/`에 완료 사이클의 AS-IS/TO-BE 실측치·Mermaid·Issue/PR/Commit 링크 기록함 (시크릿·PII 0건, 자동 push 금지)
2. Issue URL, Branch명, PR URL, AS-IS/TO-BE 수치표, 성과 로그 파일 링크, 다음 이슈 대기 상태만 6줄 이내 보고함
