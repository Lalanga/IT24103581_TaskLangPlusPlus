%{
/*
 * parser.y — TaskLang++ Parser  (improved)
 *
 * Changes from v1:
 *   1. BEFORE enforcement — stores the "before" target on the current
 *      task; a post-processing step adds a forward dependency on the
 *      referenced task so it runs AFTER the current one.
 *   2. Duplicate task names are now a hard semantic error (YYABORT).
 *   3. Lexer error propagation — main() checks lex_error_count and
 *      exits with failure if the lexer saw any bad characters/times.
 *   4. Time validation is done in the lexer (see lexer.l); the parser
 *      receives only valid TIME_VAL tokens.
 */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

void yyerror(const char *s);
int  yylex(void);
extern int line_num;
extern int lex_error_count;   /* from lexer.l */

/* ═══════════════════════════════════════════════════════════════
   Data structures
   ═══════════════════════════════════════════════════════════════ */

#define MAX_TASKS 64

typedef struct {
    char *name;
    char *script;
    char *task_type;     /* optional: EMAIL, SCRIPT, BACKUP     */
    char *schedule;
    char *dependency;    /* set by AFTER or DEPENDS ON          */
    char *before_target; /* set by BEFORE — we must run before  */
    char *condition;
    char *notify;
    int   retry;
    int   timeout;
} Task;

static Task tasks[MAX_TASKS];
static int  task_count = 0;
static int  semantic_errors = 0;   /* hard semantic error counter */

/* ── Helpers ────────────────────────────────────────────────── */

static Task *find_task(const char *name) {
    for (int i = 0; i < task_count; i++)
        if (strcmp(tasks[i].name, name) == 0) return &tasks[i];
    return NULL;
}

static Task *current_task(void) {
    return task_count > 0 ? &tasks[task_count - 1] : NULL;
}

static int task_index(const char *name) {
    for (int i = 0; i < task_count; i++)
        if (strcmp(tasks[i].name, name) == 0) return i;
    return -1;
}

/* ── BEFORE post-processing ─────────────────────────────────────
   For every task T that has a before_target B:
     "T runs BEFORE B"  ≡  "B depends on T"
   So we set B->dependency = T->name (if B doesn't already have
   a dependency, to avoid overwriting an existing one).           */
static void resolve_before_stmts(void) {
    for (int i = 0; i < task_count; i++) {
        if (!tasks[i].before_target) continue;
        const char *target_name = tasks[i].before_target;
        Task *target = find_task(target_name);
        if (!target) {
            fprintf(stderr,
                "[Semantic Error] Task '%s' declares BEFORE '%s', "
                "but '%s' is not defined.\n",
                tasks[i].name, target_name, target_name);
            semantic_errors++;
            continue;
        }
        if (target->dependency) {
            /* target already has a dependency — hard error, consistent with BUG-01 fix */
            fprintf(stderr,
                "[Semantic Error] Task '%s' already has a dependency "
                "('%s'); BEFORE declaration from '%s' conflicts. "
                "Use AFTER on the target task instead.\n",
                target->name, target->dependency, tasks[i].name);
            semantic_errors++;
        } else {
            target->dependency = strdup(tasks[i].name);
            printf("[Info] BEFORE resolved: '%s' now depends on '%s'.\n",
                   target->name, tasks[i].name);
        }
    }
}

/* ── Topological sort + circular dependency detection ───────── */
static int colour[MAX_TASKS];
static int topo[MAX_TASKS];
static int topo_top    = 0;
static int cycle_detected = 0;
static int dfs_path[MAX_TASKS];
static int dfs_path_len = 0;

static void dfs(int u) {
    colour[u] = 1;
    dfs_path[dfs_path_len++] = u;
    const char *dep = tasks[u].dependency;
    if (dep) {
        int v = task_index(dep);
        if (v < 0) {
            fprintf(stderr,
                "[Semantic Error] Task '%s' depends on unknown task '%s'.\n",
                tasks[u].name, dep);
            semantic_errors++;
        } else if (colour[v] == 1) {
            fprintf(stderr, "[Semantic Error] Circular dependency detected: ");
            int start = 0;
            while (start < dfs_path_len && dfs_path[start] != v) start++;
            for (int i = start; i < dfs_path_len; i++)
                fprintf(stderr, "%s -> ", tasks[dfs_path[i]].name);
            fprintf(stderr, "%s\n", tasks[v].name);
            cycle_detected = 1;
        } else if (colour[v] == 0) {
            dfs(v);
        }
    }
    dfs_path_len--;
    colour[u] = 2;
    topo[topo_top++] = u;
}

/* ── Type-specific semantic validation ───────────────────────── */
static void validate_task_types(void) {
    for (int i = 0; i < task_count; i++) {
        Task *t = &tasks[i];
        if (!t->task_type) continue;

        if (strcmp(t->task_type, "EMAIL") == 0 && !t->notify) {
            fprintf(stderr,
                "[Semantic Error] Task '%s' is declared as EMAIL but has no "
                "NOTIFY address. EMAIL tasks must specify a recipient "
                "(e.g. NOTIFY \"user@example.com\").\n",
                t->name);
            semantic_errors++;
        }

        if (strcmp(t->task_type, "BACKUP") == 0 && t->timeout < 0) {
            fprintf(stderr,
                "[Semantic Error] Task '%s' is declared as BACKUP but has no "
                "TIMEOUT. BACKUP tasks must specify a timeout duration "
                "(e.g. TIMEOUT 600).\n",
                t->name);
            semantic_errors++;
        }

        if (strcmp(t->task_type, "SCRIPT") == 0 && t->retry < 0) {
            fprintf(stderr,
                "[Semantic Error] Task '%s' is declared as SCRIPT but has no "
                "RETRY count. SCRIPT tasks must specify a retry policy "
                "(e.g. RETRY 3).\n",
                t->name);
            semantic_errors++;
        }
    }
}

static void resolve_execution_order(void) {
    /* First enforce BEFORE statements */
    resolve_before_stmts();
    /* Then validate type-specific constraints */
    validate_task_types();

    memset(colour, 0, sizeof(int) * task_count);
    topo_top      = 0;
    cycle_detected = 0;
    dfs_path_len  = 0;
    for (int i = 0; i < task_count; i++)
        if (colour[i] == 0) dfs(i);
}

static void print_execution_summary(void) {
    printf("\nParsing TaskLang++ input...\n\n");

    if (cycle_detected) {
        printf("[Aborted] Circular dependency found — cannot execute.\n");
        return;
    }
    if (semantic_errors > 0) {
        printf("[Aborted] %d semantic error(s) found — cannot execute.\n",
               semantic_errors);
        return;
    }

    printf("--- EXECUTION START ---\n");

    for (int k = 0; k < topo_top; k++) {
        int i   = topo[k];
        Task *t = &tasks[i];
        printf("\nExecuting Task: %s\n", t->name);
        if (t->task_type)
            printf("  Type: %s\n",        t->task_type);
        printf("  Script: \"%s\"\n",  t->script   ? t->script   : "(none)");
        printf("  Schedule: %s\n",    t->schedule ? t->schedule : "(none)");
        if (t->dependency)
            printf("  Depends on: %s\n",  t->dependency);
        if (t->condition)
            printf("  Condition: %s\n",   t->condition);
        if (t->notify)
            printf("  Notify: %s\n",      t->notify);
        if (t->retry >= 0)
            printf("  Retry: %d times\n", t->retry);
        if (t->timeout >= 0)
            printf("  Timeout: %d seconds\n", t->timeout);
    }

    printf("\n--- EXECUTION COMPLETE ---\n");
}

static void reset_tasks(void) {
    for (int i = 0; i < task_count; i++) {
        free(tasks[i].name);
        free(tasks[i].script);
        free(tasks[i].task_type);
        free(tasks[i].schedule);
        free(tasks[i].dependency);
        free(tasks[i].before_target);
        free(tasks[i].condition);
        free(tasks[i].notify);
    }
    task_count      = 0;
    /* semantic_errors and cycle_detected intentionally NOT reset here — */
    /* main() checks them after yyparse() returns.                        */
}

%}

