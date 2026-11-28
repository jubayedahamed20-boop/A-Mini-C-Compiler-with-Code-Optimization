#!/bin/bash
# Run from the project folder:  bash tests/run_tests.sh
pass=0
fail=0
for src in tests/*.c; do
    exp="${src%.c}.out"
    [ -f "$exp" ] || continue
    actual=$(./minicc --run "$src" 2>&1)
    if [ "$actual" == "$(cat "$exp")" ]; then
        pass=$((pass + 1))
    else
        fail=$((fail + 1))
        echo "FAIL: $src"
    fi
done
echo "passed: $pass, failed: $fail"
