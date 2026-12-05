# Test 10: Full CI/CD pipeline simulation
# lint -> test -> build -> deploy -> notify

TASK lint {
    RUN "lint.sh"
    EVERY DAY AT 08:00
}

TASK test {
    RUN "run_tests.sh"
    AFTER lint
    IF success
    RETRY 2
    TIMEOUT 300
}

TASK build {
    RUN "build.sh"
    AFTER test
    IF success
    TIMEOUT 600
}

TASK deploy {
    RUN "deploy.sh"
    AFTER build
    IF success
    TIMEOUT 120
}

TASK notifyTeam {
    RUN "notify.py"
    AFTER deploy
    IF success
    NOTIFY "team@company.com"
}

TASK alertOnError {
    RUN "alert.py"
    AFTER deploy
    IF failure
    NOTIFY "oncall@company.com"
}
