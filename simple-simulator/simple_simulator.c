/*
 * Derivado de Simple_Simulator/simple_simulator_template.c do projeto
 * Processador ICMC, de Eduardo Simões (ICMC-USP).
 * Distribuído sob a GPL-3.0, conforme LICENSE neste diretório.
 * Alterado para completar a CPU, carregar MIF e executar testes no terminal.
 */
#define _POSIX_C_SOURCE 200809L
#include <ctype.h>
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <poll.h>
#include <signal.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <termios.h>
#include <unistd.h>

enum { TAMANHO_MEMORIA = 65536, COLUNAS = 40, LINHAS = 30 };

enum Estado { RESET, FETCH, DECODE, EXECUTE, EXECUTE2, HALTED, ERRO };

// Opcodes de seis bits do template e do manual do Processador ICMC.
enum Opcode {
    NOP = 0, JMP = 2, CALL = 3, RTS = 4, PUSH = 5, POP = 6,
    SETC = 8, BREAKP = 14, HALT = 15,
    SHIFT = 16, LAND = 18, LOR = 19, LXOR = 20, LNOT = 21, CMP = 22,
    ADD = 32, SUB = 33, MULT = 34, DIV = 35, INC = 36, LMOD = 37,
    LOAD = 48, STORE = 49, OUTCHAR = 50, MOV = 51, INCHAR = 53,
    LOADN = 56, LOADI = 60, STOREI = 61
};

enum Flag {
    GREATER = 1 << 0, LESSER = 1 << 1, EQUAL = 1 << 2, ZERO = 1 << 3,
    CARRY = 1 << 4, ARITHMETIC_OVERFLOW = 1 << 5, DIV_BY_ZERO = 1 << 6,
    STACK_OVERFLOW = 1 << 7, STACK_UNDERFLOW = 1 << 8, NEGATIVE = 1 << 9
};

typedef struct {
    uint16_t memoria[TAMANHO_MEMORIA];
    unsigned profundidade;
    uint16_t reg[8], IR, MAR, FR;
    // Um bit extra permite detectar o fim da memória sem acessar fora dela.
    unsigned PC;
    int SP;
    enum Estado estado;
    unsigned endereco_IR;
    uint64_t instrucoes;
} CPU;

// M1 seleciona o endereço. M2 seleciona a entrada de Rx. M3 e M4
// fornecem operandos. M5 seleciona o dado de escrita. M6 alimenta FR.
enum Mux1 { M1_PC, M1_MAR, M1_M4, M1_SP };
enum Mux2 { M2_ULA, M2_MEMORIA, M2_M4, M2_SP, M2_TECLADO };
enum Mux5 { M5_PC, M5_M3, M5_FR };
enum Mux6 { M6_ULA, M6_MEMORIA };

typedef struct {
    enum Mux1 selM1;
    enum Mux2 selM2;
    enum Mux5 selM5;
    enum Mux6 selM6;
    uint16_t M3, M4, teclado, resultado, auxFR;
    bool LoadIR, LoadMAR, LoadPC, IncPC, LoadSP, IncSP, DecSP;
    bool LoadRx, LoadFR, RW;
} Controle;

typedef struct {
    uint16_t result, auxFR;
} ResultadoUla;

static unsigned pega_pedaco(uint16_t ir, unsigned a, unsigned b)
{
    return (ir >> b) & ((1u << (a - b + 1)) - 1u);
}

static uint16_t atualiza_flag(uint16_t FR, enum Flag flag, bool ativa)
{
    return ativa ? (uint16_t)(FR | flag) : (uint16_t)(FR & ~flag);
}

