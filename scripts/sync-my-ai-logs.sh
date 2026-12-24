#!/usr/bin/env bash
# Sync cross-project AI prompt & project logs (~/.gemini/config/patterns/inbox.jsonl)
# to the PRIVATE eyabc/my-ai-logs repository.
#
# Hard safety invariants:
# - MUST verify GitHub repo is PRIVATE (isPrivate === true) BEFORE writing or pushing.
# - Exit 2 immediately if repo is PUBLIC or visibility cannot be confirmed.
# - Redacts secrets, tokens, JWTs, API keys, and local home paths before writing.
# - Atomic lockfile prevents concurrent background runs from colliding.
# - Never force-pushes.

set -euo pipefail
export GIT_TERMINAL_PROMPT=0

REPO_SLUG="${MY_AI_LOGS_SLUG:-eyabc/my-ai-logs}"
REPO_DIR="${MY_AI_LOGS_REPO:-$HOME/IdeaProjects/my-ai-logs}"
INBOX_PATH="${MY_AI_LOGS_INBOX:-$HOME/.gemini/config/patterns/inbox.jsonl}"
LOCK_DIR="$HOME/.gemini/config/patterns/.sync-my-ai-logs.lock"

DRY_RUN=0
DO_COMMIT=0
DO_PUSH=0

usage() {
  cat <<'EOF'
Usage: sync-my-ai-logs.sh [--dry-run] [--commit] [--push]
  --dry-run   Verify private visibility and preview merge stats without writing
  --commit    Commit updated logs/prompts.jsonl and README.md locally
  --push      Push committed changes to origin/main (requires --commit, no force)
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    --commit)
      DO_COMMIT=1
      shift
      ;;
    --push)
      DO_PUSH=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "error: unknown argument: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

# Acquire atomic lock (clean stale lock older than 10 minutes).
if [[ -d "$LOCK_DIR" ]]; then
  if find "$LOCK_DIR" -maxdepth 0 -mmin +10 >/dev/null 2>&1; then
    rmdir "$LOCK_DIR" 2>/dev/null || true
  fi
fi
if ! mkdir "$LOCK_DIR" 2>/dev/null; then
  exit 0
fi
trap 'rmdir "$LOCK_DIR" 2>/dev/null || true' EXIT

# HARD SAFETY CHECK: Refuse to operate unless GitHub confirms repo is PRIVATE.
IS_PRIVATE="$(gh repo view "$REPO_SLUG" --json isPrivate --jq '.isPrivate' 2>/dev/null || echo "false")"
VISIBILITY="$(gh repo view "$REPO_SLUG" --json visibility --jq '.visibility' 2>/dev/null || echo "UNKNOWN")"

if [[ "$IS_PRIVATE" != "true" ]]; then
  echo "BLOCKED: $REPO_SLUG is NOT confirmed private (visibility=$VISIBILITY, isPrivate=$IS_PRIVATE)." >&2
  echo "Refusing to sync or push prompt logs." >&2
  exit 2
fi

if [[ ! -d "$REPO_DIR/.git" ]]; then
  echo "error: local clone not found at $REPO_DIR" >&2
  exit 1
fi

if [[ ! -f "$INBOX_PATH" ]]; then
  echo "[skip] inbox not found at $INBOX_PATH"
  exit 0
fi

OUT_LOG="$REPO_DIR/logs/prompts.jsonl"
OUT_README="$REPO_DIR/README.md"

node --input-type=module - "$INBOX_PATH" "$OUT_LOG" "$OUT_README" "$DRY_RUN" <<'NODE'
import { readFileSync, writeFileSync, existsSync, mkdirSync } from 'node:fs';
import { dirname } from 'node:path';
import { homedir } from 'node:os';

const [inboxPath, outLogPath, outReadmePath, dryRunFlag] = process.argv.slice(2);
const dryRun = dryRunFlag === '1';
const home = homedir();

