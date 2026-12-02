; ==============================================================================
;  FLIP CUP  -  jogo em Assembly para o Processador ICMC (16 bits)
; ==============================================================================
;  MENU  (W / S escolhem, ESPACO confirma):
;     3 ACERTOS SEGUIDOS : acerte 3 vezes seguidas para vencer.
;                          Errou = a pontuacao e a sequencia voltam a zero.
;     MODO INFINITO      : jogue sem parar com 3 vidas e bata o recorde.
;                          Errou = perde 1 vida. Sem vidas = fim de jogo.
;
;  COMO JOGAR:
;     Um marcador '^' vai e volta embaixo de uma barra colorida.
;     Aperte ESPACO para virar o copo quando o marcador estiver no centro.
;
;  PONTUACAO (depende da PRECISAO = distancia do marcador ate o centro da barra):
;     distancia 0  (lima)      PERFEITO   100 pontos
;     distancia 1  (verde)     OTIMO       50 pontos
;     distancia 2  (amarelo)   BOM         25 pontos
;     mais longe   (vermelho)  ERROU
;
;  VELOCIDADE:
;     Cada acerto seguido sobe 1 NIVEL (maximo 9) e o marcador fica um pouco
;     mais rapido. Errar volta para o nivel 1.
;
;  REGRAS DE ESTILO DESTE CODIGO:
;     - O estado do jogo fica em VARIAVEIS na memoria (pontos, nivel, modo...).
;     - Toda rotina salva com PUSH o que usa e devolve com POP, entao quem
;       chama nao perde nada em r0 a r7.
;       Excecoes (devolvem um resultado): CalculaDistancia (r1) e CorDaDistancia (r2).
;
;  TELA: 40 colunas x 30 linhas.   posicao = linha * 40 + coluna
;  CORES (somadas ao codigo do caractere):
;     0 branco  256 marrom  512 verde  2048 cinza  2304 vermelho
;     2560 lima  2816 amarelo  3072 azul  3584 aqua
;
;  TELA DE JOGO (linhas):
;     0 e 29 moldura | 2 titulo | 4-5 placar (HUD) | 8-11 copo no ar
;     12-15 copo na mesa | 16-18 mesa | 22 barra | 23 marcador
;     25 mensagem | 27 ajuda
;
;  ROTINAS:
;     main ........... fluxo geral: menu -> jogo -> vitoria / fim de jogo
;     TelaMenu, TelaJogo, TelaVitoria, TelaFimDeJogo ... desenham as telas
;     EscolheModo .... le W / S / ESPACO no menu
;     MoveIndicador .. anda 1 passo com o marcador
;     CalculaDistancia, CorDaDistancia ... a ideia central da precisao
;     Acertou, TrataErro ... o que acontece depois de apertar ESPACO
;     AnimaCopo ...... animacao de 2 quadros
;     AtualizaHud, MostraMensagem ... textos que mudam durante o jogo
;     Espera, Delay, Pausa, AguardaEspaco ... tempo e teclado
;     ImprimeStr, ImprimeNumero, DesenhaCopo ... desenho basico
; ==============================================================================

jmp main

; ------------------------------------------------------------------------------
;  VARIAVEIS
; ------------------------------------------------------------------------------
Letra     : var #1     ; ultima tecla lida (255 = nenhuma tecla)
posInd    : var #1     ; posicao do marcador na barra: 0 a 14 (o centro e' 7)
dirInd    : var #1     ; direcao do marcador: 0 = para a direita, 1 = para a esquerda
pontos    : var #1     ; pontuacao da partida
acertos   : var #1     ; acertos seguidos
nivel     : var #1     ; nivel de velocidade: 1 a 9
vidas     : var #1     ; vidas que restam (so' no modo infinito)
modo      : var #1     ; 0 = 3 acertos seguidos, 1 = infinito
menuSel   : var #1     ; opcao marcada no menu: 0 ou 1
recorde   : var #1     ; melhor pontuacao do modo infinito (vale enquanto o programa roda)
distancia : var #1     ; distancia do marcador ate o centro, no ultimo ESPACO

; ------------------------------------------------------------------------------
;  TABELAS  (indexadas pela distancia ate o centro da barra)
; ------------------------------------------------------------------------------
; Cor de cada distancia (0 a 7): lima, verde, amarelo e depois vermelho
tabCor : var #8
	static tabCor + #0, #2560
	static tabCor + #1, #512
	static tabCor + #2, #2816
	static tabCor + #3, #2304
	static tabCor + #4, #2304
	static tabCor + #5, #2304
	static tabCor + #6, #2304
	static tabCor + #7, #2304

; Pontos de cada distancia que acerta (0, 1 e 2)
tabPontos : var #3
	static tabPontos + #0, #100
	static tabPontos + #1, #50
	static tabPontos + #2, #25