static ResultadoUla ULA(uint16_t x, uint16_t y, unsigned op, unsigned carry,
                        uint16_t FR)
{
    uint32_t result = 0;
    int32_t diferenca;
    switch (op) {
    case ADD:
        result = (uint32_t)x + y + carry;
        FR = atualiza_flag(FR, CARRY, result > UINT16_MAX);
        break;
    case SUB:
        diferenca = (int32_t)x - y + (int32_t)carry;
        result = (uint16_t)diferenca;
        FR = atualiza_flag(FR, NEGATIVE, diferenca < 0);
        break;
    case MULT:
        result = (uint32_t)x * y + carry;
        FR = atualiza_flag(FR, ARITHMETIC_OVERFLOW, result > UINT16_MAX);
        break;
    case DIV:
        if (y != 0)
            result = x / y + carry;
        FR = atualiza_flag(FR, DIV_BY_ZERO, y == 0);
        break;
    case LMOD:
        if (y != 0)
            result = x % y;
        FR = atualiza_flag(FR, DIV_BY_ZERO, y == 0);
        break;
    case LAND: result = x & y; break;
    case LOR:  result = x | y; break;
    case LXOR: result = x ^ y; break;
    case LNOT: result = (uint16_t)~x; break;
    case CMP:
        // CMP só troca os três bits de comparação. Rx conserva seu valor.
        FR &= (uint16_t)~(GREATER | LESSER | EQUAL);
        FR |= x > y ? GREATER : (x < y ? LESSER : EQUAL);
        return (ResultadoUla){x, FR};
    }

    // ZERO descreve a palavra de 16 bits efetivamente gravada no registrador.
    FR = atualiza_flag(FR, ZERO, (uint16_t)result == 0);
    return (ResultadoUla){(uint16_t)result, FR};
}

static uint16_t desloca(uint16_t valor, unsigned modo, unsigned n)
{
    uint32_t x = valor;
    switch (modo) {
    case 0: return (uint16_t)(x << n);
    case 1: return (uint16_t)~((uint32_t)(uint16_t)~valor << n);
    case 2: return (uint16_t)(x >> n);
    case 3: return (uint16_t)~((uint16_t)~valor >> n);
    case 4:
    case 5: return (uint16_t)((x << n) | (x >> (16 - n)));
    default: return (uint16_t)((x >> n) | (x << (16 - n)));
    }
}

static bool condicao(unsigned cond, uint16_t FR)
{
    switch (cond) {
    case 0:  return true;
    case 1:  return FR & EQUAL;
    case 2:  return !(FR & EQUAL);
    case 3:  return FR & ZERO;
    case 4:  return !(FR & ZERO);
    case 5:  return FR & CARRY;
    case 6:  return !(FR & CARRY);
    case 7:  return FR & GREATER;
    case 8:  return FR & LESSER;
    case 9:  return FR & (GREATER | EQUAL);
    case 10: return FR & (LESSER | EQUAL);
    case 11: return FR & ARITHMETIC_OVERFLOW;
    case 12: return !(FR & ARITHMETIC_OVERFLOW);
    // Usamos os códigos emitidos pelo montador para JDZ/CDZ e JN/CN.
    case 13: return FR & DIV_BY_ZERO;
    case 14: return FR & NEGATIVE;
    default: return false;
    }
}

static struct termios terminal_original;
static int flags_stdin = -1;
static bool terminal_alterado;
static volatile sig_atomic_t sinal_recebido;

static void registra_sinal(int sinal)
{
    sinal_recebido = sinal;
}

static void restaura_terminal(void)
{
    if (terminal_alterado)
        tcsetattr(STDIN_FILENO, TCSANOW, &terminal_original);
    if (flags_stdin != -1)
        fcntl(STDIN_FILENO, F_SETFL, flags_stdin);
}

static bool prepara_teclado(void)
{
    if (atexit(restaura_terminal) != 0)
        return false;

    struct sigaction acao = {.sa_handler = registra_sinal};
    if (sigemptyset(&acao.sa_mask) != 0 ||
        sigaction(SIGINT, &acao, NULL) != 0 ||
        sigaction(SIGTERM, &acao, NULL) != 0)
        return false;

    flags_stdin = fcntl(STDIN_FILENO, F_GETFL);
    if (flags_stdin == -1 ||
        fcntl(STDIN_FILENO, F_SETFL, flags_stdin | O_NONBLOCK) == -1)
        return false;

    if (isatty(STDIN_FILENO)) {
        if (tcgetattr(STDIN_FILENO, &terminal_original) != 0)
            return false;
        struct termios modo = terminal_original;
        modo.c_lflag &= (tcflag_t)~(ICANON | ECHO);
        modo.c_cc[VMIN] = 0;
        modo.c_cc[VTIME] = 0;
        if (tcsetattr(STDIN_FILENO, TCSANOW, &modo) != 0)
            return false;
        terminal_alterado = true;
    }
    return true;
}

