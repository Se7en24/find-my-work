#!/usr/bin/env python3
"""Proves forbid_hosted_commands.py can fail: plants each forbidden command in a temp tree and expects exit 1."""
import pathlib
import subprocess
import sys
import tempfile

TOOL = pathlib.Path(__file__).resolve().parent / 'forbid_hosted_commands.py'
CASES = [
    ('.github/workflows/x.yml', '      - run: npx supabase db push'),
    ('.github/workflows/x.yml', '      - run: supabase config push --project-ref abc'),
    ('.github/workflows/x.yml', '      - run: npx supabase link --project-ref abc'),
    ('scripts/a.sh', 'npx supabase db reset --linked'),
    ('scripts/a.ps1', 'npx supabase db reset --db-url $env:URL'),
    ('scripts/b.sh', 'supabase db diff --linked'),
    ('scripts/c.ps1', 'supabase.cmd db push'),
    ('package.json', '{"scripts":{"deploy":"supabase db push"}}'),
    ('.github/workflows/y.yml', '      - uses: actions/checkout@v4'),
    ('scripts/d.sh', 'npx supabase functions deploy push-kick'),
]
OK_CASES = [('scripts/ok.sh', 'npx supabase db reset --local\nnpx supabase test db\nnpx supabase start')]


def run(files):
    with tempfile.TemporaryDirectory() as td:
        for rel, text in files:
            p = pathlib.Path(td, rel)
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_text(text + '\n', encoding='utf-8')
        return subprocess.run([sys.executable, '-I', str(TOOL), td], capture_output=True, text=True).returncode


bad = 0
for rel, text in CASES:
    code = run([(rel, text)])
    print('PASS' if code == 1 else 'FAIL', f'{text.strip()[:60]:62s} -> exit {code}')
    bad += code != 1
code = run(OK_CASES)
print('PASS' if code == 0 else 'FAIL', f'{"allowed local commands":62s} -> exit {code}')
bad += code != 0
print('SELFTEST OK' if not bad else f'SELFTEST FAILED ({bad})')
sys.exit(1 if bad else 0)
