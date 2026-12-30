# Recordings of real AArch64 processors

These files are the inputs of [`gen_hardware.py`](../gen_hardware.py). Each is equal to the file of the same name in `arm64-model/test/hardware` of [Open Rattle](https://github.com/openrattleorg/rattle). The README there describes the format and how to record the cases again.

| File | Contents | Source |
|---|---|---|
| `cases.tsv` | 40 single instructions | 35 from [parasxos/rattle-arm64](https://github.com/parasxos/rattle-arm64) at `d2b5618`. 5 with tagged addresses from the Open Rattle contributors. Open Rattle commit `df9c13d`. |
| `crosscheck.txt` | 32 functions, with 32 calls each | [A64 Crosscheck](https://github.com/ethaenall/a64-crosscheck) 0.1.0 at `f129aa7`. Copyright 2026 Ethan (ethaenall) and contributors. Open Rattle commit `1c93b3c`. |

All these sources use the Apache License, Version 2.0. [`NOTICE`](../../NOTICE) has the details.

## Write the tests again

From `arm64-model/conformance`, run:

```sh
python3 gen_hardware.py hardware ../antt/AArch64/Conformance
```

## Results

| Cases | Result |
|---|---|
| 40 single instructions | The model gives the recorded state |
| 256 function calls, each fourth one of `crosscheck.txt` | The model gives the recorded result |

Five of the instructions use an address with a tag in its top byte. The processor ignores that byte, and so does the model.
