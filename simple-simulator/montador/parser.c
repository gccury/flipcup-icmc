/* Adaptado para o Flip Cup: entrada somente leitura e execução sem TTY. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>
#include <sys/ioctl.h>//calcula o tamanho do terminal
#include "parser.h"
#include "structs.h"
#include "defs.h"

extern FILE *out; /* Codigo de saida */
extern FILE *in; /* Codigo de entrada */
extern char* OutputFileName;

char Look; /* Ultimo caractere lido */
int curr_pos = 0; /* Posicao atual */
int curr_line = 1; /* Linha atual */
char** progr_buffer; /* String completa do programa */
unsigned line_count; //quantidade de linhas do programa
char progr_buffer_out[MEM_SIZE][17]; /* Buffer de saida */
int col_count; //quantidade de colunas no terminal
char verbose;

//prototipos locais


//-------------------------------------------------------------------------------------------------------------
//funcoes que iniciam o montador


void parser_SetVerbose(char c){
	verbose=c;
}

void calcula_tamanho(){
	struct winsize w = {0};
	ioctl (0,TIOCGWINSZ, &w);
	col_count = w.ws_col;
}

void CarregaPrograma(char *nome)
{
    in = fopen(nome, "r");
    if (in == NULL)
        parser_Abort("Nao foi possivel carregar o arquivo de programa.");

    char *linha = NULL;
    size_t capacidade = 0;
    while (getline(&linha, &capacidade, in) > 0)
        line_count++;
    if (ferror(in) || line_count == 0)
        parser_Abort("Erro ao ler o programa ou arquivo vazio.");
    free(linha);
    rewind(in);

    progr_buffer = malloc(line_count * sizeof *progr_buffer);
    if (progr_buffer == NULL)
        parser_Abort("Sem memoria para carregar o programa.");

    for (unsigned i = 0; i < line_count; i++) {
        linha = NULL;
        capacidade = 0;
        ssize_t tamanho = getline(&linha, &capacidade, in);
        if (tamanho <= 0)
            parser_Abort("Erro ao ler o programa.");
        if (linha[tamanho - 1] != '\n') {
            char *nova = realloc(linha, (size_t)tamanho + 2);
            if (nova == NULL)
                parser_Abort("Sem memoria para carregar o programa.");
            linha = nova;
            linha[tamanho++] = '\n';
            linha[tamanho] = '\0';
        }
        progr_buffer[i] = linha;
    }
    fclose(in);
}

void parser_Rewind(void)
{
    curr_pos = 0;
    curr_line = 0;
}

/* Inicializa buffer de saida */
void parser_init_out_buffer(void) 
{
    int i;
  
    for(i = 0; i < MEM_SIZE; i++)
        strcpy(progr_buffer_out[i],"0000000000000000");   
}

void parser_Init(void)
{
	parser_Rewind();
    parser_GetChar();
    parser_SkipWhite();
//    parser_SkipComment();
    parser_SkipWhite();
}


//-----------------------------------------------------------------------------------------------------------
//funcoes que interagem com a tela


void parser_GetAttention(char *s){
	int sz=strlen(s),i;
	for(i=0;i<col_count/(sz+1);i++)
		printf("%s ",s);
	printf("\n");
}

void parser_Message(char *s)
{
	if(!verbose) return;
    printf("Mensagem (%d): %s\n",curr_line+1,s);
}

void parser_Warning(char *s)
{
    printf("Aviso (%d): %s\n",curr_line+1,s);
}

void parser_Error(char *s)
{
    parser_GetAttention("ERRO");
    printf("\nErro (linha %d): %s\n",curr_line+1,s);
}

void parser_Write(char *texto)
{
    fprintf(out,"%s\n",texto);
//    printf("Escrito : %s\n",texto);
}

void parser_Halt(void)
{
    exit(1);
}

void parser_Abort(char *s)
{
    if (out != NULL) {
        fclose(out);
        remove(OutputFileName);
    }
    parser_Error(s);
    parser_Halt();
}

//-----------------------------------------------------------------------------
//funcoes de comparacao


int parser_IsAlNum(char c)
{
    return (isalpha(c) || isdigit(c) || c=='.' || c=='-' || c=='_');
}

int parser_IsWhite(char c)
{
    return (c==' ' || c==TAB || c=='\n' || c=='\r');
}

int parser_IsInt(char *s)
{
    int i=0;
    for (i=0;i<strlen(s);i++)
        if (!isdigit(s[i]) && s[i]!='-')
        {
            parser_Abort("Inteiro esperado");
            return FALSE;
        }
    return TRUE;
}

