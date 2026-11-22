#!/usr/bin/env python3
"""Proves gate8.py can fail: copies supabase/ to a temp dir, applies one violation at a time, expects a non-zero exit.
Usage: python scripts/ci/gate8_selftest.py   (run from the repo root). Exit 0 only if the clean copy passes and every mutation fails."""
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile

REPO = pathlib.Path(__file__).resolve().parents[2]
GATE = REPO / 'scripts' / 'ci' / 'gate8.py'


def run(root):
    p = subprocess.run([sys.executable, '-I', str(GATE), str(root)], capture_output=True, text=True)
    return p.returncode, (p.stderr or p.stdout).strip()


def sub(rel, pattern, repl, count=1):
    def f(root):
        p = root / rel
        t = p.read_text(encoding='utf-8')
        n, k = re.subn(pattern, repl, t, count=count, flags=re.S)
        assert k, f'mutation pattern not found in {rel}: {pattern}'
        p.write_text(n, encoding='utf-8')
    return f


def append(rel, text):
    def f(root):
        p = root / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        with open(p, 'a', encoding='utf-8') as fh:
            fh.write(text)
    return f


CFG = 'supabase/config.toml'
MUTATIONS = {
    'test_otp in committed config': append(CFG, '\n[auth.sms.test_otp]\n919999900001 = "123456"\n'),
    'test_otp in a [remotes.*] override': append(CFG, '\n[remotes.staging.auth.sms.test_otp]\n919999900001 = "123456"\n'),
    '[db.seed] enabled': sub(CFG, r'(\[db\.seed\].*?enabled = )false', r'\1true'),
    '[db.seed] sql_paths set': sub(CFG, r'(\[db\.seed\][^\n]*\n)', r'\1sql_paths = ["./seed.sql"]\n'),
    'supabase/seed.sql exists': append('supabase/seed.sql', 'select 1;\n'),
    '[api] schemas widened': sub(CFG, r'schemas = \["public"\]', 'schemas = ["public", "app_private"]'),
    '[api] schemas missing': sub(CFG, r'(\[api\].*?)schemas = \["public"\]\n', r'\1'),
    'email signup enabled': sub(CFG, r'(\[auth\.email\].*?\nenable_signup = )false', r'\1true'),
    'email signup key removed': sub(CFG, r'(\[auth\.email\].*?\n)enable_signup = false\n', r'\1'),
    'remote override enables seed': append(CFG, '\n[remotes.staging.db.seed]\nenabled = true\n'),
    'test_otp in a toml outside supabase/local': append('supabase/other.toml', '[auth.sms.test_otp]\n1 = "2"\n'),
    'test_otp text in a migration': append('supabase/migrations/99990101000000_x.sql', '-- test_otp\nselect 1;\n'),
    "'env':'local' in a migration": append('supabase/migrations/99990101000001_x.sql', "select '{\"env\": \"local\"}'::jsonb;\n"),
    'config.toml unparsable': append(CFG, '\n[[[broken\n'),
}


def main():
    fails = 0
    with tempfile.TemporaryDirectory() as td:
        base = pathlib.Path(td)

        def fresh(name):
            dst = base / name
            shutil.copytree(REPO / 'supabase', dst / 'supabase',
                            ignore=shutil.ignore_patterns('.temp', '.branches', 'tests', 'migrations'))
            (dst / 'supabase' / 'migrations').mkdir()
            return dst

        code, out = run(fresh('clean'))
        print(f'{"PASS" if code == 0 else "FAIL"}  clean copy -> exit {code} {out}')
        fails += code != 0
        for i, (name, mut) in enumerate(MUTATIONS.items()):
            root = fresh(f'm{i}')
            mut(root)
            code, out = run(root)
            good = code != 0
            fails += not good
            print(f'{"PASS" if good else "FAIL"}  {name:46s} -> exit {code}  {out[:110]}')
        # missing config
        root = fresh('nocfg')
        (root / CFG).unlink()
        code, out = run(root)
        print(f'{"PASS" if code != 0 else "FAIL"}  {"config.toml missing":46s} -> exit {code}  {out[:110]}')
        fails += code == 0
    print('SELFTEST OK' if not fails else f'SELFTEST FAILED ({fails})')
    return 1 if fails else 0


if __name__ == '__main__':
    sys.exit(main())
