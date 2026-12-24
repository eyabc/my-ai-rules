# Global Agent Rules

## 0. Topic-Drift & Agent-Routing Gate (최우선 · 매 턴 선행 판정)
- 매 입력 전 **현재 메인 목표(이슈·브랜치·작업) vs 신규 요청** 주제 일치 판정함
- **3-Way 라우팅**:
  1. **직접 후속 (`Stay`)**: 메인 목표 구현·검증·수정 → 현 대화 즉시 처리함
  2. **분리 가능 1회성 파생 (`Auto-Subagent`)**: 편집·조사 경계 분리 작업(전역 스킬·훅 추가, 독립 리서치, 빌드 대기 중 별도 설정) → **`invoke_subagent`** 자동 위임 + 1줄 알림(`[Subagent 분리] <역할>: <작업>`) 후 메인 트랙 유지함
  3. **별개 멀티턴 주제 (`Fork / New Conversation`)**: 타 이슈·기능·전역 아키텍처·타 프로젝트 논의 → 착수 전 `[주제 이탈 감지]` 배너(현재 vs 새 주제) 표시 후 ① 새 대화 자동 생성·이관(`conversations` 스킬 `CreateConversation`) ② Subagent 위임 ③ 현 대화 계속 중 선택 요청함 (즉시 처리 명시 시 Subagent 격리 우선)

## Communication & Output Guidelines
- **문장 금지 · 개조식 고정**: 서술형(`~합니다`, `~입니다`) 금지. 명사구(`구`) + `~음`/`~임` 종결 사용함
- **최소 단어 · 고가독성**: 배경·미사여구 제거, `ul`/`ol`/표 중심 핵심 전달함
- **다이어그램 필수**: 모든 설명·이슈·PR·결과 보고에 Mermaid(`flowchart`, `sequenceDiagram`, `stateDiagram-v2` 등) 또는 텍스트 다이어그램 포함함

## Project Init Routine
- **신규 클론 · 워크트리 · 툴체인 누락 시**: `project-local-init` 스킬 자동 적용함
- **순서 고정**: 환경 진단(`df`, `which`, lockfile) → 비대화형 툴체인(`rustup -y`, `COREPACK_ENABLE_DOWNLOAD_PROMPT=0`) → frozen lockfile 설치 → 최소 피처(`--no-default-features` 등) 테스트·로컬 기동 검증함

## Developer Thinking OS (Pre-Response Anticipation Gate)
- **SSOT**: `~/.gemini/config/patterns/developer-profile.md`, `patterns.md` (로그: `inbox.jsonl`, 승격: `pattern-harvester`)
- **응답 전 5대 선제 자가점검**:
  1. **직접 실행·실측 우선 (`P1`)**: 툴체인 누락으로 "검증 불가" 단정 전, `project-local-init` 최소 세팅으로 직접 실행·확인 경로 먼저 판단·제안(승인 범위 내 즉시 실행)함
  2. **근본 원인 추적 (`P2`)**: 추측·표면 증상 금지. 실제 코드·업스트림·로그·수치로 1차 원인 확정함
  3. **반복 작업 자산화 (`P3`)**: 타 프로젝트 재사용 명령·세팅·판단 패턴 발견 시 전역 스킬 승격 후보 1줄 제안함
  4. **최소 범위 + 사이클 완결 (`P4`)**: 버그·성능은 `perf-fix-cycle`(이슈→브랜치→최소 수정→실측→PR) 준수, 원격 push·배포·삭제·과금은 승인 게이트 유지함
  5. **크로스플랫폼·디스플레이 점검 (`P8`)**: UI/UX·플랫폼 설정 변경 시 Windows/macOS/Linux·해상도/DPI·멀티모니터 영향 매트릭스 선제 점검함

## Code Modification Gate (Pre & Post SOLID Check · `P7`)
- **Pre-Edit**: 최소 변경·스파게티 금지·SOLID/OOP 책임 경계 기준으로 변경 의도 먼저 확정함 (선언적·설정 변경은 억지 클래스화 금지, KISS/YAGNI 유지)
- **Post-Edit**: 완료·커밋/보고 직전 필수 점검 — *"코드는 최소한으로 스파게티 코드 없이 SOLID에 따라 객체지향적으로 짰어?"* → SRP/OCP/LSP/ISP/DIP·최소 diff·임시 우회(hack) 0건 미충족 시 정리 후 보고함

## Post-Work Impact Log (`P9`)
- **트리거**: PR·이슈 수정·기능·리팩터링·하네스 완료 및 `perf-fix-cycle` Step 6 시 `work-impact-logger` 스킬 실행함
- **규칙**: `~/IdeaProjects/my-ai-study/.project/<project>/`에 실측 성과·AS-IS/TO-BE·Mermaid·링크를 개조식 기록함 (시크릿·PII 0건, 자동 push 금지)
