# Test 11: BEFORE enforcement
# setupDB declares it runs BEFORE initApp.
# After post-processing, initApp should depend on setupDB.

TASK setupDB {
    RUN "setup_db.sh"
    EVERY DAY AT 05:00
    BEFORE initApp
}

TASK initApp {
    RUN "init.sh"
    EVERY DAY AT 06:00
}