static uint16_t le_tecla(void)
{
    unsigned char tecla;
    return read(STDIN_FILENO, &tecla, 1) == 1 ? tecla : 255;
}

static void pausa_breakpoint(void)
{
    if (!terminal_alterado || sinal_recebido)
        return;

    // BREAKP bloqueia até a próxima tecla no terminal. Em um pipe, segue.
    struct termios modo = terminal_original;
    modo.c_lflag &= (tcflag_t)~(ICANON | ECHO);
    modo.c_cc[VMIN] = 1;
    if (tcsetattr(STDIN_FILENO, TCSANOW, &modo) == 0) {
        struct pollfd entrada = {.fd = STDIN_FILENO, .events = POLLIN};
        fputs("BREAKP — pressione uma tecla para continuar.\n", stderr);
        while (!sinal_recebido) {
            int pronto = poll(&entrada, 1, 250);
            if (pronto < 0 && errno != EINTR)
                break;
            if (pronto > 0) {
                (void)le_tecla();
                break;
            }
        }
        modo.c_cc[VMIN] = 0;
        tcsetattr(STDIN_FILENO, TCSANOW, &modo);
    }
}

static bool erro_cpu(CPU *cpu, const char *mensagem, int valor)
{
    fprintf(stderr, "%s (%d) em PC=%u, IR=%04X\n",
            mensagem, valor, cpu->endereco_IR, (unsigned)cpu->IR);
    cpu->estado = ERRO;
    return false;
}

static bool verifica_pilha(CPU *cpu, bool retira)
{
    if (retira && cpu->SP + 1 >= (int)cpu->profundidade) {
        cpu->FR |= STACK_UNDERFLOW;
        return erro_cpu(cpu, "Pilha vazia", cpu->SP);
    }
    if (!retira && cpu->SP < 0) {
        cpu->FR |= STACK_OVERFLOW;
        return erro_cpu(cpu, "Pilha cheia", cpu->SP);
    }
    return true;
}

static bool aplica_controle(CPU *cpu, const Controle *c, unsigned rx)
{
    int M1;
    switch (c->selM1) {
    case M1_MAR: M1 = cpu->MAR; break;
    case M1_M4:  M1 = c->M4; break;
    case M1_SP:  M1 = cpu->SP; break;
    case M1_PC:  M1 = (int)cpu->PC; break;
    }

    bool le_memoria = c->LoadIR || c->LoadPC || c->LoadMAR ||
                      (c->LoadRx && c->selM2 == M2_MEMORIA) ||
                      (c->LoadSP && c->selM2 == M2_MEMORIA) ||
                      (c->LoadFR && c->selM6 == M6_MEMORIA);
    uint16_t DATA_OUT = 0;
    if (le_memoria || c->RW) {
        if (M1 < 0 || (unsigned)M1 >= cpu->profundidade)
            return erro_cpu(cpu, "Endereço fora da memória", M1);
        if (le_memoria)
            DATA_OUT = cpu->memoria[M1];
    }

    uint16_t M2;
    switch (c->selM2) {
    case M2_ULA:     M2 = c->resultado; break;
    case M2_MEMORIA: M2 = DATA_OUT; break;
    case M2_M4:      M2 = c->M4; break;
    case M2_SP:      M2 = (uint16_t)cpu->SP; break;
    case M2_TECLADO: M2 = c->teclado; break;
    }

    // Primeiro resolve o caminho de dados, depois efetiva as escritas.
    // Assim CALL e PUSH escrevem usando o SP anterior ao decremento.
    if (c->RW) {
        uint16_t M5;
        switch (c->selM5) {
        case M5_PC: M5 = (uint16_t)cpu->PC; break;
        case M5_M3: M5 = c->M3; break;
        case M5_FR: M5 = cpu->FR; break;
        }
        cpu->memoria[M1] = M5;
    }
    if (c->LoadIR) cpu->IR = DATA_OUT;
    if (c->LoadMAR) cpu->MAR = DATA_OUT;
    if (c->LoadPC) cpu->PC = DATA_OUT;
    if (c->IncPC) cpu->PC++;
    if (c->LoadSP) cpu->SP = M2;
    if (c->IncSP) cpu->SP++;
    if (c->DecSP) cpu->SP--;
    if (c->LoadRx) cpu->reg[rx] = M2;
    if (c->LoadFR) cpu->FR = c->selM6 == M6_MEMORIA ? DATA_OUT : c->auxFR;
    return true;
}

