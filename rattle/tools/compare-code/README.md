# Compare the code of two compilers

`compare.py` shows what a change of the compiler does to executables. It builds a list of programs with two compilers. Then it compares the two executables of each program routine by routine.

It needs Python 3, `readelf`, `objdump` and `objcopy`. It runs the BUILD files of both checkouts as Python, so use it only with sources that you trust.

## Run it

Each compiler needs a checkout of its sources, because it compiles the libraries from there.

```sh
tools/compare-code/compare.py OLD_CHECKOUT OLD_CHECKOUT/rattle/build/rattle .. build/rattle
```

With no program named, it takes the programs of `tests/programs` and `examples/zlib` in the first checkout. To name programs, add them as `PACKAGE:NAME`, for example `tests/programs/hello:hello`.

| Option | Effect |
|---|---|
| `--modes dev,baseline,o3` | The builds of each program: a dev build, one with `--baseline` and one with `-O3`, all without proofs |
| `--jobs 4` | How many builds run at a time |
| `--keep DIR` | Keeps the executables in `DIR/a` and `DIR/b` |

## Read the result

It prints the number of executables, how many of them have the same code, and how many files are identical. It also counts the executables that differ in their loaded segments, in `.rodata` or in `.data`.

Then there is one line for each routine that differs, with the number of executables and one example. A routine that only moved is the same. A jump or a call to another routine counts by the name of that routine. A reference to data counts by its section and its offset in the section. Constants in front of the first routine count by their bytes.

The exit status is 0 if each build passed and all routines are the same.
