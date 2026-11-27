#include <iostream>
#include <fstream>
#include <sstream>
#include "lexer.h"

int main(int argc, char** argv) {
    if (argc < 2) { std::cerr << "usage: minicc file.c\n"; return 1; }

    std::ifstream f(argv[1]);
    if (!f) { std::cerr << "cannot open " << argv[1] << "\n"; return 1; }
    std::stringstream ss;
    ss << f.rdbuf();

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

    for (const Token& t : tokens)
        std::cout << t.line << ":" << t.col << "  " << tokName(t.type)
                  << "  '" << t.text << "'\n";
    return 0;
}
