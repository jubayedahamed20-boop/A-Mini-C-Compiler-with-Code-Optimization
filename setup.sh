#!/bin/bash
mkdir -p src tests

cat > src/lexer.h << 'EOF'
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
EOF

cat > src/lexer.cpp << 'EOF'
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
EOF

cat > src/ast.h << 'EOF'
#pragma once
#include <memory>
#include <string>
#include <utility>
#include <vector>

enum NodeKind { N_PROGRAM, N_DECL, N_ASSIGN, N_PRINT, N_NUM, N_VAR, N_BINOP };

// How each kind uses the fields:
//   N_PROGRAM : children = the statements
//   N_DECL    : text = variable name, left = initial value (may be null)
//   N_ASSIGN  : text = variable name, left = new value
//   N_PRINT   : left = the expression to print
//   N_NUM     : text = the digits
//   N_VAR     : text = variable name
//   N_BINOP   : text = "+", "-", "*" or "/", left and right = the operands
struct Node {
    NodeKind kind;
    std::string text;
    int line;
    std::unique_ptr<Node> left, right;
    std::vector<std::unique_ptr<Node>> children;

    Node(NodeKind k, std::string t, int ln) : kind(k), text(std::move(t)), line(ln) {}
};

void printAst(const Node* n, int depth = 0);
EOF

cat > src/ast.cpp << 'EOF'
#include "ast.h"
#include <iostream>

void printAst(const Node* n, int depth) {
    if (!n) return;
    std::cout << std::string(depth * 2, ' ');
    switch (n->kind) {
        case N_PROGRAM: std::cout << "Program"; break;
        case N_DECL:    std::cout << "Declare " << n->text; break;
        case N_ASSIGN:  std::cout << "Assign " << n->text; break;
        case N_PRINT:   std::cout << "Print"; break;
        case N_NUM:     std::cout << "Num " << n->text; break;
        case N_VAR:     std::cout << "Var " << n->text; break;
        case N_BINOP:   std::cout << "BinOp " << n->text; break;
    }
    std::cout << "\n";
    for (const auto& c : n->children) printAst(c.get(), depth + 1);
    printAst(n->left.get(), depth + 1);
    printAst(n->right.get(), depth + 1);
}
EOF

cat > src/parser.h << 'EOF'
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
EOF

cat > src/parser.cpp << 'EOF'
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
EOF

cat > src/semantic.h << 'EOF'
#pragma once
#include <string>
#include <vector>
#include "ast.h"

struct Symbol {
    std::string name;
    std::string type;
    int line;    // line where it was declared
    int scope;   // 0 = global. Used later when blocks and functions are added.
};

struct SemanticError {
    int line;
    std::string msg;
};

class Semantic {
public:
    bool analyze(const Node* program);  // returns true if there are no errors
    const std::vector<SemanticError>& errors() const { return errs; }
    const std::vector<Symbol>& symbols() const { return table; }

private:
    std::vector<Symbol> table;
    std::vector<SemanticError> errs;

    const Symbol* lookup(const std::string& name) const;
    void visitStatement(const Node* n);
    void visitExpr(const Node* n);
};

void printSymbols(const std::vector<Symbol>& table);
EOF

cat > src/semantic.cpp << 'EOF'
#include "semantic.h"
#include <iomanip>
#include <iostream>

const Symbol* Semantic::lookup(const std::string& name) const {
    for (const Symbol& s : table)
        if (s.name == name) return &s;
    return nullptr;
}

bool Semantic::analyze(const Node* program) {
    for (const auto& st : program->children) visitStatement(st.get());
    return errs.empty();
}

void Semantic::visitStatement(const Node* n) {
    switch (n->kind) {
        case N_DECL: {
            // Check the initial value first, so "int a = a + 1;" is an error.
            if (n->left) visitExpr(n->left.get());
            const Symbol* old = lookup(n->text);
            if (old)
                errs.push_back({n->line, "variable '" + n->text +
                                "' is already declared on line " + std::to_string(old->line)});
            else
                table.push_back({n->text, "int", n->line, 0});
            break;
        }
        case N_ASSIGN:
            if (!lookup(n->text))
                errs.push_back({n->line, "variable '" + n->text + "' is used before it is declared"});
            visitExpr(n->left.get());
            break;
        case N_PRINT:
            visitExpr(n->left.get());
            break;
        default:
            break;
    }
}

