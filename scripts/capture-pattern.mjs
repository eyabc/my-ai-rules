#!/usr/bin/env node
/**
 * PreInvocation hook: silently captures user prompt metadata & follow-up/mindset
 * signals across all projects into ~/.gemini/config/patterns/inbox.jsonl.
 *
 * Contract:
 * - Runs only when invocationNum === 0 (once per user turn).
 * - Always fails open (exit 0) and emits valid PreInvocationHookResult JSON.
 * - Redacts secrets/tokens before persisting anything to disk.
 */
import { appendFileSync, existsSync, mkdirSync, statSync, writeFileSync } from 'node:fs';
import { basename, join } from 'node:path';
import { homedir } from 'node:os';
import { spawn } from 'node:child_process';

const PATTERNS_DIR = join(homedir(), '.gemini', 'config', 'patterns');
const INBOX_PATH = join(PATTERNS_DIR, 'inbox.jsonl');
const SYNC_SCRIPT = join(homedir(), '.gemini', 'config', 'scripts', 'sync-my-ai-logs.sh');
const LAST_SYNC_MARKER = join(PATTERNS_DIR, '.last-logs-sync');
const SYNC_COOLDOWN_MS = 60_000;
const MAX_TEXT_LEN = 600;

const SIGNAL_RULES = [
  { id: 'local_verify', re: /로컬|직접\s*실행|띄워|실제로|적용되었|확인|재현|테스트|verify|repro|run locally/i },
  { id: 'global_assetize', re: /전역|스킬|루틴|반복|패턴|학습|자동화|프롬프트|skill|routine|global|harness/i },
  { id: 'process_cycle', re: /이슈|브랜치|PR|사이클|루브릭|커밋|issue|rubric|cycle/i },
  { id: 'root_cause', re: /원인|왜\s|근본|추적|분석|root cause|why/i },
  { id: 'correction', re: /아니|다시|빠졌|왜\s*안|그게\s*아니라|말고|놓쳤|instead|missing|forgot/i },
  { id: 'architecture', re: /구조|설계|어떻게\s*하면|아키텍처|최적화|design|architect|refactor/i },
];

function redactSecrets(text) {
  return text
    .replace(/\b(sk-[A-Za-z0-9_-]{12,}|gh[pousr]_[A-Za-z0-9_]{16,}|AIza[0-9A-Za-z_-]{20,}|xox[baprs]-[0-9A-Za-z-]{10,})\b/g, '[REDACTED_TOKEN]')
    .replace(/\bBearer\s+[A-Za-z0-9._~+/=-]{16,}\b/gi, 'Bearer [REDACTED]')
    .replace(/\beyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\b/g, '[REDACTED_JWT]')
    .replace(/((?:api[_-]?key|secret|password|token|passwd)\s*[:=]\s*['"]?)[^\s'",;]{6,}/gi, '$1[REDACTED]');
}

function readStdin() {
  return new Promise((resolve) => {
    let data = '';
    process.stdin.setEncoding('utf8');
    process.stdin.on('data', (chunk) => { data += chunk; });
    process.stdin.on('end', () => resolve(data));
    process.stdin.on('error', () => resolve(''));
  });
}

async function main() {
  try {
    const raw = await readStdin();
    if (!raw.trim()) {
      process.stdout.write('{"injectSteps":[],"terminationBehavior":""}\n');
      return;
    }
    const payload = JSON.parse(raw);
    if (payload.invocationNum !== 0) {
      process.stdout.write('{"injectSteps":[],"terminationBehavior":""}\n');
      return;
    }

    const input = typeof payload.lastUserInput === 'string' ? payload.lastUserInput.trim() : '';
    if (!input || input.startsWith('<SYSTEM_MESSAGE>')) {
      process.stdout.write('{"injectSteps":[],"terminationBehavior":""}\n');
      return;
    }

    const cleaned = redactSecrets(input).replace(/\s+/g, ' ').slice(0, MAX_TEXT_LEN);
    const signals = SIGNAL_RULES.filter((r) => r.re.test(cleaned)).map((r) => r.id);
    const cwd = typeof payload.cwd === 'string' ? payload.cwd : '';
    const realWorkspaces = Array.isArray(payload.workspacePaths)
      ? payload.workspacePaths.filter((p) => typeof p === 'string' && !p.includes('/chat-scratch/'))
      : [];
    const workspace = realWorkspaces.length > 0
      ? realWorkspaces[realWorkspaces.length - 1]
      : (cwd && !cwd.includes('/chat-scratch/') ? cwd : '');
    const project = workspace ? basename(workspace) : 'unknown';

    const record = {
      ts: new Date().toISOString(),
      conversationId: typeof payload.conversationId === 'string' ? payload.conversationId : '',
      project,
      cwd: cwd.replace(homedir(), '~'),
      turnKind: signals.includes('correction') || signals.includes('global_assetize') || signals.includes('local_verify')
        ? 'followup_or_preference'
        : 'task_prompt',
      signals,
      text: cleaned,
    };

    mkdirSync(PATTERNS_DIR, { recursive: true });
    appendFileSync(INBOX_PATH, `${JSON.stringify(record)}\n`, { mode: 0o600 });
    maybeTriggerBackgroundLogSync();
  } catch {
    // Always fail open so user turns are never blocked.
  }
  process.stdout.write('{"injectSteps":[],"terminationBehavior":""}\n');
}

function maybeTriggerBackgroundLogSync() {
  if (process.env.CAPTURE_PATTERN_NO_SYNC === '1') return;
  if (!existsSync(SYNC_SCRIPT)) return;
  try {
    const now = Date.now();
    if (existsSync(LAST_SYNC_MARKER)) {
      const elapsed = now - statSync(LAST_SYNC_MARKER).mtimeMs;
      if (elapsed < SYNC_COOLDOWN_MS) return;
    }
    writeFileSync(LAST_SYNC_MARKER, `${now}\n`, { mode: 0o600 });
    const child = spawn('/bin/bash', [SYNC_SCRIPT, '--commit', '--push'], {
      detached: true,
      stdio: 'ignore',
      env: process.env,
    });
    child.unref();
  } catch {
    // Non-blocking and fail-open by contract.
  }
}

main();
