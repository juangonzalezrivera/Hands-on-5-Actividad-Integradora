%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int yylex(void);
int yyerror(char *s);
extern FILE *yyin;
extern int yylineno;

#define MAX_SIMB 300
#define CLASE_VAR 0
#define CLASE_FUNC 1
#define CLASE_MACRO 2
#define TIPO_INT 0

typedef struct {
    char *nombre;
    int clase;
    int tipo_dato;
    int aridad;
    int ambito;
    int activo;
    int usado;
} Simbolo;

Simbolo tabla[MAX_SIMB];
int ntabla = 0;
int ambito_actual = 0;
int semantic_errors = 0;

int yyerror(char *s) {
    printf("Error sintáctico en línea %d.\n", yylineno);
    return 0;
}

void entrar_ambito(void) {
    ambito_actual++;
}

void salir_ambito(void) {
    for (int i = 0; i < ntabla; i++) {
        if (tabla[i].ambito == ambito_actual) {
            tabla[i].activo = 0;
        }
    }
    ambito_actual--;
}

int existe_en_ambito_actual(char *id) {
    for (int i = 0; i < ntabla; i++) {
        if (tabla[i].activo &&
            tabla[i].ambito == ambito_actual &&
            strcmp(tabla[i].nombre, id) == 0) {
            return 1;
        }
    }
    return 0;
}

int existe_global(char *id, int clase) {
    for (int i = 0; i < ntabla; i++) {
        if (tabla[i].activo &&
            tabla[i].ambito == 0 &&
            tabla[i].clase == clase &&
            strcmp(tabla[i].nombre, id) == 0) {
            return 1;
        }
    }
    return 0;
}

void insertar_simbolo(char *id, int clase, int tipo_dato, int aridad, int ambito) {
    if (ntabla >= MAX_SIMB) {
        printf("Error interno: tabla de símbolos llena\n");
        semantic_errors++;
        return;
    }
    tabla[ntabla].nombre = strdup(id);
    tabla[ntabla].clase = clase;
    tabla[ntabla].tipo_dato = tipo_dato;
    tabla[ntabla].aridad = aridad;
    tabla[ntabla].ambito = ambito;
    tabla[ntabla].activo = 1;
    tabla[ntabla].usado = 0;
    ntabla++;
}

void agregar_variable(char *id, int tipo_dato) {
    if (existe_en_ambito_actual(id)) {
        printf("Error semántico en línea %d: redeclaración de variable '%s'\n", yylineno, id);
        semantic_errors++;
        return;
    }
    insertar_simbolo(id, CLASE_VAR, tipo_dato, 0, ambito_actual);
}

void agregar_macro(char *id) {
    if (existe_global(id, CLASE_MACRO)) {
        printf("Error semántico en línea %d: macro '%s' ya definida\n", yylineno, id);
        semantic_errors++;
        return;
    }
    insertar_simbolo(id, CLASE_MACRO, TIPO_INT, 0, 0);
}

void agregar_funcion(char *id, int aridad) {
    if (existe_global(id, CLASE_FUNC)) {
        printf("Error semántico en línea %d: función '%s' ya declarada\n", yylineno, id);
        semantic_errors++;
        return;
    }
    insertar_simbolo(id, CLASE_FUNC, TIPO_INT, aridad, 0);
}

void actualizar_aridad_funcion(char *id, int aridad) {
    for (int i = ntabla - 1; i >= 0; i--) {
        if (tabla[i].clase == CLASE_FUNC &&
            tabla[i].aridad == -1 &&
            strcmp(tabla[i].nombre, id) == 0) {
            tabla[i].aridad = aridad;
            return;
        }
    }
}

int buscar_tipo_variable(char *id) {
    for (int a = ambito_actual; a >= 0; a--) {
        for (int i = ntabla - 1; i >= 0; i--) {
            if (tabla[i].activo &&
                tabla[i].clase == CLASE_VAR &&
                tabla[i].ambito == a &&
                strcmp(tabla[i].nombre, id) == 0) {
                tabla[i].usado = 1;
                return tabla[i].tipo_dato;
            }
        }
    }
    return -1;
}