; ------------------------------------------------------------------------------
;  TEXTOS  (cada string termina sozinha com \0)
; ------------------------------------------------------------------------------
txtTitulo     : string "* F L I P   C U P *"
txtSeparador  : string "=================================="
txtOpcao0     : string "3 ACERTOS SEGUIDOS"
txtOpcao1     : string "MODO INFINITO"
txtDesc0      : string "Acerte 3 vezes seguidas para vencer"
txtDesc1      : string "Faca o maximo de pontos com 3 vidas"
txtTeclas     : string "W/S escolhe   ESPACO confirma"
txtRecordeMenu: string "RECORDE: 00000"

txtPontos     : string "PONTOS 00000"
txtNivel      : string "NIVEL 1"
txtAcertos    : string "ACERTOS 0/3"
txtVidas      : string "VIDAS 3"
txtRecordeHud : string "RECORDE 00000"
txtPrecisao   : string "PRECISAO"
txtAjuda      : string "ESPACO = virar o copo"

; Mensagens de resultado: todas com 24 caracteres (uma apaga a outra)
msgPerfeito   : string "  PERFEITO! 100 pontos  "
msgOtimo      : string "    OTIMO! 50 pontos    "
msgBom        : string "     BOM! 25 pontos     "
msgErrouMeta  : string " ERROU! Voltou ao zero  "
msgErrouVida  : string "  ERROU! Perdeu 1 vida  "
txtLimpa      : string "                        "

txtVenceu     : string "VOCE VENCEU!"
txtFimJogo    : string "FIM DE JOGO"
txtPontuacao  : string "PONTOS: 00000"
txtRecordeFim : string "RECORDE: 00000"
txtNovoRecorde: string "NOVO RECORDE!"
txtNota3      : string "NOTA: * * *"
txtNota2      : string "NOTA: * *  "
txtNota1      : string "NOTA: *    "
txtVoltar     : string "ESPACO = voltar ao menu"

; ------------------------------------------------------------------------------
;  DESENHOS
; ------------------------------------------------------------------------------
txtMesa       : string "========================"
txtPernas     : string " |                    | "
txtMesaMenu   : string "================================"

; Copo: sempre 4 linhas de 7 caracteres, uma logo depois da outra na memoria
; (7 caracteres + o \0 = 8 posicoes por linha)
copoEmPe0     : string "|     |"
copoEmPe1     : string "|     |"
copoEmPe2     : string " |   | "
copoEmPe3     : string " |___| "

copoVirado0   : string "  ___  "
copoVirado1   : string " |   | "
copoVirado2   : string "|     |"
copoVirado3   : string "|     |"

copoApagado0  : string "       "
copoApagado1  : string "       "
copoApagado2  : string "       "
copoApagado3  : string "       "


