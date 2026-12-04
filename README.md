# ebpf-vuln-injection-pilot

The eBPF verifier stops programs that can damage the kernel, but it does not
check all program logic. I wanted to see if a weakness can pass the verifier,
and if the Clang Static Analyzer finds it.

## What I did

I took an existing XDP program, `basic03-map-counter` from
[xdp-tutorial](https://github.com/xdp-project/xdp-tutorial) (`base/`), and made
two copies with one weakness each (`variants/`):

| Variant | CWE | Change |
|---|---|---|
| `v1_race.c` | CWE-362 | Atomic add on the shared counter replaced by `++` (non-atomic read-modify-write race). |
| `v2_nullcheck.c` | CWE-476 | NULL check after `bpf_map_lookup_elem()` removed (control). |

## Results

| Program | Verifier | clang warnings |
|---|---|---|
| original | ACCEPTED | 0 |
| `v1_race` | ACCEPTED | 0 |
| `v2_nullcheck` | REJECTED | 0 |

- The race (v1) passes the verifier, and clang does not find it.
- The verifier rejects v2, as expected (`R0 invalid mem access 'map_value_or_null'`).
- To be sure that clang really ran, I checked that it analyzed the function,
  and that it finds bugs in a small test file.

Tested on Ubuntu 26.04, kernel 7.0, arm64, clang 21.1.8, bpftool v7.7.0.

## How to run

```bash
sudo apt install -y clang llvm libbpf-dev linux-tools-common linux-tools-$(uname -r)
make all
```

Run `make all` as a normal user, not with `sudo make`. Only bpftool uses sudo,
and `make` asks for your password.

Results go to `results/`. The programs are only loaded, never attached.

## Limits

- Only one program and two variants. This is a first try, not a full study.
- Only the default clang checkers, no custom rules.
- I did not check at runtime that the race really loses updates.

## Next

- Understand why the Clang Static Analyzer missed both variants.
- More weakness types and more real eBPF programs.
- Custom clang taint rules for packet data.
- Run the programs with `BPF_PROG_TEST_RUN` to check that the race really loses updates.