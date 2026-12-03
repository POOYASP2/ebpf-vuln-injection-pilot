# Run as your normal user: make all
# Only bpftool uses sudo.

ARCH_INC := /usr/include/$(shell uname -m)-linux-gnu
FLAGS    := -target bpf -I$(ARCH_INC) -Ibase

NAMES := xdp_prog_kern $(basename $(notdir $(wildcard variants/*.c)))

vpath %.c base variants

.PHONY: all build clang verify env summary clean
.DELETE_ON_ERROR:

all: env build clang verify summary

# 1. Compile each program to eBPF bytecode.
build: $(NAMES:%=build/%.o)

build/%.o: %.c base/common_kern_user.h
	@mkdir -p build
	clang -O2 -g $(FLAGS) -c $< -o $@

# 2. Clang Static Analyzer. An empty file means no warnings.
clang: $(NAMES:%=results/%_clang.txt)

results/%_clang.txt: %.c base/common_kern_user.h
	@mkdir -p results
	-clang --analyze --analyzer-output text -o /dev/null $(FLAGS) $< > $@ 2>&1

# 3. Verifier: load the program, write ACCEPTED or REJECTED and the log, unload it.
verify: $(NAMES:%=results/%_verifier.txt)

results/%_verifier.txt: build/%.o
	@mkdir -p results
	@sudo rm -f /sys/fs/bpf/pilot_$*
	@if sudo bpftool prog load $< /sys/fs/bpf/pilot_$* > $@.log 2>&1; \
	then echo ACCEPTED > $@; else echo REJECTED > $@; fi
	@cat $@.log >> $@ && rm -f $@.log
	@sudo rm -f /sys/fs/bpf/pilot_$*

# Tool versions (no date).
env:
	@mkdir -p results
	@{ echo "kernel:  $$(uname -r) ($$(uname -m))"; \
	   echo "clang:   $$(clang --version | head -n 1)"; \
	   echo "bpftool: $$(bpftool version | head -n 1)"; } > results/environment.txt

summary:
	@printf '\n%-16s %-10s %s\n' FILE VERIFIER CLANG_WARNINGS
	@for n in $(NAMES); do \
	  printf '%-16s %-10s %s\n' $$n \
	    "$$(head -n 1 results/$${n}_verifier.txt)" \
	    "$$(grep -c 'warning:' results/$${n}_clang.txt)"; \
	done

clean:
	rm -rf build results