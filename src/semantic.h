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
