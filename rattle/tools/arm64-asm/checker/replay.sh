#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
set -eu

ulimit -s "$(ulimit -Hs)"

fixture=table
caller=0
header=0
mixed=0
footer=0
thread=0
symbols=0
hit=0
consume=0
stream=0
end=0
iteration=0
terminal=0
short_run=0
dynamic=0
dynamic_root=0
if [ "${1:-}" = --fill-last-mixed-thread ]; then
    thread=1
    shift
    set -- --fill-last-mixed-footer "$@"
fi
if [ "${1:-}" = --fill-last-mixed-footer ]; then
    footer=1
    shift
    set -- --fill-last-mixed-header "$@"
fi
if [ "${1:-}" = --fill-last-mixed-header ]; then
    mixed=1
    shift
    set -- --fill-last-symbols-run "$@"
fi
case "${1:-}" in
    --fill-last|--fill-last-prefix)
        fixture=fill-last
        shift
        ;;
    --fill-last-symbols)
        fixture=fill-last
        symbols=1
        shift
        ;;
    --fill-last-symbols-caller)
        fixture=fill-last
        symbols=1
        caller=1
        shift
        ;;
    --fill-last-dynamic-symbols-root)
        fixture=fill-last
        symbols=1
        caller=1
        dynamic_root=1
        shift
        ;;
    --fill-last-symbols-hit|--fill-last-symbols-consume|--fill-last-symbols-stream|--fill-last-symbols-end|--fill-last-symbols-iteration|--fill-last-symbols-terminal|--fill-last-symbols-run)
        if [ "$1" != --fill-last-symbols-hit ]; then consume=1; fi
        if [ "$1" = --fill-last-symbols-stream ]; then stream=1; fi
        if [ "$1" = --fill-last-symbols-end ]; then stream=1; end=1; fi
        if [ "$1" = --fill-last-symbols-iteration ] || [ "$1" = --fill-last-symbols-terminal ]; then
            stream=1; end=1; iteration=1
        fi
        if [ "$1" = --fill-last-symbols-terminal ]; then terminal=1; fi
        if [ "$1" = --fill-last-symbols-run ]; then stream=1; end=1; iteration=1; terminal=1; short_run=1; fi
        fixture=fill-last
        symbols=1
        caller=1
        hit=1
        shift
        ;;
    --fill-last-dynamic-triples)
        fixture=fill-last
        dynamic=1
        shift
        ;;
    --fill-last-caller|--fill-last-header)
        if [ "$1" = --fill-last-header ]; then header=1; fi
        fixture=fill-last
        caller=1
        shift
        ;;
esac
if [ "$#" -ne 2 ]; then
    echo "usage: $0 [--fill-last | --fill-last-caller | --fill-last-header | --fill-last-mixed-header | --fill-last-mixed-footer | --fill-last-mixed-thread | --fill-last-symbols | --fill-last-symbols-caller | --fill-last-dynamic-symbols-root | --fill-last-symbols-hit | --fill-last-symbols-consume | --fill-last-symbols-stream | --fill-last-symbols-end | --fill-last-symbols-iteration | --fill-last-symbols-terminal | --fill-last-symbols-run | --fill-last-dynamic-triples] PREPARED_PR30_SOURCE ELF" >&2
    exit 2
fi

checker=$(CDPATH='' cd "$(dirname "$0")" && pwd)
baseline=$(realpath "$1")
elf=$(realpath "$2")
if [ ! -d "$baseline/zip-growth-copy/projects/check-bindings" ]; then
    echo "prepare the inputs with the fixed Grace replay before running this check" >&2
    exit 1
fi

work=$(mktemp -d "${CHECKER_TMPDIR:-$(dirname "$baseline")}/.rattle-checker.XXXXXX")
trap 'rm -rf "$work"' EXIT
cp "$elf" "$work/input.elf"
hash=$(sha256sum < "$work/input.elf")
hash=${hash%% *}
# An overlay must not modify the prepared main replay through hard links.
cp -a --reflink=auto "$baseline" "$work/source"
source_tree="$work/source"
ln -sfn "$source_tree" "$source_tree/zip-growth-copy/proof-base"
python3 -B - "$baseline" "$source_tree" <<'PYPROJECT'
from pathlib import Path
import re
import sys

baseline, source_tree = sys.argv[1:]
math = Path(source_tree) / "rattle/tools/arm64-asm/proofs/zip-checksum-math"
for project in math.glob("*/antt-project.json"):
    text = project.read_text(encoding="utf-8")
    replacement = project.with_suffix(".new")
    replacement.write_text(text.replace(baseline, source_tree), encoding="utf-8")
    replacement.replace(project)

# These main-proof modules expose the preservation facts used by the dynamic
# length reader. Keep them available under private names when introducing the
# optional checker's independently exported fill-last variants.
src = Path(source_tree) / "rattle/tools/arm64-asm/proofs/zip-checksum-block-check/src"
shared = ("FillLastBranch", "FillLastPacked", "FillLastPrefix", "FillLastTaken", "FillLastUpdate", "FillLastWord")
main_names = {name: "DynamicLength" + name for name in shared if (src / (name + ".antt")).exists()}
if main_names:
    module_ref = re.compile(r"\b(?:" + "|".join(main_names) + r")\b")
    for path in src.glob("*.antt"):
        original = path.read_text(encoding="utf-8")
        renamed = module_ref.sub(lambda match: main_names[match.group()], original)
        dest = path.with_stem(main_names.get(path.stem, path.stem))
        if renamed != original or dest != path:
            replacement = dest.with_suffix(".antt.new")
            replacement.write_text(renamed, encoding="utf-8")
            replacement.replace(dest)
            if dest != path:
                path.unlink()
PYPROJECT

