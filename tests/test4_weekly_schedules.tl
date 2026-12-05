# Test 4: Weekly schedules, multiple days
TASK mondayMeeting {
    RUN "calendar_invite.sh"
    EVERY MONDAY AT 09:00
}

TASK wednesdayReport {
    RUN "midweek_report.py"
    EVERY WEDNESDAY AT 14:00
}

TASK weekendBackup {
    RUN "full_backup.sh"
    EVERY WEEK ON SATURDAY AT 22:00
    RETRY 2
    NOTIFY "ops@company.com"
}
