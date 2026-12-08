#!/bin/sh
# bash/test.sh — runs on the Solaris 7 VM after pkgadd of SSTbash.
# Exit 0 = pass; non-zero = fail.

set -e
SST_PREFIX="${SST_PREFIX:-/opt/sst}"
BASH=${SST_PREFIX}/bin/bash

[ -x "$BASH" ] || { echo "FAIL: $BASH not executable"; exit 1; }
file "$BASH" | grep -qi sparc \
    || { echo "FAIL: $BASH is not SPARC ELF: $(file $BASH)"; exit 1; }

$BASH --version | head -1

# Exercise common builtins + arithmetic + arrays + parameter expansion.
$BASH -c '
    set -e
    arr=(one two three)
    [ "${#arr[@]}" -eq 3 ] || exit 11
    [ "${arr[1]}" = "two" ] || exit 12
    s="hello world"
    [ "${s/world/bash}" = "hello bash" ] || exit 13
    n=$(( 2 + 3 * 4 ))
    [ "$n" -eq 14 ] || exit 14
    echo "bash builtins OK"
' || { echo "FAIL: bash builtin exercise"; exit 1; }
echo "PASS: bash smoke test"
