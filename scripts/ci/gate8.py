#!/usr/bin/env python3
"""CI gate 8, file half (ARCHITECTURE 8.6). Parses the committed Supabase config; never greps text for config keys.

Usage: python scripts/ci/gate8.py [repo_root]      (default: current directory)
Exit 0 = green, 1 = violations (printed), 2 = could not run (missing/invalid config).
Checks: no test_otp outside supabase/local, [db.seed] disabled with no sql_paths, no supabase/seed.sql,
[api] schemas exactly ["public"], email signup disabled, local-only content only under supabase/local/.
The same config rules are applied to every [remotes.<name>] override.
"""
import pathlib
import sys
import tomllib


def check_section(cfg, label, bad):
    seed = cfg.get('db', {}).get('seed', {})
    if seed.get('enabled') or seed.get('sql_paths'):
        bad.append(f'{label}[db.seed] is enabled or has sql_paths')
    if 'api' in cfg and cfg['api'].get('schemas') != ['public']:
        bad.append(f'{label}[api] schemas must be exactly ["public"]')
    if 'auth' in cfg and 'email' in cfg['auth'] and cfg['auth']['email'].get('enable_signup', True):
        bad.append(f'{label}[auth.email] enable_signup must be false')


def walk(d, path, bad):  # covers [auth.sms.test_otp] and every [remotes.<name>.auth.sms.test_otp]
    for k, v in d.items():
        here = f'{path}.{k}' if path else k
        if k == 'test_otp' and v:
            bad.append(f'{here} is not empty')
        if isinstance(v, dict):
            walk(v, here, bad)


def main(argv):
    root = pathlib.Path(argv[1] if len(argv) > 1 else '.').resolve()
    cfg_path = root / 'supabase' / 'config.toml'
    try:
        cfg = tomllib.loads(cfg_path.read_text(encoding='utf-8'))
    except (OSError, tomllib.TOMLDecodeError) as e:
        print(f'GATE 8 ERROR: cannot read {cfg_path}: {e}', file=sys.stderr)
        return 2
    bad = []
    walk(cfg, '', bad)
    check_section(cfg, '', bad)
    if 'api' not in cfg:
        bad.append('[api] schemas missing (must be exactly ["public"])')
    if 'enable_signup' not in cfg.get('auth', {}).get('email', {}):
        bad.append('[auth.email] enable_signup must be set explicitly to false')
    for name, rem in cfg.get('remotes', {}).items():
        check_section(rem, f'remotes.{name}.', bad)
    if (root / 'supabase' / 'seed.sql').exists():
        bad.append('supabase/seed.sql exists (the CLI default seed path)')
    for f in sorted((root / 'supabase').rglob('*')):  # local-only content may exist only under supabase/local/
        rel = f.relative_to(root / 'supabase')
        if f.is_file() and 'local' not in rel.parts and f.suffix in ('.toml', '.sql') and rel.as_posix() != 'config.toml':
            t = f.read_text(encoding='utf-8', errors='ignore')
            c = t.replace(' ', '')
            if "'env':'local'" in c or '"env":"local"' in c:
                bad.append(f'{rel.as_posix()} contains local-only content (env local)')
            if f.suffix == '.toml':  # parsed: a commented-out [auth.sms.test_otp] in the CLI template is fine
                try:
                    walk(tomllib.loads(t), rel.as_posix(), bad)
                except tomllib.TOMLDecodeError as e:
                    bad.append(f'{rel.as_posix()} is not valid TOML: {e}')
            elif 'test_otp' in t:
                bad.append(f'{rel.as_posix()} contains local-only content (test_otp)')
    if bad:
        print('GATE 8 FAILED: ' + '; '.join(bad), file=sys.stderr)
        return 1
    print('GATE 8 OK')
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv))