int buscar_aridad_funcion(char *id) {
    for (int i = 0; i < ntabla; i++) {
        if (tabla[i].activo &&
            tabla[i].clase == CLASE_FUNC &&
            strcmp(tabla[i].nombre, id) == 0) {
            return tabla[i].aridad;
        }
    }
    return -1;
}

void verificar_uso_variable(char *id) {
    if (buscar_tipo_variable(id) == -1) {
        printf("Error semántico en línea %d: variable '%s' no declarada\n", yylineno, id);
        semantic_errors++;
    }
}

void verificar_asignacion(char *izq, char *der) {
    int tipo_izq = buscar_tipo_variable(izq);
    if (tipo_izq == -1) {
        printf("Error semántico en línea %d: variable '%s' no declarada\n", yylineno, izq);
        semantic_errors++;
    }
}

void verificar_llamada_funcion(char *id, int argumentos) {
    int esperados = buscar_aridad_funcion(id);
    if (esperados == -1) {
        printf("Error semántico en línea %d: función '%s' no declarada\n", yylineno, id);
        semantic_errors++;
        return;
    }
    if (esperados != argumentos) {
        printf("Error semántico en línea %d: función '%s' espera %d argumento(s), pero recibió %d\n",
            yylineno, id, esperados, argumentos);
        semantic_errors++;
    }
}

void marcar_como_usado(char *id) {
    for (int i = ntabla - 1; i >= 0; i--) {
        if (tabla[i].activo && strcmp(tabla[i].nombre, id) == 0) {
            tabla[i].usado = 1;
            return;
        }
    }
}

void reportar_variables_no_usadas(void) {
    for (int i = 0; i < ntabla; i++) {
        if (tabla[i].clase == CLASE_VAR && tabla[i].ambito > 0 && !tabla[i].usado) {
            printf("Advertencia: variable '%s' declarada pero no usada\n", tabla[i].nombre);
        }
    }
}

void imprimir_tabla_simbolos(void) {
    printf("+------------+----------+--------+--------+--------+\n");
    printf("| Nombre     | Clase    | Tipo   | Ámbito | Aridad |\n");
    printf("+------------+----------+--------+--------+--------+\n");
    for (int i = 0; i < ntabla; i++) {
        char *tipo_str = "int";
        char aridad_str[10];
        if (tabla[i].clase == CLASE_FUNC) {
            sprintf(aridad_str, "%d", tabla[i].aridad);
        } else {
            strcpy(aridad_str, "-");
        }

        if (tabla[i].clase == CLASE_VAR) {
            printf("| %-10s | %-8s | %-6s | %-6d | %-6s |\n", 
                   tabla[i].nombre, "variable", tipo_str, tabla[i].ambito, aridad_str);
        } else if (tabla[i].clase == CLASE_FUNC) {
            printf("| %-10s | función  | %-6s | %-6d | %-6s |\n", 
                   tabla[i].nombre, tipo_str, tabla[i].ambito, aridad_str);
        } else if (tabla[i].clase == CLASE_MACRO) {
            printf("| %-10s | %-8s | %-6s | %-6d | %-6s |\n", 
                   tabla[i].nombre, "macro", tipo_str, tabla[i].ambito, aridad_str);
        }
    }
    printf("+------------+----------+--------+--------+--------+\n");
}
%}

%union {
    char *str;
    int num;
}

%token <str> ID
%token <str> STRING_LITERAL
%token <str> NUMBER
%token INCLUDE DEFINE
%token INT FUNC RETURN IGUAL IF
%token PARIZQ PARDER LLAVEIZQ LLAVEDER PUNTOYCOMA COMA
%token MENOR MAYOR PUNTO MAS MENOS MULT DIV

%type <num> parametros
%type <num> lista_param
%type <num> argumentos
%type <num> lista_args
%type <str> expresion

