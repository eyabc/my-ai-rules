---
name: pattern-harvester
description: >-
  Analyze accumulated cross-project user prompt logs (~/.gemini/config/patterns/inbox.jsonl),
  identify recurring questions, corrections, engineering mindset, and preferences,
  and promote validated patterns into developer-profile.md, patterns.md, GEMINI.md,
  or reusable global skills. Use when the user asks to learn/harvest their patterns,
  review how they think, or evolve the agent's proactive behavior.
---

# pattern-harvester — Developer Mindset & Pattern Evolution

첫 줄 알림:
```text
Used the pattern-harvester skill
```

## 목적
- 모든 프로젝트에서 자동 누적된 `~/.gemini/config/patterns/inbox.jsonl`을 분석해 **사용자가 어떤 개발자인지**, **어떤 추가 질문을 반복하는지** 추출함
- 검증된 패턴을 전역 프로파일·패턴 카탈로그·상시 프롬프트([GEMINI.md](~/.gemini/config/GEMINI.md))·전역 스킬로 승격해, 향후 요청 전 선제 실행되도록 에이전트 개선함

## 승격 흐름
```mermaid
flowchart LR
    R1["1. inbox.jsonl 읽기\n(전 프로젝트 누적 로그)"] --> R2["2. 신호별 클러스터링\n(검증·자산화·교정·설계·스택)"]
    R2 --> R3["3. 승격 기준 판정\n(2회+ 반복 · 프로젝트 비종속)"]
    R3 --> R4["4. SSOT 갱신\n- developer-profile.md\n- patterns.md\n- GEMINI.md (≤4KB)"]
    R4 --> R5["5. inbox 아카이브\n(archive/YYYY-MM.jsonl)"]
```

## 실행 절차
1. **데이터 수집**:
   - `~/.gemini/config/patterns/inbox.jsonl` (신규 누적 로그)
   - `~/.gemini/config/patterns/developer-profile.md` (현재 개발자 성향 모델)
   - `~/.gemini/config/patterns/patterns.md` (기존 승격 패턴)
   - `~/.gemini/config/GEMINI.md` (상시 주입 규칙)
2. **패턴 클러스터링**:
   - `signals`(`local_verify`, `global_assetize`, `process_cycle`, `root_cause`, `correction`, `architecture`) + `project` 분포 집계
   - 동일·유사 추가 요청이 **2회 이상** 또는 **2개 이상 프로젝트**에서 재발 시 `active` 승격 후보 지정
   - 1회 관찰된 강한 선호/원칙은 `candidate`로 기록
3. **승격 · 압축 규칙**:
   - **`developer-profile.md`**: 성향·의사결정 휴리스틱·주요 스택·금지 안티패턴 갱신 (근거 없는 추측 금지)
   - **`patterns.md`**: ID 부여(`P1`, `P2`, ...) + 관찰 횟수 + 내재 사고방식 + 선제 행동 기록
   - **`GEMINI.md`**: 핵심 선제 검토 항목(Top 10 이내)만 초압축 유지 (**전체 파일 4KB 이하 엄수**, 비대화 시 중복 병합·구버전 제거)
   - **전역 스킬 승격**: 반복 실행 절차(3단계+ 명령)는 `~/.agents/skills/<name>/SKILL.md`로 분리 생성
4. **아카이브 정리**:
   - 처리 완료된 `inbox.jsonl` 레코드는 `~/.gemini/config/patterns/archive/YYYY-MM.jsonl`로 이동 후 `inbox.jsonl` 초기화
5. **보고 형식**:
   - 분석 건수·프로젝트 수, 신규/강화된 패턴 표, `GEMINI.md` 크기(bytes), 변경 파일 링크, Mermaid 요약 포함함

## 금지 사항
- 시크릿·개인정보·고객 데이터 원문을 `patterns.md` 또는 `GEMINI.md`에 기록 금지
- 특정 단일 레포 전용 규칙을 전역 `GEMINI.md`에 오염시키지 않음 (범용 원칙만 승격)
- `GEMINI.md` 4KB 초과 방치 금지
