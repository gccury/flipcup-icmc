"""Valida o executável em C a partir dos MIFs montados pelo Makefile."""

import os
import pty
import re
import select
import signal
import subprocess
import sys
import termios
from pathlib import Path
from tempfile import TemporaryDirectory, TemporaryFile


def executa(simulador, mif, entrada=b""):
    return subprocess.run(
        [simulador, "--trace", mif],
        input=entrada,
        capture_output=True,
        timeout=10,
    )


def valida_cpu(simulador, oficial, complementar):
    teste = executa(simulador, oficial)
    esperado = b"ABCDEFGHIJKLMNOP"
    assert teste.returncode == 0 and teste.stdout == esperado + b"\n", teste
    escritas = re.findall(rb"^OUTCHAR pos=(\d+) palavra=([0-9A-F]+)$",
                         teste.stderr, re.M)
    assert [(int(pos), int(palavra, 16)) for pos, palavra in escritas] == list(
        zip(range(0, 32, 2), esperado)
    ), escritas
    assert b"HALT" in teste.stderr
    print("TesteCPU oficial: ABCDEFGHIJKLMNOP nas posições 0, 2, ..., 30 e HALT.")

    teste = executa(simulador, complementar, b"Z")
    assert teste.returncode == 0 and teste.stdout == b"ABCDE\n", teste
    assert b"HALT" in teste.stderr
    print("Teste complementar: ABCDE e HALT (desvios, chamadas, pilha, ULA e E/S).")


def valida_memoria(simulador):
    cabecalho = (
        "WIDTH=16;\nDEPTH=32768;\nADDRESS_RADIX=UNS;\n"
        "DATA_RADIX=BIN;\nCONTENT BEGIN\n"
    )
    with TemporaryDirectory() as pasta:
        mif = Path(pasta) / "limites.mif"
        casos = [
            ("0:0011110000000000;\n", 0, b"SP=32767"),  # HALT
            ("0:0001100000000000;\n", 1, b"Pilha vazia"),  # POP
            ("0:1110000000000001;\n1:0000000000000000;\n"
             "2:0001010000000000;\n3:0001010000000000;\n", 1, b"Pilha cheia"),
            ("0:1100000000000000;\n1:1000000000000000;\n",
             1, b"Endere"),  # LOAD fora da RAM de 32 Ki palavras
            ("0:0011110000000002;\n", 1, b"MIF inv"),
            ("32768:0011110000000000;\n", 1, b"MIF inv"),
        ]
        for corpo, codigo, mensagem in casos:
            mif.write_text(cabecalho + corpo + "END;\n", encoding="ascii")
            teste = executa(simulador, mif)
            assert teste.returncode == codigo and mensagem in teste.stderr, teste
    print("MIF de 32 Ki palavras, MIF inválido e limites de RAM e pilha: OK.")


def valida_terminal(simulador):
    with TemporaryDirectory() as pasta:
        mif = Path(pasta) / "breakpoint.mif"
        mif.write_text(
            "WIDTH=16;\nDEPTH=32768;\nADDRESS_RADIX=UNS;\n"
            "DATA_RADIX=BIN;\nCONTENT BEGIN\n"
            "0:0011100000000000;\n1:0011110000000000;\nEND;\n",
            encoding="ascii",
        )
        for interrompe in (False, True):
            mestre, terminal = pty.openpty()
            try:
                antes = termios.tcgetattr(terminal)
                with subprocess.Popen(
                    [simulador, mif], stdin=terminal, stdout=subprocess.PIPE,
                    stderr=subprocess.PIPE,
                ) as processo:
                    try:
                        assert select.select([processo.stderr], [], [], 5)[0]
                        assert processo.stderr.readline().startswith(b"BREAKP")
                        assert processo.poll() is None
                        if interrompe:
                            processo.send_signal(signal.SIGINT)
                        else:
                            os.write(mestre, b"a")
                        processo.communicate(timeout=5)
                        assert processo.returncode == (130 if interrompe else 0)
                        depois = termios.tcgetattr(terminal)
                        # O kernel pode sinalizar que há entrada para reprocessar.
                        depois[3] &= ~getattr(termios, "PENDIN", 0)
                        antes[3] &= ~getattr(termios, "PENDIN", 0)
                        assert depois == antes
                    finally:
                        if processo.poll() is None:
                            processo.kill()
            finally:
                os.close(mestre)
                os.close(terminal)
    print("BREAKP em pseudoterminal: pausa, retomada e restauração após SIGINT.")


def valida_lance(simulador, mif, posicao, limite, texto, pontos, nivel, vidas, cor):
    # 's' escolhe o Infinito, espaço confirma e 255 representa uma tecla solta.
    # No nível 1 são 14 × 300 leituras por passo. Enviamos espaço no passo alvo.
    entrada = b"s \xff" + b"\xff" * (4200 * posicao) + b" "
    with TemporaryFile() as trace:
        teste = subprocess.run(
            [simulador, "--trace", "--limite", str(limite), mif],
            input=entrada,
            stdout=subprocess.PIPE,
            stderr=trace,
            timeout=30,
        )
        trace.seek(0)
        assert teste.returncode == 2 and b"* F L I P   C U P *" in teste.stdout, teste
        tela = bytearray(b" " * 1200)
        cores = [0] * len(tela)
        marcadores = set()
        viu_mensagem = False
        confirmado = False
        evento = re.compile(rb"OUTCHAR pos=(\d+) palavra=([0-9A-F]+)")
        for linha in trace:
            m = evento.fullmatch(linha.rstrip())
            if m:
                i, palavra = int(m[1]), int(m[2], 16)
                tela[i], cores[i] = palavra & 255, palavra >> 8
                if 932 <= i <= 946 and tela[i] == ord("^"):
                    marcadores.add(i - 932)
                if 1008 <= i < 1032:
                    inicio = tela.find(texto, 1008, 1032)
                    viu_mensagem |= inicio >= 0 and all(
                        c == cor for c in cores[inicio:inicio + len(texto)]
                    )
            if linha.startswith(b"Limite de " + str(limite).encode()):
                confirmado = True
        assert confirmado and viu_mensagem and posicao in marcadores, (posicao, texto)
        assert (bytes(tela[171:176]), tela[194], tela[210]) == (pontos, nivel, vidas)
    print(f"Flip Cup em C: posição {posicao}, {texto.decode()}. "
          f"Placar {int(pontos)}, nível {chr(nivel)}, {chr(vidas)} vidas.")


if __name__ == "__main__":
    cpu, oficial, complementar, jogo = sys.argv[1:]
    valida_cpu(cpu, oficial, complementar)
    valida_memoria(cpu)
    valida_terminal(cpu)
    valida_lance(cpu, jogo, 5, 275000, b"BOM! 25 pontos", b"00025", ord("2"), ord("3"), 11)
    valida_lance(cpu, jogo, 4, 180000, b"ERROU! Perdeu 1 vida", b"00000", ord("1"), ord("2"), 9)
