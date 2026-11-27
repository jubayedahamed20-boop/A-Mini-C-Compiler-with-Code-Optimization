#pragma once
#include <string>
#include <vector>

enum TokType {
    T_INT, T_PRINT, T_ID, T_NUM,
    T_PLUS, T_MINUS, T_STAR, T_SLASH,
    T_ASSIGN, T_LPAREN, T_RPAREN, T_SEMI,
    T_EOF, T_ERROR
};

struct Token {
    TokType type;
    std::string text;
    int line;
    int col;
};

std::vector<Token> tokenize(const std::string& src);
const char* tokName(TokType t);
