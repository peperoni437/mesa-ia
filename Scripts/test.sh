#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/compiler.sh"
swiftc "${linked[@]}" -parse-as-library -D STANDALONE Tests/MesaLayoutTests/*.swift -o "$out/checks"
"$out/checks"
swiftc "${linked[@]}" -parse-as-library -D STANDALONE Sources/MesaIA/Settings.swift \
    Tests/MesaIATests/*.swift -o "$out/access-checks"
"$out/access-checks"
plan="$out/mesa-plan"
"$plan" > "$out/default.json"
"$plan" - < Examples/desk.json > "$out/stdin.json"
cmp "$out/default.json" "$out/stdin.json"
"$plan" Examples/portrait.json > "$out/portrait.json"
"$plan" --svg Examples/desk.json > "$out/desk.svg"
cmp docs/desk.svg "$out/desk.svg"
"$plan" --svg - > "$out/thin.svg" <<'JSON'
{"area":{"x":0,"y":0,"width":1,"height":1000000},"axis":"columns","gap":0,"inset":0,"tiles":[{"minimum":0,"weight":1}]}
JSON
if grep -q 'width="0.0"' "$out/thin.svg"; then
    echo "A nonempty tile disappeared from the preview." >&2
    exit 1
fi
if command -v xmllint >/dev/null 2>&1; then
    xmllint --noout "$out/desk.svg"
fi
expect_failure() {
    local status=0
    "$plan" "$@" > "$out/rejected.txt" 2> "$out/error.txt" || status=$?
    [[ "$status" == 2 && ! -s "$out/rejected.txt" && -s "$out/error.txt" ]]
}
expect_failure --bad-option
expect_failure Examples/desk.json Examples/portrait.json
expect_failure - <<< '{}'
expect_failure - <<< '{"axis":"rows"}'
expect_failure --svg - <<< '{"area":{"width":1,"height":3,"x":0,"y":0},"axis":"columns","gap":0,"inset":0,"tiles":[{"minimum":2,"weight":1}]}'
dd if=/dev/zero of="$out/large" bs=65537 count=1 2>/dev/null
expect_failure "$out/large"
grep -q '64 KiB' "$out/error.txt"
printf '%s\n' "Passed JSON, stdin, SVG and invalid-input checks."
