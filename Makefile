# Makefile — TaskLang++ build
CC      = gcc
CFLAGS  = -Wall -g
TARGET  = tasklang

all: $(TARGET)

# 1. Generate parser C source + header from Bison grammar
parser.tab.c parser.tab.h: parser.y
	bison -d -v parser.y

# 2. Generate lexer C source from Flex spec
lex.yy.c: lexer.l parser.tab.h
	flex lexer.l

# 3. Link everything into the executable
$(TARGET): parser.tab.c lex.yy.c
	$(CC) $(CFLAGS) -o $(TARGET) parser.tab.c lex.yy.c -lfl

# ── Convenience targets ───────────────────────────────────────
run_tests: $(TARGET)
	@echo ""; echo "════════════════════════════════════"
	@echo " Running TaskLang++ Test Suite"
	@echo "════════════════════════════════════"
	@for f in tests/*.tl; do \
	    echo ""; \
	    echo ">>> Test: $$f"; \
	    echo "------------------------------------"; \
	    ./$(TARGET) $$f; \
	    echo "------------------------------------"; \
	done

clean:
	rm -f $(TARGET) parser.tab.c parser.tab.h lex.yy.c parser.output

.PHONY: all clean run_tests
