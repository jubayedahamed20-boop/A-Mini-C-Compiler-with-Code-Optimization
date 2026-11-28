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
