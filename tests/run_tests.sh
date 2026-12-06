#!/usr/bin/env bash
# Runs all Import Rules tests in two fresh copies of the project:
#   1. free only (no addons/import_rules_pro): unit tests + demo import
#   2. free + Pro: unit tests of both + demo import with Pro rules
#      (only if tests/run_tests_pro.sh and addons/import_rules_pro exist)
# Usage: tests/run_tests.sh [path/to/godot]   (or set GODOT=...)
set -u
GODOT="${1:-${GODOT:-godot}}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
FAILED=0

run_godot() {  # project_dir, args...  (stdin closed so a script error can't wait for input)
	local dir="$1"; shift
	timeout 180 "$GODOT" --headless --path "$dir" "$@" < /dev/null > "$WORK/last.log" 2>&1
}

step() {  # name, project_dir, godot args...
	local name="$1"; shift
	# A script error does not always change Godot's exit code: check the log too.
	if run_godot "$@" && ! grep -qE "SCRIPT ERROR|Parse Error" "$WORK/last.log"; then
		echo "  ok    $name"
	else
		echo "  FAIL  $name"; sed 's/^/        /' "$WORK/last.log" | grep -v "^ *$" | tail -20; FAILED=1
	fi
}

lint() {  # name, project_dir: parse every script (headless runs skip scripts nobody loads)
	local dir="$2" bad=0 f
	while IFS= read -r f; do
		if ! timeout 60 "$GODOT" --headless --path "$dir" --check-only -s "res://$f" < /dev/null > "$WORK/last.log" 2>&1 \
				|| grep -qE "SCRIPT ERROR|Parse Error" "$WORK/last.log"; then
			[ $bad -eq 0 ] && echo "  FAIL  $1"
			echo "        $f:"; grep -E "ERROR" "$WORK/last.log" | head -3 | sed 's/^/          /'
			bad=1
		fi
	done < <(cd "$dir" && find . -name "*.gd" -not -path "./.godot/*" | sed 's|^\./||' | sort)
	if [ $bad -eq 0 ]; then echo "  ok    $1"; else FAILED=1; fi
}

compare() {  # name, project_dir, expected_file
	run_godot "$2" -s tests/inspect_imports.gd
	grep -E '^(res://|  )' "$WORK/last.log" > "$WORK/actual.txt"
	if diff -u "$3" "$WORK/actual.txt" > "$WORK/diff.txt"; then
		echo "  ok    $1"
	else
		echo "  FAIL  $1 (expected vs actual):"; sed 's/^/        /' "$WORK/diff.txt"; FAILED=1
	fi
}

make_project() {  # name, with_pro(yes/no)
	local dir="$WORK/$1"
	mkdir -p "$dir/addons"
	cp -r "$ROOT/addons/import_rules" "$dir/addons/"
	cp -r "$ROOT/demo" "$ROOT/tests" "$ROOT/project.godot" "$ROOT/import_rules.tres" "$dir/"
	if [ "$2" = no ] && declare -F remove_pro_tests > /dev/null; then
		remove_pro_tests "$dir"  # defined in run_tests_pro.sh
	fi
	if [ "$2" = yes ]; then
		add_pro "$dir"  # defined in run_tests_pro.sh
	fi
	echo "$dir"
}

# Pro helpers (add_pro, remove_pro_tests, run_pro_tests), if this repository has Pro.
HAS_PRO=no
if [ -f "$ROOT/tests/run_tests_pro.sh" ] && [ -d "$ROOT/addons/import_rules_pro" ]; then
	source "$ROOT/tests/run_tests_pro.sh"
	HAS_PRO=yes
fi

echo "Godot: $("$GODOT" --version 2>/dev/null | tail -1)"

echo "1) Free version alone"
FREE="$(make_project free no)"
step "first import (fresh project, rules file from 1.0)" "$FREE" --import
lint "every script parses (free only)" "$FREE"
step "core unit tests" "$FREE" -s tests/test_core.gd -- free
compare "demo models get the expected collision" "$FREE" "$ROOT/tests/expected/demo_free.txt"
step "collision lines up with the visible meshes" "$FREE" -s tests/test_physics.gd

# Import Rules Pro tests live in tests/run_tests_pro.sh (not in the public repository).
if [ "$HAS_PRO" = yes ]; then
	run_pro_tests
fi

if [ $FAILED -eq 0 ]; then echo "ALL TESTS PASSED"; else echo "SOME TESTS FAILED"; fi
exit $FAILED
