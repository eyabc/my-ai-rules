#!/usr/bin/env bash
# Sync safe global AI rules, owned skills, patterns, and helper scripts
# to the PUBLIC eyabc/my-ai-rules repository.
#
# Safety invariants (Option B):
# - NEVER syncs raw prompt logs (inbox.jsonl / logs/prompts.jsonl).
# - Preserves existing .cursor/rules/, .gitignore, and scripts/setup-user-rules.sh.
# - Sanitizes personal home paths ($HOME -> ~) and optional local-only redaction map
#   (~/.gemini/config/patterns/public-redact.json).
# - Runs a strict pre-commit privacy audit (blocks on secrets, /Users/<name>/, private terms).
# - Never pushes unless --push is explicitly passed; never force-pushes.

set -euo pipefail

REPO_SLUG="${MY_AI_RULES_SLUG:-eyabc/my-ai-rules}"
REPO_DIR="${MY_AI_RULES_REPO:-$HOME/IdeaProjects/my-ai-rules}"
GEMINI_DIR="$HOME/.gemini/config"
SKILLS_DIR="$HOME/.agents/skills"
REDACT_MAP="$GEMINI_DIR/patterns/public-redact.json"
OWNED_SKILLS=(perf-fix-cycle project-local-init pattern-harvester work-impact-logger)

DRY_RUN=0
DO_COMMIT=0
DO_PUSH=0

