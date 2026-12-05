# Test 6: IF failure condition — alert on failure
TASK deployApp {
    RUN "deploy.sh"
    EVERY DAY AT 12:00
    TIMEOUT 120
}

TASK alertOnFailure {
    RUN "alert.py"
    AFTER deployApp
    IF failure
    NOTIFY "oncall@company.com"
}
