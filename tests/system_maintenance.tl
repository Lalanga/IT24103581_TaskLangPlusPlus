# System Maintenance Workflow

TASK healthCheck {
    SCRIPT
    RUN "health_check.sh"
    EVERY DAY AT 01:00
    RETRY 2
    TIMEOUT 60
}

TASK cleanTempFiles {
    SCRIPT
    RUN "cleanup_tmp.sh"
    AFTER healthCheck
    IF success
    RETRY 1
    TIMEOUT 120
}

TASK backupDatabase {
    BACKUP
    RUN "backup_db.sh"
    AFTER cleanTempFiles
    IF success
    TIMEOUT 600
    NOTIFY "ops@company.com"
}

TASK verifyBackup {
    SCRIPT
    RUN "verify_backup.sh"
    AFTER backupDatabase
    IF success
    RETRY 3
    TIMEOUT 120
}

TASK notifySuccess {
    EMAIL
    RUN "send_report.py"
    AFTER verifyBackup
    IF success
    NOTIFY "admin@company.com"
}

TASK alertBackupFailure {
    EMAIL
    RUN "send_alert.py"
    AFTER backupDatabase
    IF failure
    NOTIFY "oncall@company.com"
}

TASK weeklyDeepClean {
    SCRIPT
    RUN "deep_clean.sh"
    EVERY WEEK ON SUNDAY AT 23:00
    RETRY 1
    TIMEOUT 300
}

TASK archiveLogs {
    BACKUP
    RUN "archive_logs.sh"
    AFTER weeklyDeepClean
    IF success
    TIMEOUT 180
    NOTIFY "ops@company.com"
}
