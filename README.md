# Flip Cup

Trabalho da disciplina **SSC0513 — Organização e Arquitetura de Computadores**, do ICMC-USP.

**Autores** — Gabriel Cury, Pedro Ivo, Luiz Augusto Vitor e Enzo Ferrari.

O Flip Cup é um jogo de precisão em Assembly para o Processador ICMC. O trabalho também implementa, em C, o ciclo de busca, decodificação e execução da CPU. O jogo usa teclado, vídeo, memória e desvios para transformar a posição do marcador em pontuação.

## Regras e controles

O marcador `^` vai e volta sob uma barra de 15 casas. Pressione **Espaço** para virar o copo quando ele passar pelo centro. No menu, **w** e **s** selecionam o modo. **Espaço** confirma e volta ao menu após vitória ou fim de jogo.

| Distância até o centro | Resultado | Pontos |
| --- | --- | ---: |
| 0 | Perfeito | 100 |
| 1 | Ótimo | 50 |
| 2 | Bom | 25 |
| 3 ou mais | Errou | 0 |

- **3 acertos seguidos.** Três acertos consecutivos vencem a partida. Um erro zera o placar e interrompe a sequência.
- **Modo infinito.** A partida começa com três vidas. Cada erro custa uma vida. O jogo guarda o recorde durante a execução.
- Cada acerto aumenta a velocidade até o nível 9. Um erro volta ao nível 1.

## Estrutura

| Caminho | Conteúdo |
| --- | --- |
| [jogo/FlipCup.asm](jogo/FlipCup.asm) | Assembly original do jogo |
| [simple-simulator/simple_simulator.c](simple-simulator/simple_simulator.c) | CPU em C com registradores, ULA, multiplexadores e máquina de controle |
| [simple-simulator/TesteCPU.asm](simple-simulator/TesteCPU.asm) | Programa oficial de teste |
| [simple-simulator/testes/](simple-simulator/testes/) | Assembly complementar e verificações automatizadas |
| [simple-simulator/montador/](simple-simulator/montador/) | Código-fonte do montador oficial, com ajustes para a compilação e execução local |
| [simple-simulator/Makefile](simple-simulator/Makefile) | Compilação, montagem e testes |

Os executáveis e as imagens de memória são gerados em `build/`.

## Demonstração 1 — jogo

Execute o comando na raiz do repositório, com Apple Clang e Make disponíveis.

```sh
make -C simple-simulator CC=clang jogo
```