%union {
    char *str_val;
    int   int_val;
}

%token TASK RUN EVERY DAY WEEK AT ON AFTER BEFORE DEPENDS IF
%token SUCCESS FAILURE NOTIFY RETRY TIMEOUT_KW EMAIL SCRIPT BACKUP
%token LBRACE RBRACE
%token MONDAY TUESDAY WEDNESDAY THURSDAY FRIDAY SATURDAY SUNDAY

%token <str_val> IDENTIFIER STRING_VAL TIME_VAL
%token <int_val> NUMBER

%type <str_val> schedule_stmt day_name condition_expr

%%

/* ════════════════════════════════════════════════════════════════
   Grammar rules
   ════════════════════════════════════════════════════════════════ */

program
    : task_list
        {
            resolve_execution_order();
            print_execution_summary();
            reset_tasks();
        }
    | /* empty */
        {
            fprintf(stderr,
                "[Semantic Error] No tasks defined — "
                "input file is empty or contains only comments.\n");
            semantic_errors++;
        }
    ;

task_list
    : task_block
    | task_list task_block
    ;

task_block
    : TASK IDENTIFIER LBRACE
        {
            if (task_count >= MAX_TASKS) {
                yyerror("Too many tasks (max 64)");
                YYABORT;
            }
            /* ── IMPROVEMENT 2: duplicate name is a hard error ── */
            if (find_task($2)) {
                fprintf(stderr,
                    "[Semantic Error] Line %d: Duplicate task name '%s'. "
                    "Task names must be unique.\n",
                    line_num, $2);
                semantic_errors++;
                free($2);
                YYABORT;
            }
            Task *t        = &tasks[task_count++];
            t->name        = $2;
            t->script      = NULL;
            t->task_type   = NULL;
            t->schedule    = NULL;
            t->dependency  = NULL;
            t->before_target = NULL;
            t->condition   = NULL;
            t->notify      = NULL;
            t->retry       = -1;
            t->timeout     = -1;
        }
      statement_list RBRACE
        {
            Task *t = current_task();
            if (!t->script) {
                fprintf(stderr,
                    "[Semantic Error] Task '%s' has no RUN statement. "
                    "Every task must specify a script to execute.\n",
                    t->name);
                semantic_errors++;
            }
        }
    ;