//---------------------------------------------------------------------------
//funcoes que mexem no codigo


//getchar automaticamente pula comentarios
void parser_GetChar(void)
{
    Look = progr_buffer[curr_line][curr_pos];
    if(Look==';'){
	    Look='\n';
    }
    if(Look=='\n'){
	    curr_pos=0;
	    do{
		    curr_line++;
	    }while(curr_line<line_count && (progr_buffer[curr_line][0]=='\n' || progr_buffer[curr_line][0]==';'));
	    if(curr_line==line_count) Look = EOF;
    }else
	    curr_pos++;
}

void parser_Match(char x)
{
    if (Look != x)
    {
        char ss[STRTAM+strlen(progr_buffer[curr_line])];
	if(x==':'){
		char tmp[STRTAM];
		sprintf(ss,"%s",progr_buffer[curr_line]);
		sprintf(tmp,"\'%c\' esperado",x);
		strcat(ss,tmp);
	}else
		sprintf(ss,"\'%c\' esperado",x);
        parser_Abort(ss);
    }
    else
    {
        parser_GetChar();
        parser_SkipWhite();
//        parser_SkipComment();
        parser_SkipWhite();
    }
}

void parser_Match_noskip(char x)
{
    if (Look != x)
    {
        char ss[STRTAM];
        sprintf(ss,"\'%c\' esperado",x);
        parser_Abort(ss);
    }
    else
    {
        parser_GetChar();
    }
}
void parser_SkipWhite(void)
{
    while (parser_IsWhite(Look)) parser_GetChar();
}

void parser_SkipComment(void)
{
    while (Look == ';')
    {
        parser_GetChar();
        parser_SkipUntilEnd();
    }
}

void parser_SkipUntil(char c)
{
    while (Look != c)
    {
        parser_GetChar();
        if (Look == EOF) parser_Match(c); /* Match sempre falha, entao da erro se chegar no EOF */
    }
    parser_Match(c);
    parser_SkipWhite();
//    parser_SkipComment();
    parser_SkipWhite();
}

void parser_SkipUntilEnd(void)
{
	int old_line=curr_line;
	while(old_line == curr_line){
		parser_GetChar();
		if (Look == EOF) break;
	}
	/*
    while (Look != '\n' && Look != '\r')
    {
        parser_GetChar();
        if (Look == EOF) break;
    }
    */
    parser_SkipWhite();
//    parser_SkipComment();
    parser_SkipWhite();
}

/* Pega nome de label, registrador ou intrucao */
char * parser_GetItem_s(void)
{
    char *Token;
    Token = (char *)calloc(STRTAM,sizeof(char));
    int i=0;
    if (!parser_IsAlNum(Look)) parser_Abort("Label, Instrucao ou Registrador esperado");
    while (parser_IsAlNum(Look))
    {
        Token[i]=Look;
        parser_GetChar();
        i++;
        if (i>LABEL_MAX_SIZE-1) parser_Abort("Menos caracteres esperados");
    }
    Token[i]='\0';
    parser_SkipWhite();
//    parser_SkipComment();
    parser_SkipWhite();
    return Token;
}

/* Pega Numero (como string) */
char * parser_GetNum_s(void)
{
    char *Value;
    Value = (char *)calloc(STRTAM,sizeof(char));
    int i=0;
    if (!isdigit(Look)) parser_Abort("Numero esperado");
    while (isdigit(Look))
    {
        Value[i]=Look;
        parser_GetChar();
        i++;
        if (i>STRTAM-1) parser_Abort("Menos caracteres esperados");
    }
    Value[i]='\0';
    parser_SkipWhite();
    parser_SkipComment();
    parser_SkipWhite();
    return Value;
}

void parser_Write_Inst(char word[17], unsigned int end)
{
    /*
    fprintf(out,"%d:%.16s;\n",end,word);
    */
    if(end >= MEM_SIZE) {
        parser_Abort("Limite da memoria ultrapassado!");
    }
    strcpy(progr_buffer_out[end],word);
//    printf("Escrito : %.16s em 0x%x\n",word,end);
}

void parser_str_to_upper(char * str)
{
    register unsigned int i = 0;
    while (i < strlen(str))
    {
        str[i] = toupper(str[i]);
        i = i + 1;
    }
}

/* Descarrega buffer de saida no arquivo */
void parser_flush_program(void) 
{
    int i;
    
    for(i = 0; i < MEM_SIZE; i++)
        fprintf(out,"%d:%.16s;\n",i,progr_buffer_out[i]);
}