%%

programa:
preprocesador declaraciones
{
    reportar_variables_no_usadas();
    imprimir_tabla_simbolos();
    if (semantic_errors == 0) {
        printf("Análisis completado sin errores semánticos.\n");
    } else {
        printf("Análisis completado con %d error(es) semántico(s).\n", semantic_errors);
    }
}
;

preprocesador:
preprocesador directiva
|
;

directiva:
include
| define
;

include:
INCLUDE MENOR ID MAYOR
| INCLUDE MENOR ID PUNTO ID MAYOR
| INCLUDE STRING_LITERAL
;

define:
DEFINE ID NUMBER
{
    agregar_macro($2);
}
| DEFINE ID ID
{
    agregar_macro($2);
}
| DEFINE ID STRING_LITERAL
{
    agregar_macro($2);
}
| DEFINE ID
{
    agregar_macro($2);
}
;

declaraciones:
declaraciones declaracion
| declaracion
;

declaracion:
INT ID PUNTOYCOMA
{
    agregar_variable($2, TIPO_INT);
}
| FUNC ID PARIZQ
{
    agregar_funcion($2, -1);
    entrar_ambito();
}
parametros PARDER bloque_funcion
{
    actualizar_aridad_funcion($2, $5);
    salir_ambito();
}
;

parametros:
{
    $$ = 0;
}
| lista_param
{
    $$ = $1;
}
;

lista_param:
ID
{
    agregar_variable($1, TIPO_INT);
    marcar_como_usado($1);
    $$ = 1;
}
| lista_param COMA ID
{
    agregar_variable($3, TIPO_INT);
    marcar_como_usado($3);
    $$ = $1 + 1;
}
;

bloque_funcion:
LLAVEIZQ instrucciones LLAVEDER
;

bloque:
LLAVEIZQ
{
    entrar_ambito();
}
instrucciones LLAVEDER
{
    salir_ambito();
}
;

instrucciones:
instrucciones instruccion
|
;

instruccion:
INT ID PUNTOYCOMA
{
    agregar_variable($2, TIPO_INT);
}
| ID IGUAL expresion PUNTOYCOMA
{
    verificar_asignacion($1, $3);
}
| ID PARIZQ argumentos PARDER PUNTOYCOMA
{
    verificar_llamada_funcion($1, $3);
}
| RETURN ID PUNTOYCOMA
{
    verificar_uso_variable($2);
}
| IF PARIZQ ID PARDER 
{
    verificar_uso_variable($3);
}
bloque
| bloque
;

expresion:
ID
{
    verificar_uso_variable($1);
    $$ = $1;
}
| ID MAS ID
{
    verificar_uso_variable($1);
    verificar_uso_variable($3);
    $$ = $1;
}
| ID MENOS ID
{
    verificar_uso_variable($1);
    verificar_uso_variable($3);
    $$ = $1;
}
| ID MULT ID
{
    verificar_uso_variable($1);
    verificar_uso_variable($3);
    $$ = $1;
}
| ID DIV ID
{
    verificar_uso_variable($1);
    verificar_uso_variable($3);
    $$ = $1;
}
;

argumentos:
{
    $$ = 0;
}
| lista_args
{
    $$ = $1;
}
;

lista_args:
ID
{
    verificar_uso_variable($1);
    $$ = 1;
}
| lista_args COMA ID
{
    verificar_uso_variable($3);
    $$ = $1 + 1;
}
;

%%

int main(int argc, char *argv[]) {
    if (argc != 2) {
        printf("Uso: %s archivo_fuente\n", argv[0]);
        return EXIT_FAILURE;
    }
    yyin = fopen(argv[1], "r");
    if (!yyin) {
        printf("Error: no se pudo abrir el archivo '%s'\n", argv[1]);
        return EXIT_FAILURE;
    }
    yyparse();
    fclose(yyin);
    return semantic_errors == 0 ? EXIT_SUCCESS : EXIT_FAILURE;
}