O montador gera `build/FlipCup.mif`. Para jogar no **goICMCsim v1.0**, use o MIF de 32 Ki palavras e o mapa de caracteres oficial. O alvo `jogo-grafico` reduz a profundidade após verificar que a região descartada contém somente zeros. Baixe o executável `goICMCsim-macOS-arm64` dos [arquivos da versão v1.0](https://github.com/lucasgpulcinelli/goICMCsim/releases/tag/v1.0) e, na raiz, execute os comandos abaixo. Ajuste a última linha para apontar para o executável baixado.

```sh
make -C simple-simulator CC=clang jogo-grafico
curl -fL 'https://raw.githubusercontent.com/simoesusp/Processador-ICMC/507ebd63daef46be34f7577c54083df51e121b40/Simple_Simulator/charmap.mif' \
  -o build/charmap-oficial.mif
chmod u+x ~/Downloads/goICMCsim-macOS-arm64
~/Downloads/goICMCsim-macOS-arm64 -codemif build/FlipCup-32k.mif -charmif build/charmap-oficial.mif
```

No simulador, escolha **options → run until halt** e use a janela do jogo para digitar. A janela usa a posição de cada `OUTCHAR` para desenhar a tela de 40 × 30, incluindo o placar, o marcador e o copo.

## Demonstração 2 — CPU em C

```sh
make -C simple-simulator CC=clang cpu
./build/simulador build/TesteCPU.mif </dev/null
./build/simulador --trace build/TesteCPU.mif </dev/null 2>build/TesteCPU.trace
make -C simple-simulator CC=clang test
```

A saída esperada do `TesteCPU.asm` é `ABCDEFGHIJKLMNOP`, seguida de quebra de linha. O programa termina com `HALT`. O último comando também requer Python 3 e executa o teste complementar, os testes do terminal e dois lances automatizados do Flip Cup.

O executável C recebe um MIF do montador, com endereços decimais `UNS` e dados de 16 bits `BIN`. A profundidade do MIF define a RAM e o endereço inicial de `SP`. A CPU implementa o conjunto de instruções do template, com os estados `FETCH`, `DECODE`, `EXECUTE` e `EXECUTE2`.

- `INCHAR` lê um byte sem aguardar Enter e devolve 255 quando não há tecla. É possível fornecer bytes pela entrada padrão.
- `OUTCHAR` imprime o byte baixo na ordem das escritas. Com `--trace`, a posição e a palavra completa são registradas em stderr, junto com o estado da CPU após cada ciclo. A tela e as cores são desenhadas pelo simulador gráfico.
- `BREAKP` espera uma tecla quando a entrada é um terminal. Com entrada redirecionada, a execução segue. `HALT` encerra com código 0. `--limite N` encerra com código 2 após N instruções, o que permite testar o jogo, que roda em laço. Para interromper ao vivo, use **Ctrl+C**.

Os resultados da ULA são armazenados em 16 bits. `CMP` altera os bits de comparação de `FR`, e cada operação aritmética atualiza as flags que lhe correspondem. A CPU segue os códigos emitidos pelo montador 1.2 para `JDZ/CDZ` (condição 13) e `JN/CN` (14). A tabela do manual apresenta esses dois códigos na ordem inversa.

## Validação executada

macOS 26.6.2, Apple Silicon arm64, Apple Clang 21.0.0 e Python 3.14.2.

| Comando ou verificação | Resultado |
| --- | --- |
| `make -C simple-simulator clean` e `make -C simple-simulator CC=clang test jogo-grafico` | Montador e CPU compilados nativamente. MIFs de 64 Ki palavras gerados para o jogo e os testes. MIF de 32 Ki palavras gerado para o goICMCsim. |
| `./build/simulador --trace build/TesteCPU.mif </dev/null` | `ABCDEFGHIJKLMNOP` nas posições 0, 2, …, 30. `HALT` após 98 instruções. |
| `printf Z \| ./build/simulador --trace build/TesteComplementar.mif` | `ABCDE` e `HALT` após 203 instruções. Cobriu saltos tomados e não tomados, chamadas condicionais e aninhadas, retorno, pilha de registradores e `FR`, ULA, deslocamentos e entrada. |
| `make -C simple-simulator CC=clang test` | Verificou MIF inválido, limites de RAM e pilha, `BREAKP` e restauração do terminal. No jogo, a posição 5 marcou 25 pontos, subiu ao nível 2 e manteve 3 vidas. Na posição 4, o erro manteve 0 pontos e deixou 2 vidas. |
| Comparação do Assembly entregue com o original | Os arquivos são idênticos byte a byte. |

A validação também passou com AddressSanitizer e UndefinedBehaviorSanitizer na CPU em C. Os comandos abaixo repetem a validação com esses sanitizadores.

```sh
clang -std=c11 -Wall -Wextra -Wpedantic -Werror -O1 -g \
  -fsanitize=address,undefined -fno-omit-frame-pointer \
  simple-simulator/simple_simulator.c -o build/simulador-sanitizado
python3 simple-simulator/testes/valida.py build/simulador-sanitizado \
  build/TesteCPU.mif build/TesteComplementar.mif build/FlipCup.mif
```

**Conferência gráfica pendente.** O processo da versão macOS arm64 do goICMCsim foi iniciado com a imagem de 32 Ki palavras e o mapa oficial. Ainda falta confirmar visualmente o menu, as cores e a animação e jogar até as telas de vitória e fim de jogo.

## Roteiro de apresentação

1. **Jogo.** Abra o menu, mostre os dois modos e escolha o infinito. Faça um lance na posição 5 ou 9, a duas casas do centro. Mostre `BOM! 25 pontos` e a mudança de nível.
2. **Assembly.** Em `Espera`, `INCHAR` lê Espaço e a rotina guarda a tecla em `Letra`. Em `LoopJogo`, `CMP` compara a tecla com Espaço e `JEQ` encaminha para `TentaVirar`. A distância ao centro é 2. `CMP` compara 2 com 3 e marca menor em `FR`, por isso `JLE Acerto` é tomado. Em `Acertou`, `LOADI` lê `tabPontos[2]` pelo endereço em R3 e coloca 25 em R2.
3. **CPU em C.** Use o primeiro `LOAD R1, Dado` do `TesteCPU`. Em `FETCH`, a CPU lê `M[7]` para `IR` e avança `PC` para 8. Em `DECODE`, `IR` identifica `LOAD`, `M[8]` fornece o endereço 161 a `MAR` e `PC` vai a 9. Em `EXECUTE`, `MAR` endereça `M[161]` e R1 recebe `0x0042`, o caractere `B`. Mostre a saída do teste até `P`.

## Vídeo

**Link pendente.** Adicionar aqui o link do YouTube ou do Google Drive após a gravação.

## Créditos

- Eduardo Simões e colaboradores do [Processador ICMC](https://github.com/simoesusp/Processador-ICMC). O template C, o `TesteCPU.asm`, o montador 1.2 e o mapa de caracteres padrão vêm da [revisão `507ebd6`](https://github.com/simoesusp/Processador-ICMC/tree/507ebd63daef46be34f7577c54083df51e121b40). A implementação da CPU segue o [manual oficial](https://github.com/simoesusp/Processador-ICMC/blob/507ebd63daef46be34f7577c54083df51e121b40/Manual/ProcessadorICMC2.pdf). A [GPL-3.0](simple-simulator/LICENSE) acompanha os arquivos oficiais redistribuídos e seus derivados.
- [ICMC_GALAXY](https://github.com/lvcosta2704/ICMC_GALAXY) serviu de referência para a organização da entrega.
