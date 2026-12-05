# Test 5: Circular dependency — should be detected and reported
# taskA -> taskB -> taskC -> taskA  (cycle!)
TASK taskA {
    RUN "a.sh"
    AFTER taskC
}

TASK taskB {
    RUN "b.sh"
    AFTER taskA
}

TASK taskC {
    RUN "c.sh"
    AFTER taskB
}
