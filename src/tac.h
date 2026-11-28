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
