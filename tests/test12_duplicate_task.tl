# Test 12: Duplicate task name — should be a hard error
TASK backupDB {
    RUN "backup.sh"
    EVERY DAY AT 02:00
}

TASK backupDB {
    RUN "backup2.sh"
    EVERY DAY AT 03:00
}
