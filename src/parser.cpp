#include "parser.h"

static std::string describe(const Token& t) {
    return t.type == T_EOF ? "end of file" : "'" + t.text + "'";
}

const Token& Parser::peek() const { return toks[pos]; }

const Token& Parser::advance() {
    const Token& t = toks[pos];
    if (t.type != T_EOF) pos++;
    return t;
}

bool Parser::check(TokType t) const { return peek().type == t; }

bool Parser::match(TokType t) {
    if (check(t)) { advance(); return true; }
    return false;
}

void Parser::fail(const std::string& msg) const {
    throw ParseError{peek().line, peek().col, msg};
}

const Token& Parser::expect(TokType t, const char* what) {
    if (check(t)) return advance();
    std::string msg = std::string("expected ") + what + " but found " + describe(peek());
    // A missing ';' is easier to understand if we point just after the previous token.
    if (t == T_SEMI && pos > 0) {
        const Token& prev = toks[pos - 1];
        throw ParseError{prev.line, prev.col + (int)prev.text.size(), msg};
    }
    throw ParseError{peek().line, peek().col, msg};
}

std::unique_ptr<Node> Parser::parseProgram() {
    auto prog = std::make_unique<Node>(N_PROGRAM, "program", 1);
    while (!check(T_EOF)) prog->children.push_back(statement());
    return prog;
}

// statement -> "int" ID ("=" expr)? ";" | ID "=" expr ";" | "print" expr ";"
std::unique_ptr<Node> Parser::statement() {
    if (match(T_INT)) {
        const Token& id = expect(T_ID, "a variable name");
        auto n = std::make_unique<Node>(N_DECL, id.text, id.line);
        if (match(T_ASSIGN)) n->left = expr();
        expect(T_SEMI, "';'");
        return n;
    }
    if (check(T_PRINT)) {
        const Token& kw = advance();
        auto n = std::make_unique<Node>(N_PRINT, "print", kw.line);
        n->left = expr();
        expect(T_SEMI, "';'");
        return n;
    }
    if (check(T_ID)) {
        const Token& id = advance();
        auto n = std::make_unique<Node>(N_ASSIGN, id.text, id.line);
        expect(T_ASSIGN, "'='");
        n->left = expr();
        expect(T_SEMI, "';'");
        return n;
    }
    fail("unexpected " + describe(peek()) + " at the start of a statement");
}

// expr -> term (("+" | "-") term)*
std::unique_ptr<Node> Parser::expr() {
    auto left = term();
    while (check(T_PLUS) || check(T_MINUS)) {
        const Token& op = advance();
        auto node = std::make_unique<Node>(N_BINOP, op.text, op.line);
        node->left = std::move(left);
        node->right = term();
        left = std::move(node);
    }
    return left;
}

// term -> factor (("*" | "/") factor)*
std::unique_ptr<Node> Parser::term() {
    auto left = factor();
    while (check(T_STAR) || check(T_SLASH)) {
        const Token& op = advance();
        auto node = std::make_unique<Node>(N_BINOP, op.text, op.line);
        node->left = std::move(left);
        node->right = factor();
        left = std::move(node);
    }
    return left;
}

// factor -> NUM | ID | "(" expr ")"
std::unique_ptr<Node> Parser::factor() {
    if (check(T_NUM)) {
        const Token& t = advance();
        return std::make_unique<Node>(N_NUM, t.text, t.line);
    }
    if (check(T_ID)) {
        const Token& t = advance();
        return std::make_unique<Node>(N_VAR, t.text, t.line);
    }
    if (match(T_LPAREN)) {
        auto e = expr();
        expect(T_RPAREN, "')'");
        return e;
    }
    fail("expected a number, a variable or '(' but found " + describe(peek()));
}
