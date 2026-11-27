#include "lexer.h"
#include <cctype>

const char* tokName(TokType t) {
    switch (t) {
        case T_INT: return "INT";       case T_PRINT: return "PRINT";
        case T_ID: return "ID";         case T_NUM: return "NUM";
        case T_PLUS: return "PLUS";     case T_MINUS: return "MINUS";
        case T_STAR: return "STAR";     case T_SLASH: return "SLASH";
        case T_ASSIGN: return "ASSIGN"; case T_LPAREN: return "LPAREN";
        case T_RPAREN: return "RPAREN"; case T_SEMI: return "SEMI";
        case T_EOF: return "EOF";       default: return "ERROR";
    }
}

std::vector<Token> tokenize(const std::string& src) {
    std::vector<Token> out;
    size_t i = 0;
    int line = 1, col = 1;

    while (i < src.size()) {
        char c = src[i];

        if (c == '\n') { line++; col = 1; i++; continue; }
        if (isspace((unsigned char)c)) { i++; col++; continue; }

        // skip // comments
        if (c == '/' && i + 1 < src.size() && src[i + 1] == '/') {
            while (i < src.size() && src[i] != '\n') i++;
            continue;
        }

        int startCol = col;

        // identifiers and keywords
        if (isalpha((unsigned char)c) || c == '_') {
            size_t j = i;
            while (j < src.size() && (isalnum((unsigned char)src[j]) || src[j] == '_')) j++;
            std::string word = src.substr(i, j - i);
            TokType t = T_ID;
            if (word == "int") t = T_INT;
            else if (word == "print") t = T_PRINT;
            out.push_back({t, word, line, startCol});
            col += (int)(j - i); i = j;
            continue;
        }

        // numbers
        if (isdigit((unsigned char)c)) {
            size_t j = i;
            while (j < src.size() && isdigit((unsigned char)src[j])) j++;
            out.push_back({T_NUM, src.substr(i, j - i), line, startCol});
            col += (int)(j - i); i = j;
            continue;
        }

        // single-character tokens
        TokType t = T_ERROR;
        switch (c) {
            case '+': t = T_PLUS;   break;  case '-': t = T_MINUS; break;
            case '*': t = T_STAR;   break;  case '/': t = T_SLASH; break;
            case '=': t = T_ASSIGN; break;  case '(': t = T_LPAREN; break;
            case ')': t = T_RPAREN; break;  case ';': t = T_SEMI;  break;
        }
        out.push_back({t, std::string(1, c), line, startCol});
        i++; col++;
    }

    out.push_back({T_EOF, "", line, col});
    return out;
}