function redact(value) {
  return String(value ?? '')
    .replaceAll(home, '~')
    .replace(/\b(sk-[A-Za-z0-9_-]{12,}|gh[pousr]_[A-Za-z0-9_]{16,}|AIza[0-9A-Za-z_-]{20,}|xox[baprs]-[0-9A-Za-z-]{10,}|AKIA[0-9A-Z]{16})\b/g, '[REDACTED_TOKEN]')
    .replace(/\bBearer\s+[A-Za-z0-9._~+/=-]{16,}\b/gi, 'Bearer [REDACTED]')
    .replace(/\beyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\b/g, '[REDACTED_JWT]')
    .replace(/((?:api[_-]?key|secret|password|token|passwd)\s*[:=]\s*['"]?)[^\s'",;]{6,}/gi, '$1[REDACTED]');
}

function normalizeProject(obj) {
  const proj = typeof obj.project === 'string' ? obj.project : '';
  // Repair legacy hex chat-scratch UUIDs using cwd basename when available.
  if (!proj || /^[0-9a-f]{32}$/i.test(proj)) {
    const cwd = typeof obj.cwd === 'string' ? obj.cwd.replace(/\/+$/, '') : '';
    const base = cwd.split('/').filter(Boolean).pop();
    if (base && !/^[0-9a-f]{32}$/i.test(base)) return base;
  }
  return proj || 'unknown';
}

const existingLines = existsSync(outLogPath)
  ? readFileSync(outLogPath, 'utf8').split('\n').filter(Boolean)
  : [];
const incomingLines = readFileSync(inboxPath, 'utf8').split('\n').filter(Boolean);

const seen = new Set();
const records = [];
for (const line of [...existingLines, ...incomingLines]) {
  try {
    const obj = JSON.parse(line);
    const sanitized = {
      ts: typeof obj.ts === 'string' ? obj.ts : new Date().toISOString(),
      conversationId: typeof obj.conversationId === 'string' ? obj.conversationId : '',
      project: normalizeProject(obj),
      cwd: redact(obj.cwd),
      turnKind: typeof obj.turnKind === 'string' ? obj.turnKind : 'task_prompt',
      signals: Array.isArray(obj.signals) ? obj.signals : [],
      text: redact(obj.text),
    };
    const key = `${sanitized.ts}|${sanitized.conversationId}|${sanitized.text}`;
    if (!seen.has(key)) {
      seen.add(key);
      records.push(sanitized);
    }
  } catch {
    // skip malformed line
  }
}

records.sort((a, b) => a.ts.localeCompare(b.ts));

const byProject = new Map();
const bySignal = new Map();
for (const r of records) {
  byProject.set(r.project, (byProject.get(r.project) || 0) + 1);
  if (r.signals.length === 0) {
    bySignal.set('(none)', (bySignal.get('(none)') || 0) + 1);
  } else {
    for (const s of r.signals) {
      bySignal.set(s, (bySignal.get(s) || 0) + 1);
    }
  }
}

const sortedProjects = [...byProject.entries()].sort((a, b) => b[1] - a[1] || a[0].localeCompare(b[0]));
const sortedSignals = [...bySignal.entries()].sort((a, b) => b[1] - a[1] || a[0].localeCompare(b[0]));
const latestTs = records.length > 0 ? records[records.length - 1].ts : 'N/A';

const readme = [
  '# my-ai-logs (Private Cross-Project Prompt Archive)',
  '',
  '> 비공개(`PRIVATE`) 전 프로젝트 AI 프롬프트·신호 누적 아카이브임 (시크릿·JWT·로컬 홈 경로 마스킹 적용).',
  '',
  '## 1. 요약',
  `- **총 기록 수**: \`${records.length}\`건`,
  `- **프로젝트 수**: \`${sortedProjects.length}\`개`,
  `- **최근 기록 시각 (UTC)**: \`${latestTs}\``,
  '- **원본 로그**: [`logs/prompts.jsonl`](./logs/prompts.jsonl)',
  '',
  '## 2. 수집 파이프라인',
  '```mermaid',
  'flowchart LR',
  '    H["PreInvocation Hook\\ncapture-pattern.mjs"] --> I["~/.gemini/config/patterns/inbox.jsonl"]',
  '    I --> S["sync-my-ai-logs.sh\\n(PRIVATE 가드 · 마스킹 · 중복제거)"]',
  '    S --> L["logs/prompts.jsonl\\n+ README.md 인덱스"]',
  '```',
  '',
  '## 3. 프로젝트별 분포',
  '| 프로젝트 | 프롬프트 수 | 비중 |',
  '| :--- | ---: | ---: |',
  ...sortedProjects.map(([p, c]) => `| \`${p}\` | ${c} | ${((c / Math.max(records.length, 1)) * 100).toFixed(1)}% |`),
  '',
  '## 4. 신호(Signal)별 분포',
  '| 신호 | 감지 건수 |',
  '| :--- | ---: |',
  ...sortedSignals.map(([s, c]) => `| \`${s}\` | ${c} |`),
  '',
].join('\n');

if (dryRun) {
  console.log(`[dry-run] records=${records.length} projects=${sortedProjects.length} latest=${latestTs}`);
  process.exit(0);
}

mkdirSync(dirname(outLogPath), { recursive: true });
writeFileSync(outLogPath, `${records.map((r) => JSON.stringify(r)).join('\n')}\n`, 'utf8');
writeFileSync(outReadmePath, readme, 'utf8');
console.log(`[sync] records=${records.length} projects=${sortedProjects.length}`);
NODE

if [[ "$DRY_RUN" -eq 1 ]]; then
  exit 0
fi

if [[ "$DO_COMMIT" -eq 1 ]]; then
  # Ensure default branch is named main on an empty initial repo.
  CURRENT_BRANCH="$(git -C "$REPO_DIR" symbolic-ref --short HEAD 2>/dev/null || echo "")"
  if [[ "$CURRENT_BRANCH" != "main" ]]; then
    git -C "$REPO_DIR" checkout -B main >/dev/null 2>&1 || true
  fi
  git -C "$REPO_DIR" add logs/prompts.jsonl README.md
  if git -C "$REPO_DIR" diff --cached --quiet; then
    echo "[git] no changes to commit"
  else
    COUNT="$(wc -l < "$OUT_LOG" | tr -d ' ')"
    git -C "$REPO_DIR" commit -m "chore(logs): sync prompt archive ($COUNT records)"
    echo "[git] committed locally"
  fi
  if [[ "$DO_PUSH" -eq 1 ]]; then
    if git -C "$REPO_DIR" ls-remote --exit-code --heads origin main >/dev/null 2>&1; then
      git -C "$REPO_DIR" pull --rebase --autostash origin main >/dev/null 2>&1 || true
    fi
    git -C "$REPO_DIR" push -u origin main
    echo "[git] pushed to private origin/main"
  fi
fi