static void ciclo(CPU *cpu, bool trace)
{
    static const char *const nomes_estado[] = {
        "RESET", "FETCH", "DECODE", "EXECUTE", "EXECUTE2", "HALTED", "ERRO"
    };
    enum Estado atual = cpu->estado;
    enum Estado proximo = FETCH;
    unsigned opcode = pega_pedaco(cpu->IR, 15, 10);
    unsigned rx = pega_pedaco(cpu->IR, 9, 7);
    unsigned ry = pega_pedaco(cpu->IR, 6, 4);
    unsigned rz = pega_pedaco(cpu->IR, 3, 1);
    bool opera_FR = pega_pedaco(cpu->IR, 6, 6);
    Controle c = {.M3 = cpu->reg[rx], .M4 = cpu->reg[ry]};
    ResultadoUla resultado;

    switch (atual) {
    case RESET:
        cpu->PC = cpu->IR = cpu->MAR = cpu->FR = 0;
        cpu->SP = (int)cpu->profundidade - 1;
        memset(cpu->reg, 0, sizeof cpu->reg);
        break;
    case FETCH:
        // Busca a instrução em M[PC]. IR recebe a palavra e PC já
        // aponta para a próxima palavra, que pode ser um operando.
        cpu->endereco_IR = cpu->PC;
        cpu->instrucoes++;
        c.selM1 = M1_PC;
        c.LoadIR = c.IncPC = true;
        proximo = DECODE;
        break;
    case DECODE:
        switch (opcode) {
        case LOAD:
        case STORE:
            // Na decodificação, a segunda palavra vai de M[PC] a MAR.
            // PC avança para a próxima instrução e IR mantém o opcode.
            c.selM1 = M1_PC;
            c.LoadMAR = c.IncPC = true;
            proximo = EXECUTE;
            break;
        case LOADN:
            c.selM1 = M1_PC;
            c.selM2 = M2_MEMORIA;
            // Bit 0 também permite LOADN SP no formato do template.
            c.LoadSP = pega_pedaco(cpu->IR, 0, 0);
            c.LoadRx = !c.LoadSP;
            c.IncPC = true;
            break;
        case LOADI:
            c.selM1 = M1_M4; // M1 <- Ry. Rx recebe M[Ry] no mesmo ciclo.
            c.selM2 = M2_MEMORIA;
            c.LoadRx = true;
            break;
        case STOREI:
            c.M4 = cpu->reg[rx]; // Endereço
            c.M3 = cpu->reg[ry]; // Dado
            c.selM1 = M1_M4;
            c.selM5 = M5_M3;
            c.RW = true;
            break;
        case MOV:
            c.selM2 = M2_M4;
            c.LoadRx = true;
            if (pega_pedaco(cpu->IR, 0, 0)) {
                c.selM2 = M2_SP;
                if (pega_pedaco(cpu->IR, 1, 1)) {
                    c.M4 = cpu->reg[rx];
                    c.selM2 = M2_M4;
                    c.LoadSP = true;
                    c.LoadRx = false;
                }
            }
            break;
        case ADD: case SUB: case MULT: case DIV: case LMOD:
        case LAND: case LOR: case LXOR: case LNOT:
            resultado = ULA(c.M4, cpu->reg[rz], opcode,
                            (cpu->IR & 1u) && (cpu->FR & CARRY), cpu->FR);
            c.resultado = resultado.result;
            c.auxFR = resultado.auxFR;
            c.LoadRx = c.LoadFR = true;
            break;
        case INC:
            // A ULA usa Rx e a constante 1; INC/DEC só atualizam ZERO.
            c.resultado = (uint16_t)(c.M3 + (opera_FR ? -1 : 1));
            c.auxFR = atualiza_flag(cpu->FR, ZERO, c.resultado == 0);
            c.LoadRx = c.LoadFR = true;
            break;
        case CMP:
            resultado = ULA(c.M3, c.M4, opcode, 0, cpu->FR);
            c.auxFR = resultado.auxFR;
            c.LoadFR = true;
            break;
        case SHIFT:
            c.resultado = desloca(c.M3, ry, pega_pedaco(cpu->IR, 3, 0));
            c.auxFR = atualiza_flag(cpu->FR, ZERO, c.resultado == 0);
            c.LoadRx = c.LoadFR = true;
            break;
        case JMP:
        case CALL:
            if (!condicao(pega_pedaco(cpu->IR, 9, 6), cpu->FR)) {
                // Se a condição falha, PC pula a palavra do destino.
                c.IncPC = true;
            } else if (opcode == JMP) {
                c.selM1 = M1_PC;
                c.LoadPC = true;
            } else {
                // Guarda o PC que aponta para a palavra do destino.
                // Em EXECUTE, ainda podemos ler o destino por esse PC.
                if (!verifica_pilha(cpu, false))
                    return;
                c.selM1 = M1_SP;
                c.selM5 = M5_PC;
                c.RW = c.DecSP = true;
                proximo = EXECUTE;
            }
            break;
        case PUSH:
            if (!verifica_pilha(cpu, false))
                return;
            c.selM1 = M1_SP;
            c.selM5 = opera_FR ? M5_FR : M5_M3;
            c.RW = c.DecSP = true;
            break;
        case POP:
        case RTS:
            // A pilha cresce para baixo. Incrementa SP antes da leitura.
            if (!verifica_pilha(cpu, true))
                return;
            c.IncSP = true;
            proximo = EXECUTE;
            break;
        case INCHAR:
            c.teclado = le_tecla(); // Byte zero-estendido; 255 sem tecla.
            c.selM2 = M2_TECLADO;
            c.LoadRx = true;
            break;
        case OUTCHAR:
            if (c.M4 < COLUNAS * LINHAS) {
                if (trace)
                    fprintf(stderr, "OUTCHAR pos=%u palavra=%04X\n",
                            (unsigned)c.M4, (unsigned)c.M3);
                putchar(c.M3 & 0xff);
            }
            break;
        case SETC:
            c.auxFR = atualiza_flag(cpu->FR, CARRY, pega_pedaco(cpu->IR, 9, 9));
            c.LoadFR = true;
            break;
        case HALT: proximo = HALTED; break;
        case NOP: break;
        case BREAKP: pausa_breakpoint(); break;
        default:
            erro_cpu(cpu, "Opcode fora do template", (int)opcode);
            return;
        }
        break;
    case EXECUTE:
        switch (opcode) {
        case LOAD:
            // MAR seleciona a memória de dados. M[MAR] passa por M2 para Rx.
            c.selM1 = M1_MAR;
            c.selM2 = M2_MEMORIA;
            c.LoadRx = true;
            break;
        case STORE:
            c.selM1 = M1_MAR;
            c.selM5 = M5_M3;
            c.RW = true;
            break;
        case CALL:
            c.selM1 = M1_PC;
            c.LoadPC = true;
            break;
        case POP:
            c.selM1 = M1_SP;
            c.selM2 = M2_MEMORIA;
            c.selM6 = M6_MEMORIA;
            c.LoadFR = opera_FR;
            c.LoadRx = !opera_FR;
            break;
        case RTS:
            c.selM1 = M1_SP;
            c.LoadPC = true;
            proximo = EXECUTE2;
            break;
        }
        break;
    case EXECUTE2:
        // RTS salta a palavra de destino da CALL e retoma quem chamou.
        c.IncPC = true;
        break;
    case HALTED:
    case ERRO:
        return;
    }

    if (!aplica_controle(cpu, &c, rx))
        return;
    cpu->estado = proximo;
    if (trace) {
        fprintf(stderr, "%-8s PC=%05u IR=%04X MAR=%05u SP=%05d FR=%04X",
                nomes_estado[atual], cpu->PC, (unsigned)cpu->IR,
                (unsigned)cpu->MAR, cpu->SP, (unsigned)cpu->FR);
        if (c.LoadRx)
            fprintf(stderr, " R%u=%04X", rx, (unsigned)cpu->reg[rx]);
        fputc('\n', stderr);
    }
}