usage() {
  cat <<'EOF'
Usage: sync-my-ai-rules.sh [--dry-run] [--commit] [--push]
  --dry-run   Print planned actions without writing or running git commit/push
  --commit    Commit staged changes to local my-ai-rules repo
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

if [[ ! -d "$REPO_DIR/.git" ]]; then
  echo "error: local clone not found at $REPO_DIR" >&2
  exit 1
fi

VISIBILITY="$(gh repo view "$REPO_SLUG" --json visibility --jq '.visibility' 2>/dev/null || echo "UNKNOWN")"
echo "[check] repo=$REPO_SLUG visibility=$VISIBILITY local=$REPO_DIR dry_run=$DRY_RUN"

SYNCED_FILES=()

copy_sanitized() {
  local src="$1"
  local rel="$2"
  local dst="$REPO_DIR/$rel"
  if [[ ! -f "$src" ]]; then
    echo "  [skip] missing: $src"
    return
  fi
  SYNCED_FILES+=("$rel")
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "  [dry-run] sanitize + copy $src -> $dst"
    return
  fi
  mkdir -p "$(dirname "$dst")"
  node --input-type=module - "$src" "$dst" "$REDACT_MAP" <<'NODE'
import { readFileSync, writeFileSync, chmodSync, statSync, existsSync } from 'node:fs';
import { homedir } from 'node:os';

const [src, dst, redactMapPath] = process.argv.slice(2);
const home = homedir();
let content = readFileSync(src, 'utf8');

// Sanitize personal home paths for public repository.
content = content
  .replaceAll(`file://${home}/`, '~/')
  .replaceAll(`${home}/`, '~/')
  .replaceAll(home, '~');

// Apply optional local-only term redaction map (never committed to public repo).
if (existsSync(redactMapPath)) {
  const cfg = JSON.parse(readFileSync(redactMapPath, 'utf8'));
  for (const rule of cfg.replacements || []) {
    if (rule.from && typeof rule.to === 'string') {
      content = content.replaceAll(rule.from, rule.to);
    }
  }
}

writeFileSync(dst, content, 'utf8');
const mode = statSync(src).mode & 0o777;
chmodSync(dst, mode);
NODE
  echo "  [sync] $rel"
}

echo "[plan] syncing safe global rules, owned skills, patterns, scripts..."
copy_sanitized "$GEMINI_DIR/GEMINI.md" "rules/GEMINI.md"
copy_sanitized "$GEMINI_DIR/patterns/developer-profile.md" "patterns/developer-profile.md"
copy_sanitized "$GEMINI_DIR/patterns/patterns.md" "patterns/patterns.md"
copy_sanitized "$GEMINI_DIR/scripts/capture-pattern.mjs" "scripts/capture-pattern.mjs"
copy_sanitized "$GEMINI_DIR/scripts/sync-my-ai-rules.sh" "scripts/sync-my-ai-rules.sh"
copy_sanitized "$GEMINI_DIR/scripts/sync-my-ai-logs.sh" "scripts/sync-my-ai-logs.sh"

for skill in "${OWNED_SKILLS[@]}"; do
  copy_sanitized "$SKILLS_DIR/$skill/SKILL.md" "skills/$skill/SKILL.md"
done

if [[ "$DRY_RUN" -eq 1 ]]; then
  echo "[done] dry-run complete (${#SYNCED_FILES[@]} files planned, no repo files modified)"
  exit 0
fi

# Privacy & secret audit across all synced files before staging/committing.
echo "[audit] scanning synced files for personal paths, secrets, and raw logs..."
if [[ -e "$REPO_DIR/logs" || -e "$REPO_DIR/patterns/inbox.jsonl" || -e "$REPO_DIR/patterns/public-redact.json" ]]; then
  echo "BLOCKED: sensitive local file detected inside public repo $REPO_DIR" >&2
  exit 3
fi

node --input-type=module - "$REPO_DIR" "$REDACT_MAP" "${SYNCED_FILES[@]}" <<'NODE'
import { readFileSync, existsSync } from 'node:fs';
import { join } from 'node:path';

const [repoDir, redactMapPath, ...relFiles] = process.argv.slice(2);
const checks = [
  { name: 'personal_mac_path', re: /\/Users\/(?!\.\.\.)[A-Za-z0-9._-]+\// },
  { name: 'secret_token', re: /\b(sk-[A-Za-z0-9_-]{12,}|gh[pousr]_[A-Za-z0-9_]{16,}|AIza[0-9A-Za-z_-]{20,}|xox[baprs]-[0-9A-Za-z-]{10,}|AKIA[0-9A-Z]{16})\b/ },
  { name: 'jwt_token', re: /\beyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\b/ },
];

if (existsSync(redactMapPath)) {
  const cfg = JSON.parse(readFileSync(redactMapPath, 'utf8'));
  for (const rule of cfg.replacements || []) {
    if (rule.from) {
      const escaped = rule.from.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
      checks.push({ name: `private_term:${rule.from}`, re: new RegExp(escaped, 'i') });
    }
  }
}

const violations = [];
for (const rel of relFiles) {
  const isScript = rel.startsWith('scripts/');
  const lines = readFileSync(join(repoDir, rel), 'utf8').split('\n');
  lines.forEach((line, idx) => {
    for (const c of checks) {
      if (isScript && c.name === 'personal_mac_path' && /re:|checks/.test(line)) continue;
      if (c.re.test(line)) {
        violations.push(`${rel}:${idx + 1} [${c.name}]`);
      }
    }
  });
}

if (violations.length > 0) {
  console.error('BLOCKED: privacy/secret audit failed:');
  for (const v of violations) console.error(`  - ${v}`);
  process.exit(3);
}
console.log(`[audit] PASS (${relFiles.length} files clean)`);
NODE

if [[ "$DO_COMMIT" -eq 1 ]]; then
  git -C "$REPO_DIR" add -- "${SYNCED_FILES[@]}"
  if git -C "$REPO_DIR" diff --cached --quiet; then
    echo "[git] no changes to commit"
  else
    git -C "$REPO_DIR" commit -m "chore(sync): update global rules, skills, patterns, and scripts"
    echo "[git] committed locally"
  fi
  if [[ "$DO_PUSH" -eq 1 ]]; then
    git -C "$REPO_DIR" push origin HEAD
    echo "[git] pushed to origin"
  fi
fi
