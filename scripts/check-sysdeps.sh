#!/usr/bin/env bash
set -uo pipefail

# Octopus System Dependency Checker
# Run this before 'make init' to verify your environment.
#
# This script checks for tools both in PATH and via 'opam exec', since OCaml
# tools often live inside an opam switch and need 'eval $(opam env)' to appear
# in PATH.

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

ERRORS=0
WARNINGS=0

check_pass() {
    echo -e "${GREEN}✅${NC} $1"
}

check_pass_with_note() {
    echo -e "${GREEN}✅${NC} $1 ${BLUE}($2)${NC}"
}

check_fail() {
    echo -e "${RED}❌${NC} $1"
    echo -e "   ${RED}→${NC} $2"
    ((ERRORS++))
}

check_warn() {
    echo -e "${YELLOW}⚠️${NC}  $1"
    echo -e "   ${YELLOW}→${NC} $2"
    ((WARNINGS++))
}

# Check for a command in PATH or via opam exec
check_ocaml_tool() {
    local cmd="$1"
    local name="$2"
    local install_hint="$3"

    if command -v "$cmd" >/dev/null 2>&1; then
        local ver
        ver=$($cmd --version 2>/dev/null | head -n1 || echo "unknown")
        check_pass "$name ($ver)"
        return 0
    fi

    # Not in PATH — try via opam exec
    if command -v opam >/dev/null 2>&1; then
        if opam exec -- "$cmd" --version >/dev/null 2>&1; then
            local ver
            ver=$(opam exec -- "$cmd" --version 2>/dev/null | head -n1 || echo "unknown")
            check_pass_with_note "$name ($ver)" "found via opam — run 'eval \$(opam env)' to add to PATH"
            return 0
        fi
    fi

    check_fail "$name" "$install_hint"
    return 1
}

check_pkgconfig() {
    if pkg-config --exists "$1" 2>/dev/null; then
        local ver
        ver=$(pkg-config --modversion "$1" 2>/dev/null)
        check_pass "$2 (version $ver)"
        return 0
    else
        check_fail "$2" "$3"
        return 1
    fi
}

echo "🔍 Octopus System Diagnostic"
echo "============================"
echo ""

echo "Core OCaml tooling:"
check_ocaml_tool opam "opam package manager" "https://opam.ocaml.org/doc/Install.html"
check_ocaml_tool ocaml "OCaml compiler" "opam switch create <name> 5.4.0"
check_ocaml_tool dune "Dune build system" "opam install dune"
check_ocaml_tool ocamlformat "ocamlformat" "opam install ocamlformat"

echo ""
echo "System C libraries (required by OPAM packages):"

if command -v pkg-config >/dev/null 2>&1; then
    check_pkgconfig libpq "libpq-dev (PostgreSQL client library)" "sudo apt install libpq-dev  (Debian/Ubuntu)"
    check_pkgconfig sqlite3 "libsqlite3-dev (SQLite library)" "sudo apt install libsqlite3-dev  (Debian/Ubuntu)"
else
    check_warn "pkg-config not found" "sudo apt install pkg-config"
    if command -v pg_config >/dev/null 2>&1; then
        check_pass "PostgreSQL dev (pg_config fallback)"
    else
        check_fail "PostgreSQL dev (pg_config fallback)" "sudo apt install libpq-dev"
    fi
fi

echo ""
echo "Runtime services:"
if command -v docker >/dev/null 2>&1; then
    check_pass "Docker Engine"
else
    check_fail "Docker Engine" "https://docs.docker.com/get-docker/"
fi

echo ""
echo "Optional but recommended:"
if command -v git >/dev/null 2>&1; then
    check_pass "Git"
else
    check_warn "Git not found" "https://git-scm.com/downloads"
fi

if command -v code >/dev/null 2>&1; then
    check_pass "VS Code"
else
    check_warn "VS Code not found" "optional; any editor with OCaml LSP support works"
fi

check_ocaml_tool ocamllsp "OCaml LSP server" "opam install ocaml-lsp-server"

echo ""
echo "============================"
if [ "$ERRORS" -eq 0 ] && [ "$WARNINGS" -eq 0 ]; then
    echo -e "${GREEN}🎉 All checks passed! Run 'make init' to get started.${NC}"
    exit 0
elif [ "$ERRORS" -eq 0 ]; then
    echo -e "${YELLOW}⚠️  $WARNINGS warning(s). You can proceed, but some features may be missing.${NC}"
    exit 0
else
    echo -e "${RED}💥 $ERRORS error(s) and $WARNINGS warning(s) found.${NC}"
    echo -e "${RED}   Please install missing dependencies above, then run 'make doctor' again.${NC}"
    exit 1
fi