// Lê o formato do montador oficial: palavras binárias com endereços decimais.
static bool le_arquivo(CPU *cpu, const char *caminho)
{
    FILE *arquivo = fopen(caminho, "r");
    if (arquivo == NULL) {
        perror(caminho);
        return false;
    }

    char linha[256];
    unsigned numero = 0, palavras = 0;
    bool conteudo = false, fim = false, largura = false;
    bool endereco_decimal = false, dado_binario = false;
    while (fgets(linha, sizeof linha, arquivo) != NULL) {
        numero++;
        char *p = linha + strspn(linha, " \t");
        p[strcspn(p, "\r\n")] = '\0';
        if (*p == '\0' || strncmp(p, "--", 2) == 0)
            continue;

        if (strcmp(p, "WIDTH=16;") == 0)
            largura = true;
        else if (strncmp(p, "DEPTH=", 6) == 0) {
            char *fim_numero;
            unsigned long profundidade = strtoul(p + 6, &fim_numero, 10);
            if (profundidade == 0 || profundidade > TAMANHO_MEMORIA ||
                strcmp(fim_numero, ";") != 0)
                break;
            cpu->profundidade = (unsigned)profundidade;
        } else if (strcmp(p, "ADDRESS_RADIX=UNS;") == 0)
            endereco_decimal = true;
        else if (strcmp(p, "DATA_RADIX=BIN;") == 0)
            dado_binario = true;
        else if (strcmp(p, "CONTENT BEGIN") == 0)
            conteudo = true;
        else if (strcmp(p, "END;") == 0) {
            fim = true;
            break;
        } else if (conteudo && isdigit((unsigned char)*p)) {
            char *separador;
            errno = 0;
            unsigned long endereco = strtoul(p, &separador, 10);
            if (errno || endereco >= cpu->profundidade || *separador != ':')
                break;
            p = separador + 1;
            unsigned n = 0;
            uint16_t valor = 0;
            while (n < 16 && (*p == '0' || *p == '1')) {
                valor = (uint16_t)((valor << 1) | (*p++ - '0'));
                n++;
            }
            if (n != 16 || strcmp(p, ";") != 0)
                break;
            cpu->memoria[endereco] = valor;
            palavras++;
        } else {
            break;
        }
    }

    bool ok = !ferror(arquivo) && largura && endereco_decimal && dado_binario &&
              conteudo && fim && palavras > 0;
    fclose(arquivo);
    if (!ok)
        fprintf(stderr, "%s:%u: MIF inválido (esperado UNS/BIN de 16 bits)\n",
                caminho, numero);
    return ok;
}