void Semantic::visitExpr(const Node* n) {
    if (!n) return;
    switch (n->kind) {
        case N_VAR:
            if (!lookup(n->text))
                errs.push_back({n->line, "variable '" + n->text + "' is used before it is declared"});
            break;
        case N_BINOP:
            visitExpr(n->left.get());
            visitExpr(n->right.get());
            // dividing by the constant 0 is always an error
            if (n->text == "/" && n->right->kind == N_NUM &&
                n->right->text.find_first_not_of('0') == std::string::npos)
                errs.push_back({n->line, "division by zero"});
            break;
        default:
            break;
    }
}

void printSymbols(const std::vector<Symbol>& table) {
    std::cout << std::left << std::setw(10) << "Name" << std::setw(8) << "Type"
              << std::setw(8) << "Scope" << "Line\n";
    for (const Symbol& s : table)
        std::cout << std::setw(10) << s.name << std::setw(8) << s.type
                  << std::setw(8) << s.scope << s.line << "\n";
}
EOF

cat > src/tac.h << 'EOF'
#pragma once
#include <set>
#include <string>
#include <vector>
#include "ast.h"
#include "semantic.h"

enum Op { OP_COPY, OP_ADD, OP_SUB, OP_MUL, OP_DIV, OP_PRINT };

//  OP_COPY :  result = arg1
//  OP_ADD  :  result = arg1 + arg2   (same for SUB, MUL, DIV)
//  OP_PRINT:  print arg1             (result is empty)
struct Instr {
    Op op;
    std::string result;
    std::string arg1;
    std::string arg2;
};

// True for "5" and "-5". The optimizer will use this to find constants.
inline bool isNumber(const std::string& s) {
    size_t i = (!s.empty() && s[0] == '-') ? 1 : 0;
    return i < s.size() && s.find_first_not_of("0123456789", i) == std::string::npos;
}

class TacGen {
public:
    std::vector<Instr> generate(const Node* program, const std::vector<Symbol>& symbols);

private:
    std::vector<Instr> code;
    std::set<std::string> userNames;  // so a temporary never reuses a user's variable name
    int tempCount = 0;

    std::string newTemp();
    void emit(Op op, const std::string& result, const std::string& a1 = "",
              const std::string& a2 = "");
    void stmt(const Node* n);
    std::string expr(const Node* n);  // returns the name or number that holds the value
};

std::string instrToString(const Instr& in);
void printTac(const std::vector<Instr>& code);
EOF

cat > src/tac.cpp << 'EOF'
#include "tac.h"
#include <iomanip>
#include <iostream>

std::string TacGen::newTemp() {
    std::string name;
    do { name = "t" + std::to_string(++tempCount); } while (userNames.count(name));
    return name;
}

void TacGen::emit(Op op, const std::string& result, const std::string& a1,
                  const std::string& a2) {
    code.push_back({op, result, a1, a2});
}

std::vector<Instr> TacGen::generate(const Node* program, const std::vector<Symbol>& symbols) {
    for (const Symbol& s : symbols) userNames.insert(s.name);
    for (const auto& st : program->children) stmt(st.get());
    return code;
}

void TacGen::stmt(const Node* n) {
    switch (n->kind) {
        case N_DECL:
            // "int a;" with no value produces no instruction
            if (n->left) emit(OP_COPY, n->text, expr(n->left.get()));
            break;
        case N_ASSIGN:
            emit(OP_COPY, n->text, expr(n->left.get()));
            break;
        case N_PRINT:
            emit(OP_PRINT, "", expr(n->left.get()));
            break;
        default:
            break;
    }
}

