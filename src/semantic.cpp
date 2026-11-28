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
