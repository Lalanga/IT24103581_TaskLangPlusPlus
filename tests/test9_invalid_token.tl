# Test 9: Lexer error — invalid character @
TASK emailTask {
    RUN "send_email.py"
    EVERY DAY AT 07:00
    @ invalid_token_here
}