std::string TacGen::expr(const Node* n) {
    switch (n->kind) {
        case N_NUM:
        case N_VAR:
            return n->text;  // already a name or a number, no instruction needed
        case N_BINOP: {
            std::string l = expr(n->left.get());
            std::string r = expr(n->right.get());
            Op op = OP_ADD;
            if (n->text == "-") op = OP_SUB;
            else if (n->text == "*") op = OP_MUL;
            else if (n->text == "/") op = OP_DIV;
            std::string t = newTemp();
            emit(op, t, l, r);
            return t;
        }
        default:
            return "";
    }
}

std::string instrToString(const Instr& in) {
    switch (in.op) {
        case OP_COPY:  return in.result + " = " + in.arg1;
        case OP_ADD:   return in.result + " = " + in.arg1 + " + " + in.arg2;
        case OP_SUB:   return in.result + " = " + in.arg1 + " - " + in.arg2;
        case OP_MUL:   return in.result + " = " + in.arg1 + " * " + in.arg2;
        case OP_DIV:   return in.result + " = " + in.arg1 + " / " + in.arg2;
        case OP_PRINT: return "print " + in.arg1;
    }
    return "";
}

void printTac(const std::vector<Instr>& code) {
    for (size_t i = 0; i < code.size(); i++)
        std::cout << std::setw(3) << (i + 1) << ":  " << instrToString(code[i]) << "\n";
}
EOF

cat > src/interpreter.h << 'EOF'
#pragma once
#include <string>
#include <vector>
#include "tac.h"

struct RunResult {
    bool ok = true;
    std::string error;
    std::vector<long long> output;  // every value printed by "print"
    long long executed = 0;         // how many instructions ran
};

RunResult runTac(const std::vector<Instr>& code);
EOF

cat > src/interpreter.cpp << 'EOF'
#include "interpreter.h"
#include <map>
#include <stdexcept>

RunResult runTac(const std::vector<Instr>& code) {
    RunResult r;
    std::map<std::string, long long> vars;

    // A number gives its own value. A name gives what is stored for it.
    // A variable that was never set is 0.
    auto value = [&](const std::string& s) -> long long {
        if (isNumber(s)) return std::stoll(s);  // throws out_of_range for huge numbers
        auto it = vars.find(s);
        return it == vars.end() ? 0 : it->second;
    };

    try {
        for (size_t pc = 0; pc < code.size(); pc++) {
            const Instr& in = code[pc];
            r.executed++;
            switch (in.op) {
                case OP_COPY: vars[in.result] = value(in.arg1); break;
                case OP_ADD:  vars[in.result] = value(in.arg1) + value(in.arg2); break;
                case OP_SUB:  vars[in.result] = value(in.arg1) - value(in.arg2); break;
                case OP_MUL:  vars[in.result] = value(in.arg1) * value(in.arg2); break;
                case OP_DIV: {
                    long long b = value(in.arg2);
                    if (b == 0) {
                        r.ok = false;
                        r.error = "Runtime error at instruction " + std::to_string(pc + 1) +
                                  ": division by zero";
                        return r;
                    }
                    vars[in.result] = value(in.arg1) / b;
                    break;
                }
                case OP_PRINT: r.output.push_back(value(in.arg1)); break;
            }
        }
    } catch (const std::out_of_range&) {
        r.ok = false;
        r.error = "Runtime error: a number is too large";
    }
    return r;
}
EOF

cat > src/main.cpp << 'EOF'
#include <fstream>
#include <iostream>
#include <sstream>
#include "ast.h"
#include "interpreter.h"
#include "lexer.h"
#include "parser.h"
#include "semantic.h"
#include "tac.h"

