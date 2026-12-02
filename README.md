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

### Windows x64

#### 1. Jogar com os arquivos prontos

Abra a release **v1.0** do goICMCsim e, na lista **Assets**, baixe `goICMCsim-windows-amd64.exe`. Esse é o simulador gráfico que executa o jogo. [Releases oficiais do goICMCsim](https://github.com/lucasgpulcinelli/goICMCsim/releases) · [Download do .exe para Windows x64](https://github.com/lucasgpulcinelli/goICMCsim/releases/download/v1.0/goICMCsim-windows-amd64.exe)

Separe dois arquivos `.mif` em uma pasta fácil de localizar, como **Downloads**. O repositório distribui o código-fonte. Você pode pedir os dois arquivos prontos ao grupo ou seguir o [passo 2](#2-gerar-os-arquivos-a-partir-do-repositório).

- `FlipCup-32k.mif` contém o jogo já montado, no tamanho aceito pelo simulador.
- `charmap-oficial.mif` define os caracteres da tela. Você também pode baixar o mapa do Processador ICMC e salvá-lo com esse nome. [Mapa de caracteres oficial](https://raw.githubusercontent.com/simoesusp/Processador-ICMC/507ebd63daef46be34f7577c54083df51e121b40/Simple_Simulator/charmap.mif)

**Na interface gráfica do Windows**

1. No Explorador de Arquivos, dê dois cliques em `goICMCsim-windows-amd64.exe`.
2. No simulador, escolha **file → open code MIF** e abra `FlipCup-32k.mif`.
3. Escolha **file → open char MIF** e abra `charmap-oficial.mif`.
4. Escolha **options → run until halt** para iniciar o jogo.
5. Com a janela do simulador em foco, use **W** e **S** para escolher o modo no menu. O jogo lê `w` e `s` minúsculos, então digite sem Shift e com Caps Lock desligado. Pressione **Espaço** para confirmar e, durante a partida, para virar o copo perto do centro da barra.

#### 2. Gerar os arquivos a partir do repositório

**No PowerShell como administrador**, se ainda precisar instalar o WSL, rode o comando abaixo e reinicie o computador quando solicitado. [Guia oficial de instalação do WSL](https://learn.microsoft.com/pt-br/windows/wsl/install)

```powershell
wsl --install -d Ubuntu
```

**No Ubuntu via WSL**, abra **Ubuntu** pelo menu Iniciar do Windows. Na primeira abertura, siga as instruções para criar seu usuário Linux. No terminal do Ubuntu, instale o GCC, os cabeçalhos da biblioteca C, o Make e o Awk usados na montagem, além das ferramentas para clonar e baixar o mapa.

```bash
sudo apt update
sudo apt install gcc libc6-dev make gawk git gh curl ca-certificates
```

Ainda no Ubuntu, execute o login abaixo e conclua a autenticação no navegador com uma conta do GitHub autorizada no repositório privado. [Repositório Flip Cup](https://github.com/gccury/flipcup-icmc)

```bash
gh auth login --hostname github.com --git-protocol https --web
```

Volte ao terminal do Ubuntu, clone o projeto e execute a montagem. Em seguida, baixe o mapa oficial na pasta de saída.

```bash
cd ~
gh repo clone gccury/flipcup-icmc
cd flipcup-icmc
make -C simple-simulator CC=gcc jogo-grafico
curl -fL 'https://raw.githubusercontent.com/simoesusp/Processador-ICMC/507ebd63daef46be34f7577c54083df51e121b40/Simple_Simulator/charmap.mif' \
  -o build/charmap-oficial.mif
```

O Makefile gera `build/FlipCup.mif` e `build/FlipCup-32k.mif`. O comando `curl` salva `build/charmap-oficial.mif`. Para o goICMCsim v1.0, use a imagem `FlipCup-32k.mif`, de 32 Ki palavras.

Ainda no Ubuntu e a partir da raiz do repositório, abra a pasta de saída no Explorador do Windows.

```bash
cd build
explorer.exe .
```

No Explorador, copie `FlipCup-32k.mif` e `charmap-oficial.mif` para **Downloads**. Depois, abra o `.exe` e carregue os arquivos como no [passo 1](#1-jogar-com-os-arquivos-prontos).

**Validação.** O procedimento foi conferido com o Makefile e a release oficial. A geração da imagem e o download do mapa foram verificados no macOS. A execução completa no Windows x64, incluindo o WSL e o simulador gráfico, ainda precisa ser testada.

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

