#!/usr/bin/env python3
"""Carry the executable syscall choices through the checked startup plans."""
from pathlib import Path
import json
import re
import sys

here = Path(__file__).resolve().parent
early = Path(sys.argv[1]).resolve() if len(sys.argv) == 2 else here.parent / 'zip-process-early-prefix-check'
runner = here.parent / 'zip-deterministic-startup-check'
for module in (early / 'src').glob('*.antt'):
    if module.stem == 'Lib':
        continue
    source = module.read_text().replace('ZipGraceEarlyPrefix.', 'ZipGraceRunnerPrefix.')
    source = source.replace('from ZipGraceProcessStartup use StartupSvc',
                            'from ZipGraceDeterministicStartup use RunnerSvc')
    source = source.replace('StartupSvc', 'RunnerSvc')
    if module.stem == 'Startup':
        source = source.replace('RunnerSvc, plain_prlimit',
            'RunnerSvc, runner_prlimit\nfrom ZipGraceProcessStartup use plain_prlimit')
        answer = (
            '    let supplied = prlimit s.os.stackSoft s.os.stackHard a.0 a.1 (rw a.2 refl)\n'
            '        a.3 not_zero (inl (a.2, refl, refl)) (query_writable l ok) in\n'
            '    (raw, (supplied, inl (plain_prlimit a.0)), refl)'
        )
        if source.count(answer) != 1:
            raise ValueError('expected one checked first-limit answer')
        source = source.replace(
            answer,
            '    let chosen = runner_prlimit s a.0 a.1 a.2 a.3 not_zero (query_writable l ok) in\n'
            '    (raw, inl (plain_prlimit a.0, chosen), refl)',
        )
    if module.stem == 'MainLimit':
        source = source.replace('RunnerSvc, plain_prlimit, plain_sysinfo',
            'RunnerSvc, runner_prlimit, runner_sysinfo\nfrom ZipGraceProcessStartup use plain_prlimit, plain_sysinfo\n'
            'from AArch64.Linux.Run use info')
        source = source.replace(
            '(prlimit s.os.stackSoft s.os.stackHard number pid (rw resource refl) new old\n'
            '        (inl (resource, refl, refl)) writable, inl (plain_prlimit number))',
            '(inl (plain_prlimit number, runner_prlimit s number pid resource new old writable))'
        )
        source = source.replace(
            'pub sysinfo_reply : (s : LinuxState) (bytes : List (Bits 8)) → List.length bytes ≡ sysinfo_size',
            'pub sysinfo_reply : (s : LinuxState) → List.length info ≡ sysinfo_size'
        ).replace('Steps RunnerSvc s (write_answer s (x s 0) bytes)', 'Steps RunnerSvc s (write_answer s (x s 0) info)')
        source = source.replace(
            'sysinfo_reply s bytes len running trap number writable =\n'
            '    trace_write_answer s (x s 0) bytes running trap (rw len writable) (sysinfo bytes number len writable, inl (plain_sysinfo number))',
            'sysinfo_reply s len running trap number writable =\n'
            '    trace_write_answer s (x s 0) info running trap (rw len writable)\n'
            '        (inl (plain_sysinfo number, runner_sysinfo s number writable))'
        )
        for start, finish in (
            ('pub through_memory_clamps', 'pub write_bytes_below'),
            ('pub after_sizing', '-- Symbolic startup writes'),
            ('pub launch_reaches_stack_loop', None),
        ):
            a = source.index(start)
            b = source.index(finish, a) if finish else len(source)
            block = source[a:b].replace('(bytes : List (Bits 8)) → ', '')
            block = re.sub(r'\bbytes\b', 'info', block)
            block = block.replace('fit info length', 'fit length').replace('f q info length', 'f q length')
            block = block.replace('l ok info length', 'l ok length')
            block = block.replace('sysinfo_reply t info length', 'sysinfo_reply t length')
            block = block.replace('(fits_sysinfo l ok p f1) info length', '(fits_sysinfo l ok p f1) length')
            block = block.replace('q.2.query info length', 'q.2.query length')
            source = source[:a] + block + source[b:]
    (here / 'src' / module.name).write_text(source)
manifest = json.loads((runner / 'antt-project.json').read_text())
manifest['name'] = 'ZipGraceRunnerPrefix'
manifest['mounts']['ZipGraceDeterministicStartup'] = '../zip-deterministic-startup-check'
(here / 'antt-project.json').write_text(json.dumps(manifest, indent=2) + '\n')
