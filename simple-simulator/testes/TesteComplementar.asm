; Cada grupo imprime uma letra ao passar. Qualquer falha imprime X e para.
loadn r7, #0
nop
breakp

; Menor estrito, igualdade, maior e os dois testes inclusivos.
loadn r0, #2
loadn r1, #3
cmp r0, r1
jgr Falha
jeq Falha
jeg Falha
jle Menor
jmp Falha
Menor:
jel MenorIgual
jmp Falha
MenorIgual:
cmp r1, r1
jne Falha
jle Falha
jgr Falha
jeg Igual
jmp Falha
Igual:
jel Igual2
jmp Falha
Igual2:
cmp r1, r0
jel Falha
jle Falha
jne Maior
jmp Falha
Maior:
jeg MaiorIgual
jmp Falha
MaiorIgual:
loadn r6, #'A'
outchar r6, r7

; SP, chamadas condicionais, retorno aninhado e LIFO de Rx e FR.
mov r5, sp
loadn r4, #40001
mov sp, r4
mov r3, sp
cmp r3, r4
jne Falha
; LOADN SP, #40000. O montador 1.2 só oferece LOADN com Rx no mnemônico.
InsLoadSP: var #1
static InsLoadSP + #0, #57345
ImediatoSP: var #1
static ImediatoSP + #0, #40000
loadn r4, #40000
mov r3, sp
cmp r3, r4
jne Falha
loadn r1, #19
loadn r2, #23
setc
cmp r1, r2
cgr Falha
ceq Falha
cle Aninhada
jnc Falha
jgr Falha
jeq Falha
loadn r3, #42
cmp r0, r3
jne Falha
mov r3, sp
cmp r3, r4
jne Falha
mov sp, r5
loadn r6, #'B'
outchar r6, r7
jmp FimPilha

Aninhada:
push fr
push r1
push r2
clearc
cmp r2, r1
call Soma
pop r3
cmp r3, r2
jne Falha
pop r3
cmp r3, r1
jne Falha
pop fr
rts
Soma:
add r0, r1, r2
rts
FimPilha:

; Carry, negativo, overflow, divisão e módulo por zero.
loadn r0, #65535
loadn r1, #1
add r2, r0, r1
jnz Falha
jnc Falha
addc r2, r1, r1
jc Falha
loadn r3, #3
cmp r2, r3
jne Falha
setc
subc r2, r0, r0
cmp r2, r1
jne Falha
sub r2, r1, r3
jdz Falha
jn Negativo
jmp Falha
Negativo:
cn Retorna
loadn r3, #65534
cmp r2, r3
jne Falha
sub r2, r1, r1
jn Falha
jnz Falha
loadn r0, #32768
loadn r1, #2
mul r2, r0, r1
jno Falha
jnz Falha
cov Retorna
mul r2, r1, r1
jov Falha
loadn r0, #0
div r2, r1, r0
jn Falha
jnz Falha
jdz DivZero
jmp Falha
DivZero:
cdz Retorna
div r2, r1, r1
jdz Falha
loadn r0, #7
mod r2, r0, r1
loadn r3, #1
cmp r2, r3
jne Falha
loadn r0, #0
mod r2, r1, r0
jnz Falha
jdz ModZero
jmp Falha
ModZero:
mod r2, r1, r1
jdz Falha
jnz Falha

; MUL e DIV com bit C = 1 e operandos r2, r1, r1.
setc
InsMulC: var #1
static InsMulC + #0, #35091
loadn r3, #5
cmp r2, r3
jne Falha
InsDivC: var #1
static InsDivC + #0, #36115
cmp r2, r1
jne Falha
clearc
jc Falha
loadn r0, #65535
inc r0
jnz Falha
dec r0
jz Falha
loadn r1, #65535
cmp r0, r1
jne Falha
loadn r6, #'C'
outchar r6, r7

; NOT, deslocamentos e rotações. ZERO deve refletir o resultado.
not r0, r1
jnz Falha
cmp r0, r7
jne Falha
loadn r0, #32769
shiftr0 r0, #1
loadn r1, #16384
cmp r0, r1
jne Falha
loadn r0, #32769
shiftr1 r0, #1
loadn r1, #49152
cmp r0, r1
jne Falha
loadn r0, #32769
shiftl0 r0, #1
loadn r1, #2
cmp r0, r1
jne Falha
loadn r0, #32769
shiftl1 r0, #1
loadn r1, #3
cmp r0, r1
jne Falha
loadn r0, #32769
rotl r0, #1
cmp r0, r1
jne Falha
rotr r0, #1
loadn r1, #32769
cmp r0, r1
jne Falha
rotr r0, #0
cmp r0, r1
jne Falha
loadn r0, #32768
shiftl0 r0, #1
jnz Falha
loadn r6, #'D'
outchar r6, r7

; INCHAR devolve o byte, seguido de 255 quando o pipe chega ao fim.
inchar r0
loadn r1, #'Z'
cmp r0, r1
jne Falha
inchar r0
loadn r1, #255
cmp r0, r1
jne Falha

; A RAM de 64 Ki palavras inclui o endereço 65535.
loadn r0, #65535
loadn r1, #43981
storei r0, r1
loadi r2, r0
cmp r1, r2
jne Falha
loadn r6, #'E'
outchar r6, r7
halt

Retorna:
rts

Falha:
loadn r6, #'X'
outchar r6, r7
halt
