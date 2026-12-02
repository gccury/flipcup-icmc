CC = cc
BUILD = ../build
CFLAGS ?= -O2
MONTADOR = $(BUILD)/montador
SIMULADOR = $(BUILD)/simulador
MIF_CPU = $(BUILD)/TesteCPU.mif
MIF_JOGO = $(BUILD)/FlipCup.mif
MIF_JOGO_GRAFICO = $(BUILD)/FlipCup-32k.mif
MIF_TESTES = $(BUILD)/TesteComplementar.mif

.PHONY: all jogo jogo-grafico cpu test clean
all: jogo cpu

jogo: $(MIF_JOGO)
jogo-grafico: $(MIF_JOGO_GRAFICO)
cpu: $(SIMULADOR) $(MIF_CPU)

$(BUILD):
	mkdir -p "$@"

$(SIMULADOR): simple_simulator.c | $(BUILD)
	$(CC) -std=c11 -Wall -Wextra -Wpedantic -Werror $(CFLAGS) $(LDFLAGS) "$<" -o "$@"

$(MONTADOR): $(wildcard montador/*.c montador/*.h) | $(BUILD)
	$(CC) -std=gnu11 -fno-common $(CFLAGS) $(LDFLAGS) montador/*.c -o "$@"

$(MIF_JOGO): ../jogo/FlipCup.asm $(MONTADOR)
	$(MONTADOR) "$<" -o "$@"

# O goICMCsim v1.0 exige 32768 palavras. Só descarta a região alta se for zero.
$(MIF_JOGO_GRAFICO): $(MIF_JOGO)
	awk -F: '/^DEPTH=/ { print "DEPTH=32768;"; next } \
	    /^[0-9]+:/ && $$1 >= 32768 { if ($$2 != "0000000000000000;") exit 1; next } \
	    { print }' "$<" > "$@.tmp" && mv "$@.tmp" "$@"

$(MIF_CPU): TesteCPU.asm $(MONTADOR)
	$(MONTADOR) "$<" -o "$@"

$(MIF_TESTES): testes/TesteComplementar.asm $(MONTADOR)
	$(MONTADOR) "$<" -o "$@"

test: all $(MIF_TESTES)
	python3 testes/valida.py "$(SIMULADOR)" "$(MIF_CPU)" "$(MIF_TESTES)" "$(MIF_JOGO)"

clean:
	rm -f "$(SIMULADOR)" "$(MONTADOR)" "$(MIF_CPU)" "$(MIF_JOGO)" "$(MIF_JOGO_GRAFICO)" "$(MIF_TESTES)"