int main(int argc, char **argv)
{
    const char *caminho = NULL;
    bool trace = false;
    uint64_t limite = UINT64_MAX;
    for (int i = 1; i < argc; i++) {
        if (strcmp(argv[i], "--trace") == 0) {
            trace = true;
        } else if (strcmp(argv[i], "--limite") == 0 && i + 1 < argc) {
            char *fim;
            const char *texto = argv[++i];
            errno = 0;
            uintmax_t valor = strtoumax(texto, &fim, 10);
            if (errno || !isdigit((unsigned char)*texto) || *fim || valor == 0 ||
                valor > UINT64_MAX)
                goto uso;
            limite = (uint64_t)valor;
        } else if (argv[i][0] != '-' && caminho == NULL) {
            caminho = argv[i];
        } else {
            goto uso;
        }
    }
    if (caminho == NULL)
        goto uso;

    CPU cpu = {.estado = RESET};
    if (!le_arquivo(&cpu, caminho))
        return EXIT_FAILURE;
    if (!prepara_teclado()) {
        perror("teclado");
        return EXIT_FAILURE;
    }

    while (!sinal_recebido && cpu.estado != HALTED && cpu.estado != ERRO) {
        if (cpu.estado == FETCH && cpu.instrucoes == limite) {
            fprintf(stderr, "Limite de %" PRIu64 " instruções alcançado.\n", limite);
            return 2;
        }
        ciclo(&cpu, trace);
    }
    if (sinal_recebido)
        return 128 + sinal_recebido;
    if (cpu.estado == ERRO)
        return EXIT_FAILURE;
    putchar('\n');
    if (trace)
        fprintf(stderr, "HALT após %" PRIu64 " instruções.\n", cpu.instrucoes);
    return EXIT_SUCCESS;

uso:
    fprintf(stderr, "Uso: %s [--trace] [--limite N] programa.mif\n", argv[0]);
    return EXIT_FAILURE;
}
