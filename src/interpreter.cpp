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
