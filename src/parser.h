#pragma once
#include "ast.h"
#include "lexer.h"

struct ParseError {
    int line;
    int col;
    std::string msg;
};

class Parser {
public:
    explicit Parser(const std::vector<Token>& t) : toks(t), pos(0) {}
    std::unique_ptr<Node> parseProgram();

private:
    const std::vector<Token>& toks;
    size_t pos;

    const Token& peek() const;
    const Token& advance();
    bool check(TokType t) const;
    bool match(TokType t);
    const Token& expect(TokType t, const char* what);
    [[noreturn]] void fail(const std::string& msg) const;

    std::unique_ptr<Node> statement();
    std::unique_ptr<Node> expr();
    std::unique_ptr<Node> term();
    std::unique_ptr<Node> factor();
};
