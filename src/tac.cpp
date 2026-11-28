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
