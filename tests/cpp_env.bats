#!/usr/bin/env bats

setup() {
    REPO_ROOT=$(cd "$BATS_TEST_DIRNAME/.." && pwd)
    TMP_WORKDIR="$(mktemp -d)"
    STUB_BIN="$TMP_WORKDIR/bin"
    mkdir -p "$STUB_BIN"
    export TMP_WORKDIR
    export PATH="$STUB_BIN:$PATH"
}

teardown() {
    rm -rf "$TMP_WORKDIR"
}

write_compiler_stub() {
    local name="$1"
    local version="$2"
    cat > "$STUB_BIN/$name" <<EOF
#!/usr/bin/env bash
case "\$0" in
    *gcc|*g++)
        if [[ "\$1" == "-dumpfullversion" || "\$1" == "-dumpversion" ]]; then
            echo "$version"
            exit 0
        fi
        ;;
    *clang|*clang++)
        if [[ "\$1" == "--version" ]]; then
            echo "clang version $version"
            exit 0
        fi
        ;;
    *cmake)
        if [[ "\$1" == "--version" ]]; then
            echo "cmake version $version"
            exit 0
        fi
        ;;
    *gdb)
        if [[ "\$1" == "--version" ]]; then
            echo "GNU gdb (GDB) $version"
            exit 0
        fi
        ;;
esac
echo "$version"
EOF
    chmod +x "$STUB_BIN/$name"
}

@test "编译器版本不足时返回失败" {
    write_compiler_stub gcc "8.4.0"
    write_compiler_stub clang "11.0.0"
    write_compiler_stub cmake "3.10.0"
    write_compiler_stub gdb "8.1"

    source "$REPO_ROOT/scripts/cpp_toolchain.sh"

    MIN_GCC_REQUIRED="10.0"
    MIN_CLANG_REQUIRED="12.0"
    MIN_CMAKE_REQUIRED=""
    MIN_GDB_REQUIRED=""

    run verify_compiler_versions
    [ "$status" -ne 0 ]
    [[ "$output" == *"GCC 版本过低"* ]]
}

@test "编译器版本满足要求时返回成功" {
    write_compiler_stub gcc "11.3.0"
    write_compiler_stub clang "14.0.6"
    write_compiler_stub cmake "3.21.0"
    write_compiler_stub gdb "11.2"

    source "$REPO_ROOT/scripts/cpp_toolchain.sh"

    MIN_GCC_REQUIRED="10.0"
    MIN_CLANG_REQUIRED="12.0"
    MIN_CMAKE_REQUIRED="3.16"
    MIN_GDB_REQUIRED="10.0"

    run verify_compiler_versions
    [ "$status" -eq 0 ]
    [[ "$output" == *"GCC 版本满足要求"* ]]
}