project="$source_tree/rattle/tools/arm64-asm/proofs/zip-checksum-block-check"
for proof in "$checker"/shared/*.antt "$checker/$fixture"/*.antt; do
    name=$(basename "$proof")
    cp "$proof" "$project/src/$name.new"
    mv "$project/src/$name.new" "$project/src/$name"
done

python3 -B "$checker/../zip-grace/pack-elf.py" "$work/input.elf" > "$source_tree/elf-raw/src/Raw.antt.new"
mv "$source_tree/elf-raw/src/Raw.antt.new" "$source_tree/elf-raw/src/Raw.antt"

cp "$project/src/Lib.antt" "$project/src/Lib.antt.new"
printf '\nmod ResultSpans\n' >> "$project/src/Lib.antt.new"
case "$fixture:$symbols:$dynamic" in
    fill-last:0:1)
        python3 -B "$checker/fill-last-dynamic-layout.py" "$checker/fill-last-layout.py" "$project/src"
        for module in FillLastBranch FillLastPrefix FillLastSetup LinkedPrefixCopy \
            FillLastInit FillLastTaken FillLastWord FillLastUpdate FillLastReturn FillLastFull FillLastPacked \
            DynamicTripleShortRefillRepeat DynamicTripleFillLastSetup DynamicTripleFillLastInit \
            DynamicTripleFillLastReturn DynamicTripleFillLastFull \
            DynamicTripleShortEntry DynamicTripleShortCall DynamicTripleShortNative \
            DynamicTripleShortMath DynamicTripleShortRefill DynamicTripleShortDisposition DynamicTripleMixedRefill; do
            printf '\npub mod %s\n' "$module" >> "$project/src/Lib.antt.new"
        done
        cat > "$project/src/CheckerAudit.antt" <<'ANTT'
from ZipGraceChecksumBlock.DynamicTripleShortRefill use short_triple_refill
from ZipGraceChecksumBlock.DynamicTripleShortDisposition use runs_short_hclen_iteration
from ZipGraceChecksumBlock.DynamicTripleMixedRefill use linked_mixed_hclen_refill
ANTT
        set -- --show ZipGraceChecksumBlock.DynamicTripleShortRefill.short_triple_refill \
            --show ZipGraceChecksumBlock.DynamicTripleShortDisposition.runs_short_hclen_iteration \
            --show ZipGraceChecksumBlock.DynamicTripleMixedRefill.linked_mixed_hclen_refill
        ;;
    fill-last:1:0)
        if [ "$end" -eq 1 ]; then
            # Strengthen the preserved-register and caller-slot facts before
            # layout specialization. Patch private files only. The prepared
            # tree may share hard links with other replays.
            mkdir "$work/end"
            cp "$checker"/fill-last/*.antt "$project/src/ShortRefillHelper.antt" \
                "$project/src/FixedSymbolsShortCall.antt" "$work/end/"
            patch --batch --forward -F0 -p0 -d "$work/end" < "$checker/fill-last-end.patch"
            if [ "$mixed" -eq 1 ]; then
                patch --batch --forward -F0 -p0 -d "$work/end" < "$checker/fill-last-both-registers.patch"
            fi
            for proof in "$work/end"/*.antt; do
                mv "$proof" "$project/src/$(basename "$proof")"
            done
        fi
        python3 -B "$checker/fill-last-layout.py" "$project/src"
        for module in FillLastBranch FillLastPrefix FillLastSetup LinkedPrefixCopy \
            FillLastInit FillLastTaken FillLastWord FillLastUpdate FillLastReturn FillLastFull \
            SymbolsRefillRepeat SymbolsFillLastSetup SymbolsFillLastInit \
            SymbolsFillLastReturn SymbolsFillLastFull; do
            printf '\npub mod %s\n' "$module" >> "$project/src/Lib.antt.new"
        done
        cat > "$project/src/CheckerAudit.antt" <<'ANTT'
from ZipGraceChecksumBlock.FillLastFull use Call
from ZipGraceChecksumBlock.SymbolsFillLastFull use fill_last
ANTT
        set -- --show ZipGraceChecksumBlock.FillLastFull.fill_last \
            --show ZipGraceChecksumBlock.SymbolsFillLastInit.initialize \
            --show ZipGraceChecksumBlock.SymbolsFillLastReturn.fill_last_return \
            --show ZipGraceChecksumBlock.SymbolsFillLastFull.fill_last
        if [ "$caller" -eq 1 ]; then
            printf '\npub mod SymbolsFillLastCallsite\n' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.SymbolsFillLastCallsite use process_symbols_short_refill' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.SymbolsFillLastCallsite.process_symbols_short_refill
        fi
        if [ "$dynamic_root" -eq 1 ]; then
            printf '\npub mod DynamicSymbolsShortRoot\n' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.DynamicSymbolsShortRoot use loads_first_short_dynamic_root, reaches_first_short_dynamic_root, follows_first_short_dynamic_literal' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.DynamicSymbolsShortRoot.loads_first_short_dynamic_root \
                --show ZipGraceChecksumBlock.DynamicSymbolsShortRoot.reaches_first_short_dynamic_root \
                --show ZipGraceChecksumBlock.DynamicSymbolsShortRoot.follows_first_short_dynamic_literal
        fi
        if [ "$hit" -eq 1 ]; then
            printf '\npub mod SymbolsFirstShortHit\n' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.SymbolsFirstShortHit use first_short_hit' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.SymbolsFirstShortHit.first_short_hit
        fi
        if [ "$consume" -eq 1 ]; then
            printf '\npub mod SymbolsFirstShortConsume\n' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.SymbolsFirstShortConsume use first_short_consume' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.SymbolsFirstShortConsume.first_short_consume
        fi
        if [ "$stream" -eq 1 ]; then
            printf '\npub mod FillLastPacked\npub mod SymbolsFirstShortStream\n' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.SymbolsFirstShortStream use short_word, first_short_stream' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.SymbolsFirstShortStream.short_word \
                --show ZipGraceChecksumBlock.SymbolsFirstShortStream.first_short_stream
        fi
        if [ "$end" -eq 1 ]; then
            printf '\npub mod SymbolsFirstShortEnd\n' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.SymbolsFirstShortEnd use returns_short_end, process_returns_first_short_fixed_end' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.SymbolsFirstShortEnd.returns_short_end \
                --show ZipGraceChecksumBlock.SymbolsFirstShortEnd.process_returns_first_short_fixed_end
        fi
        if [ "$iteration" -eq 1 ]; then
            # Stage 132 predates the shared loop input. When the prepared
            # project supplies the record, use that declaration directly.
            if ! grep -Eq '^(pub )?mod FixedSymbolsLoopInput$' "$project/src/Lib.antt.new"; then
                cp "$checker/iteration/FixedSymbolsLoopInput.antt" "$project/src/FixedSymbolsLoopInput.antt.new"
                mv "$project/src/FixedSymbolsLoopInput.antt.new" "$project/src/FixedSymbolsLoopInput.antt"
                printf '\npub mod FixedSymbolsLoopInput\n' >> "$project/src/Lib.antt.new"
            fi
            printf '\npub mod FixedSymbolsShortIteration\n' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.FixedSymbolsShortIteration use runs_short_symbols_iteration, consumes_short_symbols_iteration' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.FixedSymbolsShortIteration.runs_short_symbols_iteration \
                --show ZipGraceChecksumBlock.FixedSymbolsShortIteration.consumes_short_symbols_iteration
        fi
        if [ "$terminal" -eq 1 ]; then
            # Older prepared sources predate the linked invalid-result path.
            if ! grep -Eq '^(pub )?mod FixedSymbolsErrorToCaller$' "$project/src/Lib.antt.new"; then
                mkdir -p "$work/errors/src"
                patch --batch --forward -F0 -p1 -d "$work/errors" < "$checker/iteration/fixed-symbols-error-return.patch"
                for module in FixedSymbolsErrorPack FixedSymbolsErrorDispatch FixedSymbolsErrorResult \
                    FixedSymbolsErrorCopy FixedSymbolsErrorToCaller; do
                    mv "$work/errors/src/$module.antt" "$project/src/$module.antt"
                    printf '\npub mod %s\n' "$module" >> "$project/src/Lib.antt.new"
                done
            fi
            printf '\npub mod FixedSymbolsShortTerminal\n' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.FixedSymbolsShortTerminal use returns_short_end_iteration, returns_short_invalid_iteration, resolves_short_iteration' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.FixedSymbolsShortTerminal.returns_short_end_iteration \
                --show ZipGraceChecksumBlock.FixedSymbolsShortTerminal.returns_short_invalid_iteration \
                --show ZipGraceChecksumBlock.FixedSymbolsShortTerminal.resolves_short_iteration
        fi
        if [ "$short_run" -eq 1 ]; then
            # Only this private checker copy factors the shared continuation.
            mkdir "$work/run"
            cp "$project/src/FixedSymbolsLiteralRun.antt" "$project/src/FixedSymbolsShortTerminal.antt" "$work/run/"
            patch --batch --forward -F0 -p0 -d "$work/run" < "$checker/iteration/wide-short-continuation.patch"
            cp "$checker/iteration/FixedSymbolsShortRun.antt" "$checker/iteration/FixedSymbolsShortDecision.antt" "$checker/iteration/FixedSymbolsShortExample.antt" "$checker/iteration/FixedSymbolsFastShortExample.antt" "$work/run/"
            for proof in "$work/run"/*.antt; do
                mv "$proof" "$project/src/$(basename "$proof")"
            done
            printf '\npub mod FixedSymbolsShortRun\npub mod FixedSymbolsShortDecision\npub mod FixedSymbolsShortExample\npub mod FixedSymbolsFastShortExample\n' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.FixedSymbolsShortRun use returns_short_literal_run' >> "$project/src/CheckerAudit.antt"
            printf '%s\n' 'from ZipGraceChecksumBlock.FixedSymbolsShortDecision use short_literal_run_length, commits_short_literal_run, fixed_handoff_commits_short_literal_block' >> "$project/src/CheckerAudit.antt"
            printf '%s\n' 'from ZipGraceChecksumBlock.FixedSymbolsShortExample use zero_literal_codes, commits_zero_then_short_end' >> "$project/src/CheckerAudit.antt"
            printf '%s\n' 'from ZipGraceChecksumBlock.FixedSymbolsFastShortExample use fixture_codes, commits_first_nonfinal_block' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.FixedSymbolsLiteralRun.returns_wide_literal_run \
                --show ZipGraceChecksumBlock.FixedSymbolsLiteralRun.prepend_wide_literal \
                --show ZipGraceChecksumBlock.FixedSymbolsShortTerminal.returns_short_end_iteration_with_dispatch \
                --show ZipGraceChecksumBlock.FixedSymbolsShortRun.readable_short_suffix \
                --show ZipGraceChecksumBlock.FixedSymbolsShortRun.returns_short_literal_run \
                --show ZipGraceChecksumBlock.FixedSymbolsShortDecision.short_literal_run_length \
                --show ZipGraceChecksumBlock.FixedSymbolsShortDecision.commits_short_literal_run \
                --show ZipGraceChecksumBlock.FixedSymbolsShortDecision.fixed_handoff_commits_short_literal_block \
                --show ZipGraceChecksumBlock.FixedSymbolsShortExample.zero_literal_codes \
                --show ZipGraceChecksumBlock.FixedSymbolsShortExample.commits_zero_then_short_end \
                --show ZipGraceChecksumBlock.FixedSymbolsShortRun.return_short_literal_end \
                --show ZipGraceChecksumBlock.FixedSymbolsFastShortExample.fixture_codes \
                --show ZipGraceChecksumBlock.FixedSymbolsFastShortExample.commits_first_nonfinal_block
        fi
        if [ "$mixed" -eq 1 ]; then
            fixed="$checker/../zip-grace"
            python3 -B "$checker/quote-fill-last.py" "$fixed/decoder/fixture/decompress.mir.gz" \
                --check "$checker/fill-last/FillLastMir.antt"
            mkdir "$work/mixed"
            cp "$fixed"/fill-last-caller/FillLastProcess.antt "$fixed"/fill-last-caller/FillLastCallsite.antt "$work/mixed/"
            cp "$fixed/proofs/zip-checksum-block-check/src/StoredRefillShort.antt" "$work/mixed/"
            sed -n '/^--- StoredRefillShort.antt$/,$p' "$checker/fill-last-header.patch" |
                patch --batch --forward -F0 -p0 -d "$work/mixed"
            for module in FixedSymbolsEndToCaller FixedDecoderBlockDecision FixedSymbolsShortTerminal \
                FixedSymbolsShortRun FixedSymbolsFastShortExample; do
                cp "$project/src/$module.antt" "$work/mixed/"
            done
            patch --batch --forward -F0 -p0 -d "$work/mixed" < "$checker/fill-last-mixed.patch"
            for module in FixedSymbolsWideFastStep FixedSymbolsWideLiteral FixedSymbolsFastSkip FillLastHeader; do
                cp "$project/src/$module.antt" "$work/mixed/"
            done
            patch --batch --forward -F0 -p0 -d "$work/mixed" < "$checker/mixed-stored-ready.patch"
            for proof in "$work/mixed"/*.antt; do
                mv "$proof" "$project/src/$(basename "$proof")"
            done
            for module in FillLastContext FillLastScript FillLastCopy FillLastStorage FillLastScalar \
                FillLastLoad FillLastCompute FillLastMirResult FillLastAgreement FillLastMemory FillLastMemoryTrace \
                FillLastDenotation FillLastMir FillLastResult FillLastCertificate FillLastChecked FillLastFunction \
                FillLastEncoding FillLastRefinement DynamicTripleShortMath FillLastProcess FillLastCallsite FillLastHeader; do
                printf '\npub mod %s\n' "$module" >> "$project/src/Lib.antt.new"
            done
            printf '%s\n' 'from ZipGraceChecksumBlock.FillLastHeader use dispatches_mixed_stored_header' >> "$project/src/CheckerAudit.antt"
            printf '%s\n' 'from ZipGraceChecksumBlock.FixedSymbolsFastShortExample use commits_mixed_header' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.FillLastHeader.dispatches_mixed_stored_header \
                --show ZipGraceChecksumBlock.FixedSymbolsShortRun.return_short_literal_end_with_frame \
                --show ZipGraceChecksumBlock.FixedSymbolsFastShortExample.mixed_word_at_18 \
                --show ZipGraceChecksumBlock.FixedSymbolsFastShortExample.commits_first_nonfinal_block_with_reader \
                --show ZipGraceChecksumBlock.FixedSymbolsFastShortExample.commits_mixed_header
        fi
        if [ "$footer" -eq 1 ]; then
            cp "$checker/fill-last/MixedFixtureProcessExit.antt" "$project/src/"
            printf '\npub mod MixedFixtureProcessExit\n' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedFixtureProcessExit use mixed_footer_checksum, exits_from_first_mixed_symbol' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedFixtureProcessExit.mixed_footer_checksum \
                --show ZipGraceChecksumBlock.MixedFixtureProcessExit.exits_from_first_mixed_symbol
            printf '\npub mod MixedStoredJoin\n' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedStoredJoin use mixed_access, mixed_words, mixed_footer_frame, mixed_release_decided, reaches_mixed_footer' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedStoredJoin.mixed_access \
                --show ZipGraceChecksumBlock.MixedStoredJoin.mixed_words \
                --show ZipGraceChecksumBlock.MixedStoredJoin.mixed_footer_frame \
                --show ZipGraceChecksumBlock.MixedStoredJoin.mixed_release_decided \
                --show ZipGraceChecksumBlock.MixedStoredJoin.reaches_mixed_footer
        fi
        if [ "$thread" -eq 1 ]; then
            mkdir "$work/thread" "$work/pre"
            for module in FixedDecoderHandoff FixedTablesEntry FixedTablePair FixedTableMissFlow FixedDecoderCacheHandoff FixedDecoderSymbolsCall FixedDecoderFirstCall FixedDecoderLiteralBlock; do
                cp "$project/src/$module.antt" "$work/pre/"
            done
            patch --batch --forward -F0 -p0 -d "$work/pre" < "$checker/mixed-pre.patch"
            patch --batch --forward -F0 -p0 -d "$work/pre" < "$checker/mixed-warm.patch"
            for proof in "$work/pre"/*.antt; do
                mv "$proof" "$project/src/$(basename "$proof")"
            done
            for module in FixedDecoderBlockDecision FixedSymbolsWideFastStep FixedSymbolsShortRun \
                FixedSymbolsFastShortExample MixedStoredFixture MixedStoredJoin; do
                cp "$project/src/$module.antt" "$work/thread/"
            done
            patch --batch --forward -F0 -p0 -d "$work/thread" < "$checker/mixed-thread.patch"
            for proof in "$work/thread"/*.antt; do
                mv "$proof" "$project/src/$(basename "$proof")"
            done
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedStoredJoin use reaches_mixed_footer_steps' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedStoredJoin.reaches_mixed_footer_steps
            printf '\npub mod MixedThreadHistory\n' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedThreadHistory use serial_trace, quiet_trace, same_actor, no_interthread_order' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedThreadHistory.serial_trace
            set -- "$@" --show ZipGraceChecksumBlock.MixedThreadHistory.quiet_trace
            set -- "$@" --show ZipGraceChecksumBlock.MixedThreadHistory.same_actor
            set -- "$@" --show ZipGraceChecksumBlock.MixedThreadHistory.no_interthread_order
            printf '\npub mod MixedThreadNative\n' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedThreadNative use ordinary_trace' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedThreadNative.ordinary_trace
            printf '\npub mod MixedThreadUniversal\n' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedThreadUniversal use universal_prefix, excludes_clone_labels' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedThreadUniversal.universal_prefix
            set -- "$@" --show ZipGraceChecksumBlock.MixedThreadUniversal.excludes_clone_labels
            printf '\npub mod MixedThreadUniversalFooter\n' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedThreadUniversalFooter use universal_mixed_footer' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedThreadUniversalFooter.universal_mixed_footer
            printf '\npub mod MixedFastBacking\n' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedFastBacking use fast_backing_after_retry, fast_stack_at_first_symbol' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedFastBacking.fast_backing_after_retry
            set -- "$@" --show ZipGraceChecksumBlock.MixedFastBacking.fast_stack_at_first_symbol
            printf '\npub mod MixedConstructorFooter\n' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedConstructorFooter use universal_constructor_footer' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedConstructorFooter.universal_constructor_footer
            printf '\npub mod MixedRetryFooter\n' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedRetryFooter use universal_after_retry' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedRetryFooter.universal_after_retry
            printf '\npub mod MixedConstructorState\n' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedConstructorState use enters_mixed_symbols, mixed_cache_at_symbols' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedConstructorState.enters_mixed_symbols
            set -- "$@" --show ZipGraceChecksumBlock.MixedConstructorState.mixed_cache_at_symbols
            printf '\npub mod MixedStateFooter\n' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedStateFooter use universal_mixed_state_footer' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedStateFooter.universal_mixed_state_footer
            printf '\npub mod MixedThreadJoin\n' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedThreadJoin use serial_launch, serial_mixed_exit' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedThreadJoin.serial_launch
            set -- "$@" --show ZipGraceChecksumBlock.MixedThreadJoin.serial_mixed_exit
            printf '\npub mod MixedStateExit\n' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedStateExit use serial_mixed_state_exit' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedStateExit.serial_mixed_state_exit
            cp "$checker/fill-last/MixedStoredRouteGeometry.antt" "$project/src/"
            printf '%s\n' "pub mod MixedStoredRouteGeometry" >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedStoredRouteGeometry use mixed_stored_caller_footprint, mixed_stored_allocator_reads, keeps_input_release_through_stored_copy' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedStoredRouteGeometry.mixed_stored_caller_footprint
            set -- "$@" --show ZipGraceChecksumBlock.MixedStoredRouteGeometry.mixed_stored_allocator_reads
            set -- "$@" --show ZipGraceChecksumBlock.MixedStoredRouteGeometry.keeps_input_release_through_stored_copy
            cp "$checker/fill-last/MixedOutputReleaseRoute.antt" "$project/src/"
            printf '%s\n' "pub mod MixedOutputReleaseRoute" >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedOutputReleaseRoute use mixed_quiet_output_releases' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedOutputReleaseRoute.mixed_quiet_output_releases
            cp "$checker/fill-last/MixedPreCopyExitGeometry.antt" "$project/src/"
            printf '%s\n' "pub mod MixedPreCopyExitGeometry" >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedPreCopyExitGeometry use mixed_precopy_exit_state' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedPreCopyExitGeometry.mixed_precopy_exit_state
            cp "$checker/fill-last/MixedWarmToExit.antt" "$project/src/"
            printf '%s\n' "pub mod MixedWarmToExit" >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedWarmToExit use warm_saved_table_exits_mixed_fixture' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedWarmToExit.warm_saved_table_exits_mixed_fixture
            cp "$checker/fill-last/MixedWarmUnlinkExit.antt" "$project/src/"
            printf '%s\n' "pub mod MixedWarmUnlinkExit" >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedWarmUnlinkExit use warm_unlink_exits_mixed_fixture' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedWarmUnlinkExit.warm_unlink_exits_mixed_fixture
            cp "$checker/fill-last/MixedReachedWarmCaller.antt" "$project/src/"
            printf '%s\n' "pub mod MixedReachedWarmCaller" >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedReachedWarmCaller use reached_warm_caller' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedReachedWarmCaller.reached_warm_caller
            cp "$checker/fill-last/MixedReachedWarmExit.antt" "$project/src/"
            printf '%s\n' "pub mod MixedReachedWarmExit" >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedReachedWarmExit use ready_warm_arena, cold_output_runs_mixed_exit' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedReachedWarmExit.ready_warm_arena
            set -- "$@" --show ZipGraceChecksumBlock.MixedReachedWarmExit.cold_output_runs_mixed_exit
            cp "$checker/fill-last/MixedReachedRetire.antt" "$project/src/"
            printf '%s\n' "pub mod MixedReachedRetire" >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedReachedRetire use warm_reserve_backs_decoder_retire' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedReachedRetire.warm_reserve_backs_decoder_retire
            cp "$checker/fill-last/MixedOutputCloseFront.antt" "$project/src/"
            printf '%s\n' "pub mod MixedOutputCloseFront" >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedOutputCloseFront use prepares_quiet_output_front, transports_quiet_output_front_memory' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedOutputCloseFront.prepares_quiet_output_front
            set -- "$@" --show ZipGraceChecksumBlock.MixedOutputCloseFront.transports_quiet_output_front_memory
            cp "$checker/fill-last/MixedReachedSavedAbi.antt" "$project/src/"
            printf '%s\n' "pub mod MixedReachedSavedAbi" >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedReachedSavedAbi use reads_preserved_precopy_abi, transports_precopy_caller_saved' >> "$project/src/CheckerAudit.antt"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedReachedWarmExit use cold_output_runs_mixed_exit_with_abi' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedReachedSavedAbi.reads_preserved_precopy_abi
            set -- "$@" --show ZipGraceChecksumBlock.MixedReachedSavedAbi.transports_precopy_caller_saved
            set -- "$@" --show ZipGraceChecksumBlock.MixedReachedWarmExit.cold_output_runs_mixed_exit_with_abi
            cp "$checker/fill-last/MixedReservedLayout.antt" "$project/src/"
            printf '%s\n' 'pub mod MixedReservedLayout' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedReservedLayout use cold_mappings_give_warm_layout' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedReservedLayout.cold_mappings_give_warm_layout
            cp "$checker/fill-last/MixedReservedExit.antt" "$project/src/"
            printf '%s\n' 'pub mod MixedReservedExit' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedReservedExit use launch_runs_mixed_fixture_serially, launch_runs_mixed_fixture_with_native_return' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedReservedExit.launch_runs_mixed_fixture_serially
            set -- "$@" --show ZipGraceChecksumBlock.MixedReservedExit.launch_runs_mixed_fixture_with_native_return
            cp "$checker/fill-last/MixedReachedInputRelease.antt" "$project/src/"
            printf '%s\n' 'pub mod MixedReachedInputRelease' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedReachedInputRelease use reached_mixed_input_release' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedReachedInputRelease.reached_mixed_input_release
            cp "$checker/fill-last/MixedMainSavedFromDecoder.antt" "$project/src/"
            printf '%s\n' 'pub mod MixedMainSavedFromDecoder' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedMainSavedFromDecoder use caller_saved_from_reached_main_stack' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedMainSavedFromDecoder.caller_saved_from_reached_main_stack
            cp "$checker/fill-last/MixedLaunchSerial.antt" "$project/src/"
            printf '\npub mod MixedLaunchSerial\n' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedLaunchSerial use serial_mixed_launch_through_input' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedLaunchSerial.serial_mixed_launch_through_input
            cp "$checker/fill-last/MixedColdOutputSerial.antt" "$project/src/"
            printf '\npub mod MixedColdOutputSerial\n' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedColdOutputSerial use serial_launch_reaches_decoder_with_cold_output' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedColdOutputSerial.serial_launch_reaches_decoder_with_cold_output
            cp "$checker/fill-last/MixedWarmConstructorAdapter.antt" "$project/src/"
            printf '\npub mod MixedWarmConstructorAdapter\n' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedWarmConstructorAdapter use warm_saved_table_enters_first_mixed_symbols, warm_saved_table_commits_first_literal' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedWarmConstructorAdapter.warm_saved_table_enters_first_mixed_symbols
            set -- "$@" --show ZipGraceChecksumBlock.MixedWarmConstructorAdapter.warm_saved_table_commits_first_literal
            cp "$checker/fill-last/MixedWarmCallerTransport.antt" "$checker/fill-last/MixedWarmUnlinkFirstLiteral.antt" "$project/src/"
            printf '\npub mod MixedWarmCallerTransport\npub mod MixedWarmUnlinkFirstLiteral\n' >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedWarmCallerTransport use carries_warm_decoder_caller' >> "$project/src/CheckerAudit.antt"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedWarmUnlinkFirstLiteral use warm_unlink_through_first_literal' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedWarmCallerTransport.carries_warm_decoder_caller
            set -- "$@" --show ZipGraceChecksumBlock.MixedWarmUnlinkFirstLiteral.warm_unlink_through_first_literal
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedQuietCloseEffects use mixed_output_bin, separates_mixed_quiet_closes, carries_mixed_close_facts, mixed_quiet_closes_keep_input_words' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedQuietCloseEffects.mixed_output_bin
            set -- "$@" --show ZipGraceChecksumBlock.MixedQuietCloseEffects.separates_mixed_quiet_closes
            set -- "$@" --show ZipGraceChecksumBlock.MixedQuietCloseEffects.carries_mixed_close_facts
            set -- "$@" --show ZipGraceChecksumBlock.MixedQuietCloseEffects.mixed_quiet_closes_keep_input_words
            mkdir "$work/return-controls"
            for module in FillLastHeader FillLastProcess FixedDecoderBlockDecision FixedDecoderLiteralBlock \
                FixedSymbolsFastShortExample FixedSymbolsLiteralRun FixedSymbolsShortRun FixedTablePair \
                FixedTablesEntry MixedDecoderSetup MixedReachedWarmExit MixedStoredJoin \
                MixedWarmCallerTransport MixedWarmConstructorAdapter MixedWarmDecoderEntry MixedWarmTableCopyReturn \
                MixedWarmToExit MixedWarmUnlinkExit MixedWarmUnlinkFirstLiteral StoredRefillShort; do
                cp "$project/src/$module.antt" "$work/return-controls/"
            done
            patch --batch --forward -F0 -p0 -d "$work/return-controls" < "$checker/mixed-return-controls.patch"
            for proof in "$work/return-controls/"*.antt; do
                mv "$proof" "$project/src/$(basename "$proof")"
            done
            cp "$checker/fill-last/MixedReachedReturnFrame.antt" "$project/src/"
            printf '%s\n' "pub mod MixedReachedReturnFrame" >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedReachedReturnFrame use builds_native_precopy_return' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedReachedReturnFrame.builds_native_precopy_return
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedReachedWarmExit use cold_output_runs_mixed_exit_with_return' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedReachedWarmExit.cold_output_runs_mixed_exit_with_return
            cp "$checker/fill-last/MixedReachedColdReturnSource.antt" "$project/src/"
            printf '%s\n' "pub mod MixedReachedColdReturnSource" >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedReachedColdReturnSource use cold_output_has_native_return_source' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedReachedColdReturnSource.cold_output_has_native_return_source
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedReachedColdReturnSource use cold_origin_supplies_precopy_return' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedReachedColdReturnSource.cold_origin_supplies_precopy_return
            cp "$checker/fill-last/MixedColdExitFromReturnSource.antt" "$project/src/"
            printf '%s\n' "pub mod MixedColdExitFromReturnSource" >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedColdExitFromReturnSource use cold_output_exits_with_native_return' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedColdExitFromReturnSource.cold_output_exits_with_native_return
            cp "$checker/fill-last/MixedOutputQuietMetadata.antt" "$project/src/"
            printf '%s\n' "pub mod MixedOutputQuietMetadata" >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedOutputQuietMetadata use carries_quiet_output_memory' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedOutputQuietMetadata.carries_quiet_output_memory
            cp "$checker/fill-last/MixedOutputQuietGate.antt" "$project/src/"
            printf '%s\n' "pub mod MixedOutputQuietGate" >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedOutputQuietGate use prepares_native_quiet_output_resources' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedOutputQuietGate.prepares_native_quiet_output_resources
            cp "$checker/fill-last/MixedReachedOutputGate.antt" "$project/src/"
            printf '%s\n' "pub mod MixedReachedOutputGate" >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedReachedOutputGate use quiet_output_resources_at_reached_cleanup' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedReachedOutputGate.quiet_output_resources_at_reached_cleanup
            mkdir "$work/output-footer"
            for module in MixedWarmToExit MixedWarmUnlinkExit MixedReachedWarmExit MixedColdExitFromReturnSource; do
                cp "$project/src/$module.antt" "$work/output-footer/"
            done
            patch --batch --forward -F0 -p0 -d "$work/output-footer" < "$checker/mixed-output-footer.patch"
            for proof in "$work/output-footer/"*.antt; do
                mv "$proof" "$project/src/$(basename "$proof")"
            done
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedColdExitFromReturnSource use cold_output_exits_with_native_return_and_quiet_output' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedColdExitFromReturnSource.cold_output_exits_with_native_return_and_quiet_output
            mkdir "$work/output-page"
            for module in FixedSymbolsFastShortExample MixedColdExitFromReturnSource MixedReachedWarmExit MixedStoredJoin \
                MixedWarmConstructorAdapter MixedWarmToExit MixedWarmUnlinkExit; do
                cp "$project/src/$module.antt" "$work/output-page/"
            done
            patch --batch --forward -F0 -p0 -d "$work/output-page" < "$checker/mixed-output-page.patch"
            for proof in "$work/output-page/"*.antt; do
                mv "$proof" "$project/src/$(basename "$proof")"
            done
            cp "$checker/fill-last/MixedFooterOutputPage.antt" "$project/src/"
            printf '%s\n' "pub mod MixedFooterOutputPage" >> "$project/src/Lib.antt.new"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedFooterOutputPage use transports_cold_output_page' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedFooterOutputPage.transports_cold_output_page
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedFooterOutputPage use cold_output_keeps_quiet_page' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedFooterOutputPage.cold_output_keeps_quiet_page
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedColdExitFromReturnSource use cold_output_exits_with_cold_output_page' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedColdExitFromReturnSource.cold_output_exits_with_cold_output_page
            mkdir "$work/output-page-origin"
            cp "$project/src/MixedColdExitFromReturnSource.antt" "$work/output-page-origin/"
            patch --batch --forward -F0 -p0 -d "$work/output-page-origin" < "$checker/mixed-output-page-origin.patch"
            mv "$work/output-page-origin/MixedColdExitFromReturnSource.antt" "$project/src/"
            printf '%s\n' 'from ZipGraceChecksumBlock.MixedColdExitFromReturnSource use cold_output_exits_with_native_output_page' >> "$project/src/CheckerAudit.antt"
            set -- "$@" --show ZipGraceChecksumBlock.MixedColdExitFromReturnSource.cold_output_exits_with_native_output_page
            mkdir "$work/output-page-tpidr"
            cp "$project/src/MixedColdExitFromReturnSource.antt" "$work/output-page-tpidr/"
            patch --batch --forward -F0 -p0 -d "$work/output-page-tpidr" < "$checker/mixed-output-tpidr.patch"
            mv "$work/output-page-tpidr/MixedColdExitFromReturnSource.antt" "$project/src/"
        fi
        ;;
    table:0:0)
        python3 -B "$checker/frame-profile.py" "$work/input.elf" 0x4219b4 > "$project/src/TableFrameData.antt.new"
        mv "$project/src/TableFrameData.antt.new" "$project/src/TableFrameData.antt"
        for module in TableFrameData TableReturnSpans; do
            printf '\nmod %s\n' "$module" >> "$project/src/Lib.antt.new"
        done
        printf '\npub mod TableReturnEncoding\n' >> "$project/src/Lib.antt.new"
        cat > "$project/src/CheckerAudit.antt" <<'ANTT'
from ZipGraceChecksumBlock.TableFunctionRefinement use linked_table_builder_refines_mir
from ZipGraceChecksumBlock.TableNewMirResult use mir_returns_table
from ZipGraceChecksumBlock.TableReturnEncoding use return_ranges_refine_mir
ANTT
        set -- --show ZipGraceChecksumBlock.TableFunctionRefinement.linked_table_builder_refines_mir \
            --show ZipGraceChecksumBlock.TableNewMirResult.mir_returns_table \
            --show ZipGraceChecksumBlock.TableReturnEncoding.return_ranges_refine_mir
        ;;
    fill-last:0:0)
        python3 -B "$checker/quote-fill-last.py" "$checker/../zip-grace/decoder/fixture/decompress.mir.gz" \
            --check "$checker/fill-last/FillLastMir.antt"
        for module in FillLastBranch FillLastPrefix FillLastSetup LinkedPrefixCopy \
            FillLastWord FillLastUpdate FillLastReturn FillLastFull FillLastPacked \
            FillLastContext FillLastScript FillLastCopy FillLastStorage FillLastScalar \
            FillLastLoad FillLastCompute FillLastMirResult FillLastAgreement \
            FillLastMemory FillLastMemoryTrace FillLastDenotation; do
            printf '\nmod %s\n' "$module" >> "$project/src/Lib.antt.new"
        done
        for module in FillLastInit FillLastMir FillLastTaken FillLastResult FillLastCertificate FillLastChecked FillLastFunction; do
            printf '\npub mod %s\n' "$module" >> "$project/src/Lib.antt.new"
        done
        printf '\nmod FillLastEncoding\nmod FillLastRefinement\n' >> "$project/src/Lib.antt.new"
        cat > "$project/src/CheckerAudit.antt" <<'ANTT'
from ZipGraceChecksumBlock.FillLastInit use initialize
from ZipGraceChecksumBlock.FillLastMir use fill_last
from ZipGraceChecksumBlock.FillLastTaken use fill_last_taken
from ZipGraceChecksumBlock.FillLastResult use native_fill_last
from ZipGraceChecksumBlock.FillLastCertificate use fill_last_certificate
from ZipGraceChecksumBlock.FillLastChecked use checked_fill_last
from ZipGraceChecksumBlock.FillLastFunction use fill_last_function
ANTT
        set -- --show ZipGraceChecksumBlock.FillLastInit.initialize \
            --show ZipGraceChecksumBlock.FillLastTaken.fill_last_taken \
            --show ZipGraceChecksumBlock.FillLastResult.native_fill_last \
            --show ZipGraceChecksumBlock.FillLastCertificate.fill_last_certificate \
            --show ZipGraceChecksumBlock.FillLastChecked.checked_fill_last \
            --show ZipGraceChecksumBlock.FillLastFunction.fill_last_function
        if [ "$caller" -eq 1 ]; then
            fixed="$checker/../zip-grace"
            for module in FillLastProcess FillLastCallsite; do
                cp "$fixed/fill-last-caller/$module.antt" "$project/src/$module.antt.new"
                mv "$project/src/$module.antt.new" "$project/src/$module.antt"
                printf '\npub mod %s\n' "$module" >> "$project/src/Lib.antt.new"
            done
            cp "$fixed/proofs/zip-checksum-block-check/src/StoredRefillShort.antt" "$project/src/StoredRefillShort.antt.new"
            mv "$project/src/StoredRefillShort.antt.new" "$project/src/StoredRefillShort.antt"
            cat >> "$project/src/CheckerAudit.antt" <<'ANTT'
from ZipGraceChecksumBlock.FillLastProcess use copy_refill_result, process_short_refill_result
from ZipGraceChecksumBlock.FillLastCallsite use process_short_refill_callsite
ANTT
            set -- "$@" --show ZipGraceChecksumBlock.FillLastProcess.copy_refill_result \
                --show ZipGraceChecksumBlock.FillLastProcess.process_short_refill_result \
                --show ZipGraceChecksumBlock.FillLastCallsite.process_short_refill_callsite
            if [ "$header" -eq 1 ]; then
                mkdir "$work/header"
                for module in FillLastBranch FillLastPrefix FillLastSetup FillLastInit FillLastTaken FillLastWord \
                    FillLastUpdate FillLastReturn FillLastFull ShortRefillHelper ShortRefillRepeat \
                    StoredRefillShort FillLastProcess FillLastCallsite; do
                    cp "$project/src/$module.antt" "$work/header/"
                done
                patch --batch --forward -F0 -p0 -d "$work/header" < "$checker/fill-last-header.patch"
                cp "$checker/fill-last/FillLastHeader.antt" "$work/header/"
                for proof in "$work/header"/*.antt; do
                    mv "$proof" "$project/src/$(basename "$proof")"
                done
                printf '\npub mod DynamicTripleShortMath\npub mod FillLastHeader\n' >> "$project/src/Lib.antt.new"
                printf '%s\n' 'from ZipGraceChecksumBlock.FillLastHeader use short_refill_dispatches, short_refill_reads_codec_header, mixed_reader, dispatches_mixed_stored_header' >> "$project/src/CheckerAudit.antt"
                set -- "$@" --show ZipGraceChecksumBlock.FillLastHeader.short_refill_dispatches \
                    --show ZipGraceChecksumBlock.FillLastHeader.short_refill_reads_codec_header \
                    --show ZipGraceChecksumBlock.FillLastHeader.mixed_reader \
                    --show ZipGraceChecksumBlock.FillLastHeader.dispatches_mixed_stored_header
            fi
        fi
        ;;
esac
printf '\nmod CheckerAudit\n' >> "$project/src/Lib.antt.new"
# A few support modules are shared with the prepared main proof. Keep one
# declaration per file and retain public visibility from either declaration.
awk '
    /^(pub )?mod [[:alnum:]_]+$/ {
        name = $NF
        if (name in first) {
            if ($1 == "pub") line[first[name]] = $0
            next
        }
        first[name] = NR
    }
    { line[NR] = $0 }
    END { for (i = 1; i <= NR; i++) if (i in line) print line[i] }
' "$project/src/Lib.antt.new" > "$project/src/Lib.antt.ready"
mv "$project/src/Lib.antt.ready" "$project/src/Lib.antt"
rm "$project/src/Lib.antt.new"

# Strengthen the already assembled fixed mixed execution at its event list.
if [ "$thread" -eq 1 ]; then
    patch --batch --forward -F0 -p1 -d "$project/.." < "$checker/mixed-attempts.patch"
    printf '%s\n' 'from ZipGraceChecksumBlock.MixedReservedExit use launch_mixed_no_attempts' >> "$project/src/CheckerAudit.antt"
    cp "$checker/MixedRawRequests.antt" "$project/src/MixedRawRequests.antt"
    printf '\npub mod MixedRawRequests\n' >> "$project/src/Lib.antt"
    printf '%s\n' 'from ZipGraceChecksumBlock.MixedRawRequests use launch_mixed_excludes_raw_thread_requests' >> "$project/src/CheckerAudit.antt"
    set -- "$@" --show ZipGraceChecksumBlock.MixedReservedExit.launch_mixed_no_attempts \
        --show ZipGraceChecksumBlock.MixedRawRequests.launch_mixed_excludes_raw_thread_requests
fi

if [ -n "${ANTT_CACHE_DIR:-}" ]; then
    if [ "$short_run" -eq 1 ]; then fixture=fill-last-symbols-run; fi
    if [ "$header" -eq 1 ]; then fixture=fill-last-header; fi
    if [ "$mixed" -eq 1 ]; then fixture=fill-last-mixed-header; fi
    if [ "$footer" -eq 1 ]; then fixture=fill-last-mixed-footer; fi
    if [ "$thread" -eq 1 ]; then fixture=fill-last-mixed-thread; fi
    ANTT_CACHE_DIR="$ANTT_CACHE_DIR/$fixture/$hash"
    mkdir -p "$ANTT_CACHE_DIR"
    ANTT_CACHE_DIR=$(realpath "$ANTT_CACHE_DIR")
else
    ANTT_CACHE_DIR="$work/cache"
fi
export ANTT_CACHE_DIR
cd "$project"
jobs=${ANTT_JOBS:-4}
# AnTT does not store the single target file in the cache. Import the checked
# modules from a separate target so that the kernel replay can find them.
antt check -j "$jobs" src/CheckerAudit.antt
# The incremental cache can also contain objects for earlier proof sources.
# Follow the current frontend report so the kernel checks only this closure.
antt report --no-advice src/CheckerAudit.antt > "$work/dependencies.json"
python3 -B - "$work/dependencies.json" "$ANTT_CACHE_DIR" "$work/kernel" <<'PYKERNEL'
import errno
import json
from pathlib import Path
import os
import sys

report_path, cache, target = map(Path, sys.argv[1:])
report = json.loads(report_path.read_text())
if report["verdict"] != "accepted":
    raise SystemExit(f'AnTT rejected the audit target: {report["verdict"]}')
target.mkdir()
for module in report["modules"]:
    name = module["name"] + ".oantt"
    source = cache / name
    if not source.is_file():
        raise SystemExit(f"Missing current AnTT object: {source}")
    try:
        os.link(source, target / name)
    except OSError as error:
        if error.errno != errno.EXDEV:
            raise
        (target / name).symlink_to(source)
PYKERNEL

# Keep the kernel status while discarding printed dependency term bodies.
(
    result=0
    antt-core --kernel both -j "$jobs" --allow-native-ext nat,char,string "$@" \
        "$work/kernel" 2>&1 || result=$?
    printf '%s\n' "$result" > "$work/kernel.exit"
) | awk '/^(kernel:|checked:|native extensions enabled:|-- it rests on |passed$|antt-core:|missing:|error:|cannot|unknown)/' > "$work/audit"

case "$(cat "$work/kernel.exit")" in
    0) ;;
    3)
        if ! grep -q '^antt-core: all was accepted, but these are too large to print' "$work/audit"; then
            cat "$work/audit"
            exit 1
        fi
        # The named terms were checked. Independently replay the same objects
        # without expanding those terms so the acceptance has exit status zero.
        if ! antt-core --kernel both -j "$jobs" --allow-native-ext nat,char,string \
            "$work/kernel" > "$work/kernel-only" 2>&1; then
            cat "$work/kernel-only"
            exit 1
        fi
        grep '^checked:' "$work/audit" > "$work/audited-count"
        grep '^checked:' "$work/kernel-only" | cmp - "$work/audited-count"
        grep -qx 'kernel: new' "$work/kernel-only"
        grep -qx 'kernel: proved' "$work/kernel-only"
        grep -x 'passed' "$work/kernel-only" >> "$work/audit"
        grep '^antt-core: all was accepted' "$work/audit" >&2
        ;;
    *)
        cat "$work/audit"
        exit 1
        ;;
esac
printf 'Named audits\n'
printf '%s\n' "$@" | grep -v '^--show$'
grep -E '^(kernel:|checked:|native extensions enabled:|-- it rests on .*axioms:|passed$)' "$work/audit"
test "$(grep -c 'axioms: none$' "$work/audit")" -eq "$(($# / 2))"
if grep '^-- it rests on .*axioms: ' "$work/audit" | grep -qv 'axioms: none$'; then
    exit 1
fi
grep -q '^kernel: new$' "$work/audit"
grep -q '^kernel: proved$' "$work/audit"
printf '%s  %s\n' "$hash" "$elf"
