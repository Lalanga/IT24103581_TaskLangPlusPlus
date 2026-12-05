# TaskLang++ — Build & Run Instructions

## Prerequisites

### Linux / WSL (Ubuntu)
```bash
sudo apt-get install flex bison gcc make
```

### macOS
```bash
brew install flex bison gcc make
```

### Windows
Use WSL (Windows Subsystem for Linux) with Ubuntu — recommended.
Alternatively install MSYS2 from https://www.msys2.org and run:
```bash
pacman -S mingw-w64-x86_64-gcc make flex bison
```

---

## Build

```bash
make
```

This runs three steps automatically:
1. `bison -d -v parser.y`  — generates parser.tab.c + parser.tab.h
2. `flex lexer.l`           — generates lex.yy.c
3. `gcc ...`                — links everything into the `tasklang` executable

---

## Run a single input file

```bash
./tasklang tests/test1_simple_daily.tl
./tasklang tests/test2_workflow_conditions.tl
./tasklang tests/test5_circular_dependency.tl
```

---

## Run all tests

```bash
make run_tests
```

---

## Test files

| File | What it tests |
|---|---|
| test1_simple_daily.tl        | Basic daily recurring task |
| test2_workflow_conditions.tl | Multi-task chain with IF success |
| test3_depends_notify.tl      | DEPENDS ON, NOTIFY, RETRY, TIMEOUT |
| test4_weekly_schedules.tl    | Weekly day-name schedules |
| test5_circular_dependency.tl | Circular dependency detection |
| test6_failure_condition.tl   | IF failure branch |
| test7_unknown_dependency.tl  | Dependency on undefined task |
| test8_invalid_syntax.tl      | Missing RUN argument (parser error) |
| test9_invalid_token.tl       | Bad character @ (lexer error) |
| test10_cicd_pipeline.tl      | Full 6-task CI/CD pipeline |
| test11_before_enforcement.tl | BEFORE resolved as inverse dependency |
| test12_duplicate_task.tl     | Duplicate task name (hard error) |
| test13_invalid_time.tl       | Out-of-range time 99:99 (lexer error) |
| test14_before_unknown.tl     | BEFORE targeting undefined task |
| test15_task_types.tl         | Task type declarations (EMAIL, SCRIPT, BACKUP) with type-specific constraints (NOTIFY, RETRY, TIMEOUT) |
| system_maintenance.tl        | Full 8-task system maintenance workflow with chained dependencies, IF success/failure conditions, RETRY, TIMEOUT, and EMAIL/SCRIPT/BACKUP task types |

---

## Clean build artefacts

```bash
make clean
```
