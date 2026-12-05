%{
/*
 * lexer.l — TaskLang++ Lexer  (improved)
 *
 * Changes from v1:
 *   - lex_error_count: invalid tokens increment a counter; main()
 *     checks it after yyparse() and exits with failure if non-zero.
 *   - TIME_VAL validation: hours 0-23, minutes 0-59 checked at lex
 *     time — out-of-range value is a hard lexer error.
 */

#include "parser.tab.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int line_num        = 1;   /* source line counter             */
int lex_error_count = 0;   /* incremented on every bad token  */

/* Validate HH:MM range */
static int validate_time(const char *text) {
    int hh = (text[0]-'0')*10 + (text[1]-'0');
    int mm = (text[3]-'0')*10 + (text[4]-'0');
    if (hh > 23 || mm > 59) {
        fprintf(stderr,
            "[Lexer Error] Line %d: Invalid time '%s' "
            "(hours 00-23, minutes 00-59).\n",
            line_num, text);
        lex_error_count++;
        return 0;
    }
    return 1;
}
%}

%option noyywrap
%option noinput
%option nounput

DIGIT       [0-9]
LETTER      [a-zA-Z_]
ID          {LETTER}({LETTER}|{DIGIT})*
TIME        {DIGIT}{DIGIT}:{DIGIT}{DIGIT}
STRING      \"([^\"\n])*\"
WHITESPACE  [ \t\r]+
COMMENT     #[^\n]*

%%

{WHITESPACE}    { /* skip */ }
{COMMENT}       { /* skip */ }
\n              { line_num++; }

"TASK"          { return TASK;       }
"RUN"           { return RUN;        }
"EVERY"         { return EVERY;      }
"DAY"           { return DAY;        }
"WEEK"          { return WEEK;       }
"AT"            { return AT;         }
"ON"            { return ON;         }
"AFTER"         { return AFTER;      }
"BEFORE"        { return BEFORE;     }
"DEPENDS"       { return DEPENDS;    }
"IF"            { return IF;         }
"success"       { return SUCCESS;    }
"failure"       { return FAILURE;    }
"NOTIFY"        { return NOTIFY;     }
"RETRY"         { return RETRY;      }
"TIMEOUT"       { return TIMEOUT_KW; }
"EMAIL"         { return EMAIL;      }
"SCRIPT"        { return SCRIPT;     }
"BACKUP"        { return BACKUP;     }

"MONDAY"        { return MONDAY;    }
"TUESDAY"       { return TUESDAY;   }
"WEDNESDAY"     { return WEDNESDAY; }
"THURSDAY"      { return THURSDAY;  }
"FRIDAY"        { return FRIDAY;    }
"SATURDAY"      { return SATURDAY;  }
"SUNDAY"        { return SUNDAY;    }

"{"             { return LBRACE; }
"}"             { return RBRACE; }

{TIME}  {
    if (validate_time(yytext)) {
        yylval.str_val = strdup(yytext);
        return TIME_VAL;
    }
    /* invalid — suppress token; parser will report syntax error */
}

{DIGIT}+ {
    yylval.int_val = atoi(yytext);
    return NUMBER;
}

{STRING} {
    char *s = strdup(yytext + 1);
    s[strlen(s) - 1] = '\0';
    yylval.str_val = s;
    return STRING_VAL;
}

{ID}    {
    yylval.str_val = strdup(yytext);
    return IDENTIFIER;
}

.   {
    fprintf(stderr,
        "[Lexer Error] Line %d: Unrecognised character '%s'\n",
        line_num, yytext);
    lex_error_count++;
}

%%
