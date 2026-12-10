#!/bin/bash
# LLVM 示例验证脚本
# ====================
# 用法: bash scripts/verify-llvm-examples.sh
# 返回码: 0=全部通过, 1=失败
#
# 需要 clang（必需）。若存在 lli，会用它运行 hello.ll；
# 否则用 clang 链接后运行。

set -uo pipefail

PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
FAIL=0

find_clang() {
    if [ -n "${CLANG:-}" ] && command -v "$CLANG" &>/dev/null; then
        echo "$CLANG"
        return
    fi
    for candidate in clang clang-19 clang-18 clang-17; do
        if command -v "$candidate" &>/dev/null; then
            echo "$candidate"
            return
        fi
    done
    return 1
}

CLANG_BIN="$(find_clang)" || {
    echo "错误: 未找到 clang。请安装 LLVM/Clang 工具链或设置 CLANG 环境变量。"
    exit 1
}

echo "使用 clang: $CLANG_BIN"
echo ""

pass() { echo "  [PASS] $1"; }
fail() { echo "  [FAIL] $1"; FAIL=1; }

# 编译并运行 C 示例，检查输出是否包含指定文本
check_c_program() {
    local name="$1"
    local file="$2"
    local expect="$3"
    local exe="$TMP_DIR/$(basename "$file" .c)"

    if ! "$CLANG_BIN" "$PROJECT_ROOT/$file" -o "$exe" 2>"$TMP_DIR/err.txt"; then
        fail "$name 编译失败"
        sed 's/^/         /' "$TMP_DIR/err.txt"
        return
    fi
    local out
    out="$("$exe" 2>&1)" || {
        fail "$name 运行失败"
        return
    }
    if [[ "$out" == *"$expect"* ]]; then
        pass "$name"
    else
        fail "$name 输出不符合预期（未包含: $expect）"
    fi
}

# 只做编译检查（适用于没有 main 的示例）
check_c_syntax() {
    local name="$1"
    local file="$2"
    if "$CLANG_BIN" -c "$PROJECT_ROOT/$file" -o "$TMP_DIR/$(basename "$file" .c).o" 2>"$TMP_DIR/err.txt"; then
        pass "$name"
    else
        fail "$name 编译失败"
        sed 's/^/         /' "$TMP_DIR/err.txt"
    fi
}

# 汇编 IR 文件，验证语法正确
check_ir() {
    local name="$1"
    local file="$2"
    if "$CLANG_BIN" -x ir -c "$PROJECT_ROOT/$file" -o "$TMP_DIR/$(basename "$file" .ll).o" \
        -Wno-override-module 2>"$TMP_DIR/err.txt"; then
        pass "$name"
    else
        fail "$name 汇编失败"
        sed 's/^/         /' "$TMP_DIR/err.txt"
    fi
}

echo "C 示例:"
check_c_program "chapter_01 hello.c" "examples/chapter_01_intro/hello.c" "Result: 100"
check_c_program "chapter_06 instruction_table.c" "examples/chapter_06_tablegen/instruction_table.c" "Instruction Table:"
check_c_program "chapter_08 jit_example.c" "examples/chapter_08_jit/jit_example.c" "LLJIT Example"
check_c_syntax "chapter_09 filecheck_demo.c" "examples/chapter_09_tools/filecheck_demo.c"
echo ""

echo "LLVM IR 示例:"
check_ir "chapter_01 hello.ll" "examples/chapter_01_intro/hello.ll"
check_ir "chapter_02 ir_basics.ll" "examples/chapter_02_ir/ir_basics.ll"

# hello.ll 还要真正运行并检查输出
if [ "$FAIL" -eq 0 ]; then
    if command -v lli &>/dev/null; then
        out="$(lli "$PROJECT_ROOT/examples/chapter_01_intro/hello.ll" 2>&1)" || out=""
    else
        "$CLANG_BIN" -x ir "$PROJECT_ROOT/examples/chapter_01_intro/hello.ll" \
            -o "$TMP_DIR/hello_ir" -Wno-override-module 2>"$TMP_DIR/err.txt" && \
            out="$("$TMP_DIR/hello_ir" 2>&1)" || out=""
    fi
    if [[ "$out" == *"Hello, LLVM"* ]]; then
        pass "hello.ll 运行输出"
    else
        fail "hello.ll 运行输出不符合预期"
    fi
fi

# 守卫：clang 生成的 IR 必须使用 opaque pointer
if "$CLANG_BIN" -S -emit-llvm "$PROJECT_ROOT/examples/chapter_01_intro/hello.c" \
    -o "$TMP_DIR/hello_generated.ll" 2>/dev/null && grep -q 'ptr' "$TMP_DIR/hello_generated.ll"; then
    pass "generated IR 使用 opaque pointer"
else
    fail "generated IR 未使用 opaque pointer"
fi

echo ""
if [ "$FAIL" -eq 0 ]; then
    echo "全部示例验证通过。"
else
    echo "存在失败的示例。"
fi
exit "$FAIL"