int main(int argc, char** argv) {
    bool showTokens = false, showAst = false, showSymbols = false, showTac = false;
    bool doRun = false, showStats = false;
    std::string path;
    for (int i = 1; i < argc; i++) {
        std::string a = argv[i];
        if (a == "--tokens") showTokens = true;
        else if (a == "--ast") showAst = true;
        else if (a == "--symbols") showSymbols = true;
        else if (a == "--tac") showTac = true;
        else if (a == "--run") doRun = true;
        else if (a == "--stats") showStats = true;
        else path = a;
    }
    if (path.empty()) {
        std::cerr << "usage: minicc [--tokens] [--ast] [--symbols] [--tac] [--run] [--stats] file.c\n";
        return 1;
    }

    std::ifstream f(path);
    if (!f) { std::cerr << "cannot open " << path << "\n"; return 1; }
    std::stringstream ss;
    ss << f.rdbuf();

    // Phase 1: lexical analysis
    std::vector<Token> tokens = tokenize(ss.str());
    bool bad = false;
    for (const Token& t : tokens) {
        if (t.type == T_ERROR) {
            std::cerr << "Lexical error at line " << t.line << ", column " << t.col
                      << ": unexpected '" << t.text << "'\n";
            bad = true;
        }
    }
    if (bad) return 1;
    if (showTokens) {
        for (const Token& t : tokens)
            std::cout << t.line << ":" << t.col << "  " << tokName(t.type)
                      << "  '" << t.text << "'\n";
    }

    // Phase 2: syntax analysis
    std::unique_ptr<Node> program;
    try {
        Parser parser(tokens);
        program = parser.parseProgram();
    } catch (const ParseError& e) {
        std::cerr << "Syntax error at line " << e.line << ", column " << e.col
                  << ": " << e.msg << "\n";
        return 1;
    }
    if (showAst) printAst(program.get());

    // Phase 3: semantic analysis
    Semantic sem;
    bool ok = sem.analyze(program.get());
    if (showSymbols) printSymbols(sem.symbols());
    for (const SemanticError& e : sem.errors())
        std::cerr << "Semantic error at line " << e.line << ": " << e.msg << "\n";
    if (!ok) return 1;

    // Phase 4: intermediate code (three-address code)
    TacGen gen;
    std::vector<Instr> code = gen.generate(program.get(), sem.symbols());
    if (showTac) printTac(code);

    // Run the program
    if (doRun || showStats) {
        RunResult r = runTac(code);
        for (long long v : r.output) std::cout << v << "\n";
        if (!r.ok) {
            std::cout.flush();
            std::cerr << r.error << "\n";
            return 2;
        }
        if (showStats) {
            std::cout << "Instructions: " << code.size() << "\n";
            std::cout << "Executed: " << r.executed << "\n";
        }
    }

    if (!showTokens && !showAst && !showSymbols && !showTac && !doRun && !showStats)
        std::cout << "OK: no errors (" << code.size() << " instructions)\n";
    return 0;
}
EOF

# ---------- test programs ----------
printf 'int a = 2 + 3;\nprint a;\n' > tests/t1.c
printf 'int a = 5;\nint b = a * 2;\na = b + 1;\nprint a;\n' > tests/t7.c
printf 'int a = 4;\nint b = a * 2 + 3 * 5;\nint c = a * 2;\nint d = b + 0;\nprint d;\n' > tests/t12.c
printf 'int a = 7;\nint b = 2;\nprint a / b;\nprint a - b * 3;\nprint (a + b) * (a - b);\n' > tests/t14.c
printf 'int z = 0;\nprint 10 / z;\n' > tests/t15.c
printf 'int a;\nprint a;\n' > tests/t16.c
printf 'print 0 - 7 / 2;\n' > tests/t17.c

cat > tests/run_tests.sh << 'EOF'
#!/bin/bash
# Run from the project folder:  bash tests/run_tests.sh
pass=0
fail=0
for src in tests/*.c; do
    exp="${src%.c}.out"
    [ -f "$exp" ] || continue
    actual=$(./minicc --run "$src" 2>&1)
    if [ "$actual" == "$(cat "$exp")" ]; then
        pass=$((pass + 1))
    else
        fail=$((fail + 1))
        echo "FAIL: $src"
    fi
done
echo "passed: $pass, failed: $fail"
EOF

# ---------- build and test ----------
g++ -std=c++17 -Wall -o minicc src/*.cpp || { echo "BUILD FAILED"; exit 1; }
for n in t1 t7 t12 t14 t15 t16 t17; do ./minicc --run tests/$n.c > tests/$n.out 2>&1; done
bash tests/run_tests.sh
echo "--- t12 ---"
./minicc --run --stats tests/t12.c