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
