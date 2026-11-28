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