statement_list
    : statement
    | statement_list statement
    ;

statement
    : run_stmt
    | schedule_stmt  { free($1); }
    | after_stmt
    | before_stmt
    | depends_stmt
    | if_stmt
    | notify_stmt
    | retry_stmt
    | timeout_stmt
    | type_stmt
    ;

/* ── TYPE ─────────────────────────────────────────────────────── */
type_stmt
    : EMAIL
        {
            Task *t = current_task();
            if (t->task_type) {
                fprintf(stderr,
                    "[Semantic Error] Line %d: Task '%s' already has type "
                    "'%s'; cannot also declare EMAIL. "
                    "Only one type declaration allowed per task.\n",
                    line_num, t->name, t->task_type);
                semantic_errors++;
            } else {
                t->task_type = strdup("EMAIL");
            }
        }
    | SCRIPT
        {
            Task *t = current_task();
            if (t->task_type) {
                fprintf(stderr,
                    "[Semantic Error] Line %d: Task '%s' already has type "
                    "'%s'; cannot also declare SCRIPT. "
                    "Only one type declaration allowed per task.\n",
                    line_num, t->name, t->task_type);
                semantic_errors++;
            } else {
                t->task_type = strdup("SCRIPT");
            }
        }
    | BACKUP
        {
            Task *t = current_task();
            if (t->task_type) {
                fprintf(stderr,
                    "[Semantic Error] Line %d: Task '%s' already has type "
                    "'%s'; cannot also declare BACKUP. "
                    "Only one type declaration allowed per task.\n",
                    line_num, t->name, t->task_type);
                semantic_errors++;
            } else {
                t->task_type = strdup("BACKUP");
            }
        }
    ;

/* ── RUN ─────────────────────────────────────────────────────── */
run_stmt
    : RUN STRING_VAL
        {
            Task *t = current_task();
            if (t->script) {
                fprintf(stderr,
                    "[Semantic Warning] Multiple RUN in task '%s' "
                    "— keeping last.\n", t->name);
                free(t->script);
            }
            t->script = $2;
        }
    | RUN IDENTIFIER
        {
            Task *t = current_task();
            if (t->script) { free(t->script); }
            t->script = $2;
        }
    ;

/* ── Schedule ────────────────────────────────────────────────── */
schedule_stmt
    : EVERY DAY AT TIME_VAL
        {
            char buf[64];
            snprintf(buf, sizeof(buf), "EVERY DAY AT %s", $4);
            free($4);
            Task *t = current_task();
            free(t->schedule);
            t->schedule = strdup(buf);
            $$ = strdup(buf);
        }
    | EVERY WEEK ON day_name AT TIME_VAL
        {
            char buf[80];
            snprintf(buf, sizeof(buf), "EVERY WEEK ON %s AT %s", $4, $6);
            free($4); free($6);
            Task *t = current_task();
            free(t->schedule);
            t->schedule = strdup(buf);
            $$ = strdup(buf);
        }
    | EVERY day_name AT TIME_VAL
        {
            char buf[80];
            snprintf(buf, sizeof(buf), "EVERY %s AT %s", $2, $4);
            free($2); free($4);
            Task *t = current_task();
            free(t->schedule);
            t->schedule = strdup(buf);
            $$ = strdup(buf);
        }
    | AT TIME_VAL
        {
            char buf[32];
            snprintf(buf, sizeof(buf), "AT %s", $2);
            free($2);
            Task *t = current_task();
            free(t->schedule);
            t->schedule = strdup(buf);
            $$ = strdup(buf);
        }
    ;

