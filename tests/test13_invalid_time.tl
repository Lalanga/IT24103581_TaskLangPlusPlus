# Test 13: Invalid time values — 99:99 and 25:61 should be rejected
TASK badTime {
    RUN "script.sh"
    EVERY DAY AT 99:99
}
