# Test 7: Dependency on a task that does not exist
TASK orphanTask {
    RUN "orphan.sh"
    AFTER nonExistentTask
    IF success
}