day_name
    : MONDAY    { $$ = strdup("MONDAY");    }
    | TUESDAY   { $$ = strdup("TUESDAY");   }
    | WEDNESDAY { $$ = strdup("WEDNESDAY"); }
    | THURSDAY  { $$ = strdup("THURSDAY");  }
    | FRIDAY    { $$ = strdup("FRIDAY");    }
    | SATURDAY  { $$ = strdup("SATURDAY");  }
    | SUNDAY    { $$ = strdup("SUNDAY");    }
    ;

/* ── Dependencies ────────────────────────────────────────────── */
after_stmt
    : AFTER IDENTIFIER
        {
            Task *t = current_task();
            if (t->dependency) {
                fprintf(stderr,
                    "[Semantic Error] Line %d: Task '%s' already has a "
                    "dependency ('%s'); cannot also declare AFTER '%s'. "
                    "Use only one of AFTER / DEPENDS ON per task.\n",
                    line_num, t->name, t->dependency, $2);
                semantic_errors++;
                free($2);
            } else {
                t->dependency = $2;
            }
        }
    ;

/* ── IMPROVEMENT 1: BEFORE now stores the target for post-processing */
before_stmt
    : BEFORE IDENTIFIER
        {
            Task *t = current_task();
            free(t->before_target);
            t->before_target = $2;   /* resolved after all tasks parsed */
        }
    ;

depends_stmt
    : DEPENDS ON IDENTIFIER
        {
            Task *t = current_task();
            if (t->dependency) {
                fprintf(stderr,
                    "[Semantic Error] Line %d: Task '%s' already has a "
                    "dependency ('%s'); cannot also declare DEPENDS ON '%s'. "
                    "Use only one of AFTER / DEPENDS ON per task.\n",
                    line_num, t->name, t->dependency, $3);
                semantic_errors++;
                free($3);
            } else {
                t->dependency = $3;
            }
        }
    ;

/* ── Condition ───────────────────────────────────────────────── */
if_stmt
    : IF condition_expr
        {
            Task *t = current_task();
            free(t->condition);
            t->condition = $2;
        }
    ;

condition_expr
    : SUCCESS { $$ = strdup("success"); }
    | FAILURE { $$ = strdup("failure"); }
    ;

/* ── Optional extras ─────────────────────────────────────────── */
notify_stmt
    : NOTIFY STRING_VAL
        {
            Task *t = current_task();
            free(t->notify);
            t->notify = $2;
        }
    ;

retry_stmt
    : RETRY NUMBER
        {
            current_task()->retry = $2;
        }
    ;

timeout_stmt
    : TIMEOUT_KW NUMBER
        {
            current_task()->timeout = $2;
        }
    ;

%%

/* ════════════════════════════════════════════════════════════════
   Error handler
   ════════════════════════════════════════════════════════════════ */
void yyerror(const char *s) {
    fprintf(stderr, "[Parser Error] Line %d: %s\n", line_num, s);
}

/* ════════════════════════════════════════════════════════════════
   main
   ════════════════════════════════════════════════════════════════ */
int main(int argc, char *argv[]) {
    extern FILE *yyin;
    if (argc > 1) {
        yyin = fopen(argv[1], "r");
        if (!yyin) { perror(argv[1]); return 1; }
        printf("Input file: %s\n", argv[1]);
    } else {
        printf("Reading from stdin (Ctrl+D to end)...\n");
    }

    int parse_result = yyparse();

    if (argc > 1 && yyin) fclose(yyin);

    /* ── Fail hard if lexer saw bad characters/times ─────────── */
    if (lex_error_count > 0) {
        fprintf(stderr,
            "[Fatal] %d lexical error(s) — input rejected.\n",
            lex_error_count);
        return 1;
    }

    /* ── Fail hard on semantic errors (circular deps, unknown
          deps, duplicate tasks, bad BEFORE targets) ────────────
       cycle_detected and semantic_errors are set during
       resolve_execution_order() which runs inside yyparse().
       parse_result alone is 0 even when these fire, so we
       check them explicitly here.                               */
    if (cycle_detected > 0 || semantic_errors > 0) {
        return 1;
    }

    return parse_result;
}
