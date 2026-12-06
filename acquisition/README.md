# SCALAR pulse sequence

[`SCALAR.c`](SCALAR.c) is the Varian/Agilent VnmrJ pulse program for SCALAR EPSI. The preparation is controlled by `sel`, and the optional MLEV-17 mixing block is controlled by `TOCSY`.

| Setting | Pulse preparation |
|---|---|
| `sel = 1` | Direct slice selection with the shaped `shp_sel` pulse under `Ge`. |
| `sel = 2` | Polychromatic preselection followed by slice selection. Use this preparation for the SCALAR experiments described in the manuscript. |
| `TOCSY = 0` | EPSI detection after slice selection. |
| `TOCSY = 1` | MLEV-17 mixing and a recall pulse before EPSI detection. |

The retained phase cycles have four steps. The table gives phases in units of 90°.

| Pulse or receiver | Phase list |
|---|---|
| Selective pulse in `sel = 1`, or preselection pulse in `sel = 2` | 0, 1, 1, 0 |
| Slice-selection pulse in `sel = 2` | 0, 0, 0, 0 |
| Post-MLEV recall pulse | 0, 0, 2, 2 |
| Receiver for `sel = 1` | 0, 2, 0, 2 |
| Receiver for `sel = 2`, direct EPSI | 0, 2, 2, 0 |
| Receiver for `sel = 2` with MLEV-17 | 0, 2, 0, 2 |
| Presaturation, when enabled | 0, 2, 2, 0 |

The archived acquisitions retain the original `seqfil = SEJ` in their `procpar` files. The five packaged SCALAR acquisitions used `sel = 2` and `TOCSY = 1`. Both glucose acquisitions and the grape juice acquisition used conventional presaturation. The console waveform identifier for polychromatic preselection is `3mol`. The slice-selection waveforms recorded for the organic mixture, estradiol, and the glucose and grape juice samples are `rsnob50`, `rsnob30`, and `rsnob20`, respectively. Those waveform binaries are managed separately on the console.

The BPPSTE comparison was acquired with the vendor sequence recorded in its own `procpar`.

## Offline validation

The source was compiled against the OpenVnmrJ VNMRS PSG headers. An offline event trace compared both selection modes, both TOCSY settings, and all four phase steps against the archived program using each of the five acquisition records. All 80 traces matched. The trace compares RF events, gradient events, delays, receiver phases, and EPSI acquisition calls.

Console setup uses the waveform and parameter files for the selected sample. Compile the source in the user pulse-program library with `seqgen('SCALAR')` on the VnmrJ acquisition workstation.
