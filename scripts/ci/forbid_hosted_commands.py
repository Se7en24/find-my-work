#!/usr/bin/env python3
"""Fails the build if any workflow or script invokes a hosted-project Supabase command (ARCHITECTURE 8.6).

Forbidden: `supabase config push`, `supabase db push`, `supabase link`, any `db ... --linked`, `db reset --db-url`,
`functions deploy`, `secrets set`, `branches create` (also via `npx supabase`). The allow-list is intentionally EMPTY:
add an entry to ALLOW (file, exact stripped line) only in the same PR that introduces a named staging deployment.
Scans .github/, scripts/ and package.json (this file and its selftest hold the strings as data and are skipped).
Usage: python scripts/ci/forbid_hosted_commands.py [repo_root]. Exit 0 = clean, 1 = violations.
"""
import pathlib
import re
import sys

ALLOW: set[tuple[str, str]] = set()   # (posix path relative to root, stripped line). Empty on purpose.

SB = r'supabase(?:\.cmd|\.ps1|\.exe)?'
PATTERNS = [
    (re.compile(rf'\b{SB}\s+(?:--?\S+\s+)*config\s+push\b', re.I), 'supabase config push'),
    (re.compile(rf'\b{SB}\s+(?:--?\S+\s+)*db\s+push\b', re.I), 'supabase db push'),
    (re.compile(rf'\b{SB}\s+(?:--?\S+\s+)*link\b', re.I), 'supabase link'),
    (re.compile(rf'\b{SB}\s+(?:--?\S+\s+)*db\s+.*--linked\b', re.I), 'supabase db ... --linked'),
    (re.compile(rf'\b{SB}\s+.*\bdb\s+reset\b.*--db-url\b', re.I), 'supabase db reset --db-url'),
    (re.compile(rf'\b{SB}\s+(?:--?\S+\s+)*(?:functions\s+deploy|secrets\s+set|branches\s+create)\b', re.I), 'supabase hosted deploy command'),
]
SCAN_DIRS = ['.github', 'scripts']
SCAN_SUFFIXES = {'.yml', '.yaml', '.sh', '.ps1', '.py', '.js', '.cjs', '.mjs', '.json', '.bat', '.cmd'}
SKIP = {'scripts/ci/forbid_hosted_commands.py', 'scripts/ci/forbid_selftest.py'}


def scan(root: pathlib.Path):
    hits = []
    files = [root / 'package.json']
    for d in SCAN_DIRS:
        base = root / d
        if base.exists():
            files += [p for p in base.rglob('*') if p.is_file() and p.suffix.lower() in SCAN_SUFFIXES]
    for f in files:
        if not f.is_file():
            continue
        rel = f.relative_to(root).as_posix()
        if rel in SKIP:
            continue
        for n, line in enumerate(f.read_text(encoding='utf-8', errors='ignore').splitlines(), 1):
            s = line.strip()
            for rx, label in PATTERNS:   # comments are scanned too: reword them rather than allow-list them
                if rx.search(s) and (rel, s) not in ALLOW:
                    hits.append(f'{rel}:{n}: {label}: {s[:120]}')
    wf = root / '.github'
    if wf.exists():   # every third-party action must be pinned to a full 40-hex commit SHA
        for f in wf.rglob('*.y*ml'):
            for n, line in enumerate(f.read_text(encoding='utf-8').splitlines(), 1):
                m = re.match(r'\s*-?\s*uses:\s*([^\s#]+)', line)
                if m and not m.group(1).startswith('./') and not re.fullmatch(r'[\w.-]+/[\w./-]+@[0-9a-f]{40}', m.group(1)):
                    hits.append(f'{f.relative_to(root).as_posix()}:{n}: action not pinned to a full commit SHA: {m.group(1)}')
    return hits


def main(argv):
    root = pathlib.Path(argv[1] if len(argv) > 1 else '.').resolve()
    hits = scan(root)
    if hits:
        print('FORBIDDEN HOSTED SUPABASE COMMANDS FOUND:', file=sys.stderr)
        for h in hits:
            print('  ' + h, file=sys.stderr)
        return 1
    print('forbid_hosted_commands: clean')
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv))
