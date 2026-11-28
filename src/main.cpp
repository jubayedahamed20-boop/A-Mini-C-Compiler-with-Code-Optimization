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
