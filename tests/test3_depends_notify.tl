# Test 3: Extended features — DEPENDS ON, NOTIFY, RETRY, TIMEOUT
TASK fetchData {
    RUN "fetch.sh"
    EVERY DAY AT 01:00
    TIMEOUT 300
    RETRY 3
}

TASK processData {
    RUN "process.py"
    DEPENDS ON fetchData
    IF success
    NOTIFY "admin@example.com"
    TIMEOUT 600
}

TASK archiveData {
    RUN "archive.sh"
    DEPENDS ON processData
    IF success
    EVERY WEEK ON FRIDAY AT 23:00
}
