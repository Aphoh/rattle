#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Stage checked startup proofs with dispatcher evidence on their raw traces."""
from pathlib import Path
import re

here = Path(__file__).resolve().parent
base = here.parent
src = here / 'src'
src.mkdir(exist_ok=True)
projects = {
    'ZipGraceStart': ('Startup', 'startup'),
    'ZipGraceLimit': ('DefaultLimit', 'limit'),
    'ZipGraceFindTop': ('FindTop', 'findtop'),
    'ZipGraceArgs': ('Args', 'args'),
    'ZipGraceArgBounds': ('Bounds', 'argbounds'),
    'ZipGraceArgZero': ('ZeroArgs', 'argzero'),
    'ZipGraceArgStores': ('ArgStores', 'argstores'),
    'ZipGraceArgJoin': ('ArgJoin', 'argjoin'),
    'ZipGraceArgEnv': ('ArgEnv', 'argenv'),
    'ZipGraceArgTail': ('ArgTail', 'argtail'),
    'ZipGraceAuxv': ('Auxv', 'auxv'),
    'ZipGraceTls': ('Tls', 'tls'),
    'ZipGraceTlsConnect': ('TlsConnect', 'tls-connect'),
}
package = 'ZipGraceEarlyPrefix'


def text_for(slug):
    return (base / f'zip-{slug}-check' / 'src' / 'Lib.antt').read_text()


def bind_local_imports(source):
    for old, (module, _) in projects.items():
        source = re.sub(rf'\b{old}\b', f'{package}.{module}', source)
    return source


def annotate(source, constructors=''):
    lines = source.splitlines()
    for i, line in enumerate(lines):
        if line.startswith('from AArch64.Linux.Process use '):
            lines[i] = re.sub(r'LinuxSvc, ', '', line)
        else:
            lines[i] = re.sub(r'\bLinuxSvc\b', 'StartupSvc', line)
    after_header = next(i for i, line in enumerate(lines) if line.startswith('from '))
    lines.insert(after_header, 'from ZipGraceProcessStartup use StartupSvc' + constructors)
    return '\n'.join(lines) + '\n'


for _, (name, slug) in projects.items():
    source = bind_local_imports(text_for(slug))
    args = ''
    if name == 'Startup':
        args = ', plain_prlimit'
        source = source.replace('(raw, supplied, refl)', '(raw, (supplied, inl (plain_prlimit a.0)), refl)')
    (src / f'{name}.antt').write_text(annotate(source, args))

main = bind_local_imports(text_for('limit-main'))
main = main.replace("from ZipGraceEarlyPrefix.Startup use ", "from ZipGraceStart use ")
main = main[:main.index('pub probe_offset')]
main = main.replace('main_limit_plan_words, reaches_native_probe, relocated_clamp_words, post_tls_calls_limit_with',
                    'main_limit_plan_words, relocated_clamp_words, post_tls_bl_word')
for start, finish in [('pub record MainFrame', 'pub write_bytes_below'), ('pub record StackLoopReady', 'pub launch_reaches_stack_loop')]:
    a, b = main.index(start), main.index(finish)
    main = main[:a] + main[b:]
i = main.index('abbrev pub write_answer')
bl = text_for('probe-geometry')
bl = bl[bl.index('pub post_tls_calls_limit'):bl.index('abbrev pub runtime_probe')]
main = (
    main[:i]
    .replace('from AArch64.Decode use decode', 'from AArch64.Decode use decode\nfrom AArch64.Eval use execInstPure\nfrom ZipGraceMainLimit use MainFrame, StackLoopReady')
    .replace('use Steps, SvcRel, exec_svc', 'use Steps, SvcRel, exec, exec_svc')
    .replace('use system', 'use bl, system')
    + bl + main[i:]
)
main = main.replace('(prlimit s.os.stackSoft s.os.stackHard number pid (rw resource refl) new old\n        (inl (resource, refl, refl)) writable)',
                    '(prlimit s.os.stackSoft s.os.stackHard number pid (rw resource refl) new old\n        (inl (resource, refl, refl)) writable, inl (plain_prlimit number))')
main = main.replace('(sysinfo bytes number len writable)', '(sysinfo bytes number len writable, inl (plain_sysinfo number))')
(src / 'MainLimit.antt').write_text(annotate(main, ', plain_prlimit, plain_sysinfo'))

