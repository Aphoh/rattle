# Captured MIR for output::repeat

`quote.py` takes the post-rewrite section for the pinned
`rt_f26 aaf5ce57cc3efa6f common::output::repeat` instance. The section
contains 141 lines including the function header and the true/false arm
markers. [Mir.antt](src/Mir.antt) quotes all 114 statements as
`RattleLanguage.Syntax.Function`. Numbers in the generated helper names
refer to a statement's capture line or the local named by `WithStorage`.
The quote uses the pinned terms, parameters, variables, projections and
operands. It follows `compiler/mir/specs/Meaning.antt` for terms, including
`Ty.Term` as `generic` and a fixed array as `type_term (array …)`.

The Python check is external to the kernel. It pins the exact capture
section and compares the regenerated source to the admitted AnTT input.
Run it from `cpu-proof/` with

```sh
python3 -B mir26/quote.py ../fixture/decompress.mir.gz
```

Use `--write` only to regenerate the quote from this same fixture.

[Empty.empty](src/Empty.antt) evaluates the quoted `run_function` for a
zero-length run with any well-typed window, end below 2⁶⁴ and distance
strictly between 1 and 2⁶⁴. The distance-one arm reads a seed even when
the run is empty, so that arm is excluded here.

[returns](src/Lib.antt) lifts the evaluation to the actual MIR denotation.
It requires a matching LP64 context, successful layout of the function
and typed arguments. The resulting tree consists of the frame and table
reservations followed by return of the original end.