; ==============================================================================
;  PROGRAMA PRINCIPAL
; ==============================================================================
main:
	loadn r0, #0
	store recorde, r0           ; o recorde comeca em 0 (so' aqui, uma vez)
	store menuSel, r0           ; menu comeca na primeira opcao

Menu:
	call TelaMenu
	call EscolheModo            ; fica aqui ate escolher e apertar ESPACO
	call IniciaJogo
	call TelaJogo

LoopJogo:
	call Delay                  ; espera um instante e guarda a tecla em Letra
	load r0, Letra
	loadn r1, #' '
	cmp r0, r1
	jeq TentaVirar              ; apertou ESPACO -> tenta virar o copo
	call MoveIndicador          ; senao, so' move o marcador um passo
	jmp LoopJogo

; ---- O jogador apertou ESPACO: quao perto do centro esta o marcador? --------
; distancia 0, 1 ou 2 = acertou.   3 ou mais = errou.
TentaVirar:
	load r0, posInd
	call CalculaDistancia       ; r1 = distancia ate o centro
	store distancia, r1
	loadn r2, #3
	cmp r1, r2
	jle Acerto                  ; distancia < 3
	jmp Errou

Acerto:
	call Acertou
	load r0, modo
	loadn r1, #0
	cmp r0, r1
	jne ProximaRodada           ; modo infinito: nunca "vence", so' continua
	load r0, acertos
	loadn r1, #3
	cmp r0, r1
	jeq Vitoria                 ; 3 acertos seguidos -> ganhou
ProximaRodada:
	call PreparaProximaRodada
	jmp LoopJogo

Errou:
	call TrataErro
	load r0, modo
	loadn r1, #1
	cmp r0, r1
	jne ProximaRodada           ; modo 3 acertos: so' recomeca
	load r0, vidas
	loadn r1, #0
	cmp r0, r1
	jeq GameOver                ; modo infinito sem vidas -> fim de jogo
	jmp ProximaRodada

Vitoria:
	call TelaVitoria
	call AguardaEspaco
	jmp Menu                    ; ESPACO -> volta para o menu

GameOver:
	call TelaFimDeJogo
	call AguardaEspaco
	jmp Menu


; ==============================================================================
;  REGRAS DO JOGO
; ==============================================================================

; ---- Zera o estado para uma partida nova -----------------------------------
IniciaJogo:
	push r0
	loadn r0, #0
	store pontos, r0
	store acertos, r0
	store posInd, r0            ; marcador comeca na posicao 0
	store dirInd, r0            ; indo para a direita
	loadn r0, #1
	store nivel, r0
	loadn r0, #3
	store vidas, r0
	pop r0
	rts

; ---- Distancia ate o centro da barra:  |posicao - 7| -------------------------
;  r0 = posicao (0 a 14)      DEVOLVE r1 = distancia (0 a 7)
CalculaDistancia:
	push r2
	loadn r2, #7                ; o centro da barra e' a posicao 7
	cmp r0, r2
	jle CalculaDistancia_Esq    ; posicao < 7: esta' a esquerda do centro
	sub r1, r0, r2              ; direita (ou centro): distancia = posicao - 7
	jmp CalculaDistancia_Fim
CalculaDistancia_Esq:
	sub r1, r2, r0              ; esquerda: distancia = 7 - posicao
CalculaDistancia_Fim:
	pop r2
	rts

; ---- Cor de uma distancia (tabela tabCor) -----------------------------------
;  r1 = distancia (0 a 7)     DEVOLVE r2 = cor
CorDaDistancia:
	push r3
	loadn r3, #tabCor
	add r3, r3, r1              ; endereco = tabCor + distancia
	loadi r2, r3                ; r2 = conteudo desse endereco
	pop r3
	rts

; ---- Acertou: soma os pontos da precisao, sobe o nivel e anima o copo -------
Acertou:
	push r0
	push r1
	push r2
	push r3

	load r1, distancia
	loadn r3, #tabPontos
	add r3, r3, r1
	loadi r2, r3                ; r2 = pontos desta jogada (tabPontos[distancia])
	load r0, pontos
	add r0, r0, r2
	store pontos, r0

	load r0, acertos
	inc r0
	store acertos, r0

	load r0, nivel
	loadn r1, #9
	cmp r0, r1
	jeq Acertou_Animacao        ; ja' esta no nivel maximo (9)
	inc r0
	store nivel, r0             ; sobe 1 nivel: o marcador fica mais rapido

Acertou_Animacao:
	call AnimaCopo
	call AtualizaHud
	call MensagemDoAcerto
	call Pausa

	pop r3
	pop r2
	pop r1
	pop r0
	rts

; ---- Errou: quebra a sequencia (e perde pontos ou uma vida) ----------------
TrataErro:
	push r0
	push r1
	push r2

	loadn r0, #0
	store acertos, r0
	loadn r0, #1
	store nivel, r0             ; volta para a velocidade inicial

	load r0, modo
	loadn r1, #0
	cmp r0, r1
	jne TrataErro_Infinito

	loadn r0, #0                ; modo 3 acertos: a pontuacao volta a zero
	store pontos, r0
	loadn r1, #msgErrouMeta
	jmp TrataErro_Mostra

TrataErro_Infinito:
	load r0, vidas              ; modo infinito: perde 1 vida
	dec r0
	store vidas, r0
	loadn r1, #msgErrouVida

TrataErro_Mostra:
	call AtualizaHud
	loadn r2, #2304             ; vermelho
	call MostraMensagem
	call Pausa

	pop r2
	pop r1
	pop r0
	rts

; ---- Volta o copo em pe e limpa a mensagem para a proxima tentativa --------
PreparaProximaRodada:
	call ApagaCopoMesa
	call CopoEmPe
	call LimpaMensagem
	rts

; ---- Anda um passo com o marcador, de 0 a 14 e de volta ---------------------
MoveIndicador:
	push r0
	push r1
	push r2

	call ApagaMarcador          ; apaga o '^' da posicao antiga

	load r0, posInd
	load r1, dirInd
	loadn r2, #0
	cmp r1, r2
	jne MoveIndicador_Esquerda  ; dirInd diferente de 0 -> vai para a esquerda

	; indo para a direita
	inc r0
	loadn r2, #14               ; ultima posicao da barra
	cmp r0, r2
	jne MoveIndicador_Fim
	loadn r1, #1                ; chegou no fim: passa a ir para a esquerda
	store dirInd, r1
	jmp MoveIndicador_Fim

MoveIndicador_Esquerda:
	dec r0
	loadn r2, #0
	cmp r0, r2
	jne MoveIndicador_Fim
	loadn r1, #0                ; chegou no inicio: passa a ir para a direita
	store dirInd, r1

MoveIndicador_Fim:
	store posInd, r0
	call DesenhaMarcador        ; desenha o '^' na posicao nova

	pop r2
	pop r1
	pop r0
	rts


; ==============================================================================
;  MENU
; ==============================================================================

TelaMenu:
	push r0
	push r1
	push r2

	call ApagaTela
	call DesenhaMoldura

	loadn r0, #83               ; faixa do titulo: linha 2, coluna 3
	loadn r1, #txtSeparador
	loadn r2, #2048             ; cinza
	call ImprimeStr
	loadn r0, #163              ; linha 4
	call ImprimeStr
	loadn r0, #130              ; titulo: linha 3, coluna 10
	loadn r1, #txtTitulo
	loadn r2, #2816             ; amarelo
	call ImprimeStr

	loadn r0, #246              ; 3 copos virados (linha 6, coluna 6)
	loadn r2, #2304             ; vermelho
	call TresCoposVirados
	loadn r0, #256              ; o do meio fica em pe (linha 6, coluna 16)
	loadn r1, #copoEmPe0
	call DesenhaCopo
	loadn r0, #404              ; mesa: linha 10, coluna 4
	loadn r1, #txtMesaMenu
	loadn r2, #256              ; marrom
	call ImprimeStr

	call DesenhaOpcoes

	loadn r0, #845              ; teclas: linha 21, coluna 5
	loadn r1, #txtTeclas
	loadn r2, #2048
	call ImprimeStr

	loadn r0, #973              ; recorde: linha 24, coluna 13
	loadn r1, #txtRecordeMenu
	loadn r2, #0
	call ImprimeStr
	load r0, recorde
	loadn r1, #982              ; posicao do numero (coluna 22)
	call ImprimeNumero

	pop r2
	pop r1
	pop r0
	rts

; ---- Desenha as duas opcoes (a marcada fica amarela, com '>') e a descricao -
DesenhaOpcoes:
	push r0
	push r1
	push r2
	push r3
	push r4

	loadn r0, #529              ; opcao 0: linha 13, coluna 9
	loadn r1, #txtOpcao0
	loadn r3, #0
	call DesenhaOpcao
	loadn r0, #609              ; opcao 1: linha 15, coluna 9
	loadn r1, #txtOpcao1
	loadn r3, #1
	call DesenhaOpcao

	loadn r0, #682              ; descricao: linha 17, coluna 2
	loadn r2, #2048             ; cinza
	loadn r1, #txtDesc0
	load r3, menuSel
	loadn r4, #0
	cmp r3, r4
	jeq DesenhaOpcoes_Texto
	loadn r1, #txtDesc1
DesenhaOpcoes_Texto:
	call ImprimeStr

	pop r4
	pop r3
	pop r2
	pop r1
	pop r0
	rts

;  r0 = posicao do cursor   r1 = texto   r3 = numero desta opcao (0 ou 1)
DesenhaOpcao:
	push r0
	push r2
	push r4
	push r5

	load r4, menuSel
	loadn r2, #2048             ; cinza (opcao NAO marcada)
	loadn r5, #' '              ; sem cursor
	cmp r4, r3
	jne DesenhaOpcao_Desenha
	loadn r2, #2816             ; amarelo (opcao marcada)
	loadn r5, #62               ; cursor: 62 = '>'
DesenhaOpcao_Desenha:
	add r5, r5, r2
	outchar r5, r0              ; cursor
	loadn r4, #2
	add r0, r0, r4              ; texto 2 colunas depois do cursor
	call ImprimeStr

	pop r5
	pop r4
	pop r2
	pop r0
	rts

; ---- Le o teclado no menu: W sobe, S desce, ESPACO confirma ---------------
EscolheModo:
	push r0
	push r1

EscolheModo_Loop:
	inchar r0
	loadn r1, #'w'
	cmp r0, r1
	jeq EscolheModo_Cima
	loadn r1, #'s'
	cmp r0, r1
	jeq EscolheModo_Baixo
	loadn r1, #' '
	cmp r0, r1
	jne EscolheModo_Loop        ; qualquer outra tecla: ignora

	call EsperaSoltar           ; ESPACO: espera soltar e confirma
	load r0, menuSel
	store modo, r0
	pop r1
	pop r0
	rts

EscolheModo_Cima:
	loadn r0, #0
	store menuSel, r0
	call DesenhaOpcoes
	jmp EscolheModo_Loop

EscolheModo_Baixo:
	loadn r0, #1
	store menuSel, r0
	call DesenhaOpcoes
	jmp EscolheModo_Loop


; ==============================================================================
;  TELA DE JOGO
; ==============================================================================

TelaJogo:
	push r0
	push r1
	push r2

	call ApagaTela
	call DesenhaMoldura

	loadn r0, #90               ; titulo: linha 2, coluna 10
	loadn r1, #txtTitulo
	loadn r2, #2816             ; amarelo
	call ImprimeStr
	loadn r0, #123              ; faixa cinza: linha 3
	loadn r1, #txtSeparador
	loadn r2, #2048
	call ImprimeStr
	loadn r0, #243              ; faixa cinza: linha 6
	call ImprimeStr

	; ---- placar (HUD): linhas 4 e 5 ----
	loadn r2, #0                ; branco
	loadn r0, #164
	loadn r1, #txtPontos
	call ImprimeStr
	loadn r0, #188
	loadn r1, #txtNivel
	call ImprimeStr

	load r0, modo
	loadn r1, #0
	cmp r0, r1
	jne TelaJogo_HudInfinito
	loadn r0, #204              ; modo 3 acertos: "ACERTOS 0/3"
	loadn r1, #txtAcertos
	call ImprimeStr
	jmp TelaJogo_HudFim
TelaJogo_HudInfinito:
	loadn r0, #204              ; modo infinito: vidas e recorde
	loadn r1, #txtVidas
	call ImprimeStr
	loadn r0, #224
	loadn r1, #txtRecordeHud
	call ImprimeStr
TelaJogo_HudFim:

	; ---- mesa ----
	loadn r2, #256              ; marrom
	loadn r0, #648              ; tampo: linha 16, coluna 8
	loadn r1, #txtMesa
	call ImprimeStr
	loadn r0, #688              ; pernas: linhas 17 e 18
	loadn r1, #txtPernas
	call ImprimeStr
	loadn r0, #728
	call ImprimeStr

	; ---- barra de precisao ----
	loadn r0, #816              ; "PRECISAO": linha 20, coluna 16
	loadn r1, #txtPrecisao
	loadn r2, #2048
	call ImprimeStr
	call DesenhaBarra

	loadn r0, #1089             ; ajuda: linha 27, coluna 9
	loadn r1, #txtAjuda
	loadn r2, #2048
	call ImprimeStr

	call CopoEmPe
	call DesenhaMarcador
	call AtualizaHud

	pop r2
	pop r1
	pop r0
	rts

; ---- Barra de precisao: 15 caracteres, cada um colorido pela distancia ------
;  lima no centro, verde, amarelo e vermelho nas pontas (a mesma tabela dos pontos)
DesenhaBarra:
	push r0
	push r1
	push r2
	push r3
	push r4
	push r5

	loadn r0, #0                ; r0 = posicao na barra (0 a 14)
	loadn r3, #15
	loadn r4, #892              ; linha 22, coluna 12 (posicao 0 da barra)
DesenhaBarra_Loop:
	call CalculaDistancia       ; r1 = distancia ate o centro
	call CorDaDistancia         ; r2 = cor dessa distancia
	loadn r5, #35               ; 35 = '#'
	add r5, r5, r2              ; caractere + cor
	add r1, r4, r0              ; posicao na tela
	outchar r5, r1
	inc r0
	cmp r0, r3
	jne DesenhaBarra_Loop

	pop r5
	pop r4
	pop r3
	pop r2
	pop r1
	pop r0
	rts

; ---- Atualiza os numeros do placar (pontos, nivel e acertos/vidas/recorde) -
AtualizaHud:
	push r0
	push r1

	load r0, pontos
	loadn r1, #171              ; linha 4, coluna 11
	call ImprimeNumero
	load r0, nivel
	loadn r1, #194              ; linha 4, coluna 34
	call ImprimeDigito

	load r0, modo
	loadn r1, #0
	cmp r0, r1
	jne AtualizaHud_Infinito
	load r0, acertos            ; modo 3 acertos
	loadn r1, #212              ; linha 5, coluna 12
	call ImprimeDigito
	jmp AtualizaHud_Fim
AtualizaHud_Infinito:
	load r0, vidas              ; modo infinito
	loadn r1, #210              ; linha 5, coluna 10
	call ImprimeDigito
	load r0, recorde
	loadn r1, #232              ; linha 5, coluna 32
	call ImprimeNumero
AtualizaHud_Fim:

	pop r1
	pop r0
	rts


; ==============================================================================
;  TELAS FINAIS
; ==============================================================================

TelaVitoria:
	push r0
	push r1
	push r2
	push r3

	call ApagaTela
	call DesenhaMoldura

	loadn r1, #txtSeparador
	loadn r2, #2048
	loadn r0, #123              ; faixas: linhas 3 e 5
	call ImprimeStr
	loadn r0, #203
	call ImprimeStr
	loadn r0, #174              ; titulo: linha 4, coluna 14
	loadn r1, #txtVenceu
	loadn r2, #2560             ; lima
	call ImprimeStr

	loadn r0, #326              ; 3 copos virados: linha 8, coluna 6
	loadn r2, #512              ; verde
	call TresCoposVirados
	loadn r0, #484              ; mesa: linha 12, coluna 4
	loadn r1, #txtMesaMenu
	loadn r2, #256
	call ImprimeStr

	loadn r0, #613              ; pontos: linha 15, coluna 13
	loadn r1, #txtPontuacao
	loadn r2, #0
	call ImprimeStr
	load r0, pontos
	loadn r1, #621              ; posicao do numero (coluna 21)
	call ImprimeNumero

	; nota: 3 estrelas com 250 ou mais, 2 com 150 ou mais, senao 1
	load r0, pontos
	loadn r1, #txtNota3
	loadn r3, #249
	cmp r0, r3
	jgr TelaVitoria_Nota        ; pontos > 249
	loadn r1, #txtNota2
	loadn r3, #149
	cmp r0, r3
	jgr TelaVitoria_Nota        ; pontos > 149
	loadn r1, #txtNota1
TelaVitoria_Nota:
	loadn r0, #694              ; linha 17, coluna 14
	loadn r2, #2816             ; amarelo
	call ImprimeStr

	loadn r0, #848              ; linha 21, coluna 8
	loadn r1, #txtVoltar
	loadn r2, #2048
	call ImprimeStr

	pop r3
	pop r2
	pop r1
	pop r0
	rts

TelaFimDeJogo:
	push r0
	push r1
	push r2

	call ApagaTela
	call DesenhaMoldura

	loadn r1, #txtSeparador
	loadn r2, #2048
	loadn r0, #123              ; faixas: linhas 3 e 5
	call ImprimeStr
	loadn r0, #203
	call ImprimeStr
	loadn r0, #174              ; titulo: linha 4, coluna 14
	loadn r1, #txtFimJogo
	loadn r2, #2304             ; vermelho
	call ImprimeStr

	loadn r0, #326              ; 3 copos virados: linha 8, coluna 6
	call TresCoposVirados
	loadn r0, #484              ; mesa
	loadn r1, #txtMesaMenu
	loadn r2, #256
	call ImprimeStr

	loadn r0, #613              ; pontos: linha 15, coluna 13
	loadn r1, #txtPontuacao
	loadn r2, #0
	call ImprimeStr
	load r0, pontos
	loadn r1, #621
	call ImprimeNumero

	; bateu o recorde?  (so' se pontos for MAIOR que o recorde)
	load r0, pontos
	load r1, recorde
	cmp r0, r1
	jgr TelaFimDeJogo_Novo
	jmp TelaFimDeJogo_Recorde
TelaFimDeJogo_Novo:
	store recorde, r0           ; guarda o novo recorde
	loadn r0, #773              ; "NOVO RECORDE!": linha 19, coluna 13
	loadn r1, #txtNovoRecorde
	loadn r2, #2816             ; amarelo
	call ImprimeStr

TelaFimDeJogo_Recorde:
	loadn r0, #693              ; recorde: linha 17, coluna 13
	loadn r1, #txtRecordeFim
	loadn r2, #0
	call ImprimeStr
	load r0, recorde
	loadn r1, #702              ; posicao do numero (coluna 22)
	call ImprimeNumero

	loadn r0, #848              ; linha 21, coluna 8
	loadn r1, #txtVoltar
	loadn r2, #2048
	call ImprimeStr

	pop r2
	pop r1
	pop r0
	rts


; ==============================================================================
;  COPO  (cada rotina so' escolhe posicao, desenho e cor para DesenhaCopo)
; ==============================================================================

CopoEmPe:                       ; copo vermelho em pe sobre a mesa (linha 12, coluna 16)
	push r0
	push r1
	push r2
	loadn r0, #496
	loadn r1, #copoEmPe0
	loadn r2, #2304             ; vermelho
	call DesenhaCopo
	pop r2
	pop r1
	pop r0
	rts

CopoViradoAr:                   ; QUADRO 1 da animacao: copo virado no ar (linha 8)
	push r0
	push r1
	push r2
	loadn r0, #336
	loadn r1, #copoVirado0
	loadn r2, #2304             ; vermelho
	call DesenhaCopo
	pop r2
	pop r1
	pop r0
	rts

CopoViradoMesa:                 ; QUADRO 2: pousa virado na mesa, na cor da precisao
	push r0
	push r1
	push r2
	push r3
	push r4
	load r3, distancia
	loadn r4, #tabCor
	add r4, r4, r3
	loadi r2, r4                ; r2 = tabCor[distancia]  (lima, verde ou amarelo)
	loadn r0, #496
	loadn r1, #copoVirado0
	call DesenhaCopo
	pop r4
	pop r3
	pop r2
	pop r1
	pop r0
	rts

ApagaCopoMesa:                  ; apaga a area do copo sobre a mesa
	push r0
	push r1
	push r2
	loadn r0, #496
	loadn r1, #copoApagado0
	loadn r2, #0
	call DesenhaCopo
	pop r2
	pop r1
	pop r0
	rts

ApagaCopoAr:                    ; apaga a area do copo no ar
	push r0
	push r1
	push r2
	loadn r0, #336
	loadn r1, #copoApagado0
	loadn r2, #0
	call DesenhaCopo
	pop r2
	pop r1
	pop r0
	rts

; ---- Animacao do copo: so' 2 quadros, sem fisica ---------------------------
AnimaCopo:
	call ApagaCopoMesa          ; o copo sai da mesa...
	call CopoViradoAr           ; QUADRO 1: copo virado no ar
	call Pausa
	call ApagaCopoAr
	call CopoViradoMesa         ; QUADRO 2: copo pousa virado na mesa
	rts

; ---- Tres copos virados lado a lado (menu e telas finais) -------------------
;  r0 = posicao do copo da esquerda   r2 = cor
TresCoposVirados:
	push r0
	push r1
	push r3
	loadn r1, #copoVirado0
	loadn r3, #10
	call DesenhaCopo            ; copo da esquerda
	add r0, r0, r3              ; 10 colunas para a direita
	call DesenhaCopo            ; copo do meio
	loadn r3, #11
	add r0, r0, r3              ; mais 11 colunas
	call DesenhaCopo            ; copo da direita
	pop r3
	pop r1
	pop r0
	rts


; ==============================================================================
;  MARCADOR  (o '^' embaixo da barra: coluna = 12 + posInd, linha 23)
; ==============================================================================

DesenhaMarcador:
	push r0
	push r1
	push r2
	load r0, posInd
	loadn r1, #932              ; linha 23, coluna 12  (posInd = 0)
	add r1, r1, r0              ; r1 = posicao do marcador na tela
	loadn r0, #'^'
	loadn r2, #2816             ; amarelo
	add r0, r0, r2              ; caractere + cor
	outchar r0, r1
	pop r2
	pop r1
	pop r0
	rts

ApagaMarcador:
	push r0
	push r1
	load r0, posInd
	loadn r1, #932
	add r1, r1, r0
	loadn r0, #' '
	outchar r0, r1
	pop r1
	pop r0
	rts


; ==============================================================================
;  TEXTOS QUE MUDAM DURANTE O JOGO
; ==============================================================================

; ---- Mensagem do acerto: PERFEITO, OTIMO ou BOM, na cor da precisao ---------
MensagemDoAcerto:
	push r0
	push r1
	push r2
	push r3

	load r1, distancia
	call CorDaDistancia         ; r2 = cor
	load r0, distancia
	loadn r1, #msgPerfeito
	loadn r3, #0
	cmp r0, r3
	jeq MensagemDoAcerto_Mostra ; distancia 0
	loadn r1, #msgOtimo
	loadn r3, #1
	cmp r0, r3
	jeq MensagemDoAcerto_Mostra ; distancia 1
	loadn r1, #msgBom           ; distancia 2
MensagemDoAcerto_Mostra:
	call MostraMensagem

	pop r3
	pop r2
	pop r1
	pop r0
	rts

MostraMensagem:                 ; r1 = texto, r2 = cor  (linha 25, coluna 8)
	push r0
	loadn r0, #1008
	call ImprimeStr
	pop r0
	rts

LimpaMensagem:
	push r1
	push r2
	loadn r1, #txtLimpa
	loadn r2, #0
	call MostraMensagem
	pop r2
	pop r1
	rts


; ==============================================================================
;  TEMPO E TECLADO
; ==============================================================================

; ---- Espera: fica parado lendo o teclado -----------------------------------
;  r0 = quantas repeticoes esperar (cada uma = 300 leituras do teclado)
;  Se uma tecla for apertada durante a espera, ela fica guardada em Letra.
;  Se nenhuma for apertada, Letra fica com 255.
Espera:
	push r0
	push r1
	push r2
	push r3

	loadn r3, #255
	store Letra, r3             ; comeca sem nenhuma tecla

Espera_Externo:
	loadn r1, #300
Espera_Interno:
	inchar r2                   ; le o teclado (255 = nada apertado)
	cmp r2, r3
	jeq Espera_SemTecla
	store Letra, r2             ; guarda a tecla apertada
Espera_SemTecla:
	dec r1
	jnz Espera_Interno
	dec r0
	jnz Espera_Externo

	pop r3
	pop r2
	pop r1
	pop r0
	rts

; ---- Delay: o tempo de UM PASSO do marcador ---------------------------------
;  Quanto maior o nivel, menos repeticoes: nivel 1 espera 14, nivel 9 espera 6.
;  Para mudar a velocidade geral, mude o 15 (maior = mais lento).
Delay:
	push r0
	push r1
	load r0, nivel
	loadn r1, #15
	sub r0, r1, r0              ; r0 = 15 - nivel
	call Espera
	pop r1
	pop r0
	rts

; ---- Pausa: espera um tempo fixo (nao depende do nivel) ---------------------
Pausa:
	push r0
	loadn r0, #30
	call Espera
	pop r0
	rts

; ---- Espera soltar a tecla (255 = nenhuma tecla) ----------------------------
EsperaSoltar:
	push r0
	push r1
	loadn r1, #255
EsperaSoltar_Loop:
	inchar r0
	cmp r0, r1
	jne EsperaSoltar_Loop
	pop r1
	pop r0
	rts

; ---- Fica esperando ate o jogador apertar ESPACO e soltar -------------------
AguardaEspaco:
	push r0
	push r1
	loadn r1, #' '
AguardaEspaco_Loop:
	inchar r0
	cmp r0, r1
	jne AguardaEspaco_Loop      ; ignora qualquer tecla que nao seja ESPACO
	call EsperaSoltar
	pop r1
	pop r0
	rts


; ==============================================================================
;  DESENHO BASICO
; ==============================================================================

; ---- ImprimeStr: escreve um texto na tela -----------------------------------
;  r0 = posicao do primeiro caractere   r1 = endereco do texto   r2 = cor
ImprimeStr:
	push r0
	push r1
	push r2
	push r3
	push r4

	loadn r3, #'\0'             ; fim do texto
ImprimeStr_Loop:
	loadi r4, r1                ; r4 = caractere atual
	cmp r4, r3
	jeq ImprimeStr_Sai
	add r4, r2, r4              ; caractere + cor
	outchar r4, r0
	inc r0
	inc r1
	jmp ImprimeStr_Loop
ImprimeStr_Sai:
	pop r4
	pop r3
	pop r2
	pop r1
	pop r0
	rts

; ---- ImprimeDigito: escreve um algarismo (0 a 9) em amarelo ----------------
;  r0 = valor   r1 = posicao na tela
ImprimeDigito:
	push r0
	push r2
	loadn r2, #'0'
	add r0, r0, r2              ; numero -> caractere do algarismo
	loadn r2, #2816             ; amarelo
	add r0, r0, r2
	outchar r0, r1
	pop r2
	pop r0
	rts

; ---- ImprimeNumero: escreve um numero com 5 algarismos, em amarelo ----------
;  r0 = numero   r1 = posicao do primeiro algarismo
;  Para cada casa: algarismo = numero / divisor,  resto = numero MOD divisor
ImprimeNumero:
	push r0
	push r1
	push r2
	push r3
	push r4
	push r5
	push r6

	loadn r2, #10000            ; divisor: comeca na casa das dezenas de milhar
	loadn r4, #10
	loadn r5, #5                ; 5 algarismos
	loadn r6, #'0'
	loadn r3, #2816             ; amarelo
	add r6, r6, r3              ; r6 = '0' + cor
ImprimeNumero_Loop:
	div r3, r0, r2              ; r3 = algarismo
	mod r0, r0, r2              ; r0 = o que sobrou
	add r3, r3, r6              ; algarismo -> caractere colorido
	outchar r3, r1
	inc r1
	div r2, r2, r4              ; divisor = divisor / 10
	dec r5
	jnz ImprimeNumero_Loop

	pop r6
	pop r5
	pop r4
	pop r3
	pop r2
	pop r1
	pop r0
	rts

; ---- DesenhaCopo: desenha 4 linhas de 7 caracteres --------------------------
;  r0 = posicao do canto superior esquerdo   r1 = endereco da 1a linha   r2 = cor
DesenhaCopo:
	push r0
	push r1
	push r3
	push r4
	push r5

	loadn r3, #40               ; descer uma linha na tela
	loadn r4, #8                ; proxima linha do desenho na memoria (7 + \0)
	loadn r5, #4                ; o copo tem 4 linhas
DesenhaCopo_Loop:
	call ImprimeStr
	add r0, r0, r3
	add r1, r1, r4
	dec r5
	jnz DesenhaCopo_Loop

	pop r5
	pop r4
	pop r3
	pop r1
	pop r0
	rts

; ---- ApagaTela: preenche as 1200 posicoes com espaco ------------------------
ApagaTela:
	push r0
	push r1
	loadn r0, #1200
	loadn r1, #' '
ApagaTela_Loop:
	dec r0
	outchar r1, r0
	jnz ApagaTela_Loop
	pop r1
	pop r0
	rts

; ---- DesenhaMoldura: borda de '*' azul em volta da tela ---------------------
DesenhaMoldura:
	push r0
	push r1
	push r2
	push r3
	push r4
	push r5

	loadn r0, #'*'
	loadn r1, #3072             ; azul
	add r0, r0, r1              ; r0 = caractere colorido

	; linha de cima e linha de baixo (colunas 0 a 39)
	loadn r1, #0                ; coluna
	loadn r2, #1160             ; posicao onde comeca a ultima linha
	loadn r3, #40
DesenhaMoldura_Horizontal:
	outchar r0, r1              ; linha de cima
	add r4, r1, r2
	outchar r0, r4              ; linha de baixo
	inc r1
	cmp r1, r3
	jne DesenhaMoldura_Horizontal

	; lados esquerdo e direito (linhas 1 a 28)
	loadn r1, #40               ; comeca na linha 1
	loadn r3, #39               ; distancia ate a coluna da direita
	loadn r5, #40               ; descer uma linha
DesenhaMoldura_Vertical:
	outchar r0, r1              ; coluna da esquerda
	add r4, r1, r3
	outchar r0, r4              ; coluna da direita
	add r1, r1, r5
	cmp r1, r2                  ; chegou na ultima linha (1160)?
	jne DesenhaMoldura_Vertical

	pop r5
	pop r4
	pop r3
	pop r2
	pop r1
	pop r0
	rts
