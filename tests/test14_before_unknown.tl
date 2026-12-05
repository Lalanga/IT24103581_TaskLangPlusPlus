# Test 14: BEFORE targeting an undefined task — semantic error
TASK taskA {
    RUN "a.sh"
    EVERY DAY AT 08:00
    BEFORE ghostTask
}
