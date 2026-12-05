# Test 15: Task type declarations — EMAIL, SCRIPT, BACKUP
# EMAIL tasks must have NOTIFY, BACKUP must have TIMEOUT, SCRIPT must have RETRY
TASK sendWeeklyReport {
    EMAIL
    RUN "send_report.py"
    EVERY WEEK ON MONDAY AT 08:00
    NOTIFY "reports@company.com"
}

TASK runMigration {
    SCRIPT
    RUN "migrate.sh"
    EVERY DAY AT 03:00
    RETRY 2
}

TASK nightlyBackup {
    BACKUP
    RUN "backup.sh"
    EVERY DAY AT 01:00
    NOTIFY "ops@company.com"
    TIMEOUT 600
}

TASK verifyBackup {
    SCRIPT
    RUN "verify_backup.sh"
    AFTER nightlyBackup
    IF success
    RETRY 1
}
