#!/usr/bin/env bats

SCRIPT="$BATS_TEST_DIRNAME/../pdfbates"

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

make_pdf() {
    local name="${1:-test.pdf}"
    mkdir -p -- "$(dirname -- "$name")"
    printf '%%PDF-1.4\n1 0 obj\n<</Type /Catalog>>\nendobj\ntrailer\n<</Root 1 0 R>>\n%%%%EOF\n' > "$name"
}

setup_mock_cpdf_ok() {
    cat > "$BATS_TEST_TMPDIR/cpdf" <<'EOF'
#!/usr/bin/env bash
if [ "$1" = "-version" ]; then
    echo "cpdf AGPL Version 2.9.1 (mock)"
    exit 0
fi
if [ "$1" = "-pages" ]; then
    p="$(grep -o 'MOCK_PAGES:[0-9]*' "$2" 2>/dev/null | head -n 1 | cut -d: -f2)"
    echo "${p:-1}"
    exit 0
fi
[ -n "${MOCK_CPDF_LOG:-}" ] && echo "$*" >> "$MOCK_CPDF_LOG"
input="$1"; output=""
while [ $# -gt 0 ]; do
    if [ "$1" = "-o" ]; then output="$2"; break; fi
    shift
done
cp -- "$input" "$output"
EOF
    chmod +x "$BATS_TEST_TMPDIR/cpdf"
    export PATH="$BATS_TEST_TMPDIR:$PATH"
    export MOCK_CPDF_LOG="$BATS_TEST_TMPDIR/cpdf.log"
    : > "$MOCK_CPDF_LOG"
}

setup_mock_cpdf_empty() {
    cat > "$BATS_TEST_TMPDIR/cpdf" <<'EOF'
#!/usr/bin/env bash
while [ $# -gt 0 ]; do
    if [ "$1" = "-o" ]; then : > "$2"; break; fi
    shift
done
exit 0
EOF
    chmod +x "$BATS_TEST_TMPDIR/cpdf"
    export PATH="$BATS_TEST_TMPDIR:$PATH"
}

setup_mock_cpdf_fail() {
    cat > "$BATS_TEST_TMPDIR/cpdf" <<'EOF'
#!/usr/bin/env bash
exit 1
EOF
    chmod +x "$BATS_TEST_TMPDIR/cpdf"
    export PATH="$BATS_TEST_TMPDIR:$PATH"
}

setup() {
    WORK="$BATS_TEST_TMPDIR/work"
    mkdir -p "$WORK"
    cd "$WORK"
}

# ---------------------------------------------------------------------------
# --help / --version / -V
# ---------------------------------------------------------------------------

@test "--help exits 0 and prints usage" {
    run "$SCRIPT" --help
    [ "$status" -eq 0 ]
    [[ "$output" == *"Usage:"* ]]
}

@test "-h is alias for --help" {
    run "$SCRIPT" -h
    [ "$status" -eq 0 ]
    [[ "$output" == *"Usage:"* ]]
}

@test "--version prints pdfbates and cpdf version" {
    setup_mock_cpdf_ok
    run "$SCRIPT" --version
    [ "$status" -eq 0 ]
    [[ "$output" == *"pdfbates "* ]]
    [[ "$output" == *"cpdf"* ]]
}

@test "-V is alias for --version" {
    setup_mock_cpdf_ok
    run "$SCRIPT" -V
    [ "$status" -eq 0 ]
    [[ "$output" == *"pdfbates "* ]]
    [[ "$output" == *"cpdf"* ]]
}

# ---------------------------------------------------------------------------
# Argument validation
# ---------------------------------------------------------------------------

@test "no args exits 1 with prefixed error" {
    run "$SCRIPT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"pdfbates:"* ]]
}

@test "unknown option exits 1 with prefixed error" {
    run "$SCRIPT" --notaflag a.pdf
    [ "$status" -eq 1 ]
    [[ "$output" == *"pdfbates:"* ]]
}

@test "invalid --start exits 1" {
    make_pdf a.pdf
    run "$SCRIPT" --start abc a.pdf
    [ "$status" -eq 1 ]
    [[ "$output" == *"invalid start"* ]]
}

@test "invalid --pad exits 1" {
    make_pdf a.pdf
    run "$SCRIPT" --pad -2 a.pdf
    [ "$status" -eq 1 ]
    [[ "$output" == *"invalid pad"* ]]
}

@test "--start without argument exits 1" {
    run "$SCRIPT" --start
    [ "$status" -eq 1 ]
    [[ "$output" == *"requires an argument"* ]]
}

# ---------------------------------------------------------------------------
# . / --all / -a
# ---------------------------------------------------------------------------

@test ". processes all *.pdf and *.PDF in cwd" {
    setup_mock_cpdf_ok
    make_pdf a.pdf
    make_pdf B.PDF
    run "$SCRIPT" -v .
    [ "$status" -eq 0 ]
    [[ "$output" == *"a.pdf: Bates numbered"* ]]
    [[ "$output" == *"B.PDF: Bates numbered"* ]]
}

@test "--all and -a are equivalent to ." {
    setup_mock_cpdf_ok
    make_pdf one.pdf
    run "$SCRIPT" -v --all
    [ "$status" -eq 0 ]
    [[ "$output" == *"one.pdf: Bates numbered"* ]]
    run "$SCRIPT" -v -a
    [ "$status" -eq 0 ]
    [[ "$output" == *"one.pdf: Bates numbered"* ]]
}

@test "combining --all with explicit files exits 1" {
    make_pdf a.pdf
    run "$SCRIPT" --all a.pdf
    [ "$status" -eq 1 ]
    [[ "$output" == *"cannot combine"* ]]
}

@test ". with no PDFs exits 1" {
    run "$SCRIPT" .
    [ "$status" -eq 1 ]
    [[ "$output" == *"no PDF files found"* ]]
}

# ---------------------------------------------------------------------------
# Rule of Silence, --verbose, --quiet, --dry-run
# ---------------------------------------------------------------------------

@test "silent on success by default (Rule of Silence)" {
    setup_mock_cpdf_ok
    make_pdf a.pdf
    run "$SCRIPT" a.pdf
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "--verbose reports stamped file" {
    setup_mock_cpdf_ok
    make_pdf a.pdf
    run "$SCRIPT" -v a.pdf
    [ "$status" -eq 0 ]
    [[ "$output" == *"a.pdf: Bates numbered"* ]]
}

@test "--quiet overrides --verbose" {
    setup_mock_cpdf_ok
    make_pdf a.pdf
    run "$SCRIPT" -v -q a.pdf
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "--dry-run prints preview without calling cpdf" {
    setup_mock_cpdf_ok
    make_pdf a.pdf
    run "$SCRIPT" -n a.pdf
    [ "$status" -eq 0 ]
    [[ "$output" == *"[dry-run]"* ]]
    [ ! -s "$MOCK_CPDF_LOG" ]
}

@test "--quiet suppresses --dry-run output" {
    setup_mock_cpdf_ok
    make_pdf a.pdf
    run "$SCRIPT" -n -q a.pdf
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

# ---------------------------------------------------------------------------
# Bates arguments (-s/--start, -p/--pad) and -- handling
# ---------------------------------------------------------------------------

@test "passes default -bates 1 and -bates-pad-to 0 to cpdf" {
    setup_mock_cpdf_ok
    make_pdf a.pdf
    run "$SCRIPT" a.pdf
    [ "$status" -eq 0 ]
    [[ "$(cat "$MOCK_CPDF_LOG")" == *"-bates 1 -bates-pad-to 0"* ]]
}

@test "passes custom --start and --pad to cpdf" {
    setup_mock_cpdf_ok
    make_pdf a.pdf
    run "$SCRIPT" -s 100 -p 6 a.pdf
    [ "$status" -eq 0 ]
    [[ "$(cat "$MOCK_CPDF_LOG")" == *"-bates 100 -bates-pad-to 6"* ]]
}

@test "increments Bates start number sequentially across multiple files" {
    setup_mock_cpdf_ok
    make_pdf a.pdf
    make_pdf b.pdf
    make_pdf c.pdf
    printf '%%MOCK_PAGES:3\n' >> a.pdf
    printf '%%MOCK_PAGES:5\n' >> b.pdf
    printf '%%MOCK_PAGES:2\n' >> c.pdf
    run "$SCRIPT" -v -s 0010 -p 6 a.pdf b.pdf c.pdf
    [ "$status" -eq 0 ]
    [[ "$output" == *"a.pdf: Bates numbered (10..12)"* ]]
    [[ "$output" == *"b.pdf: Bates numbered (13..17)"* ]]
    [[ "$output" == *"c.pdf: Bates numbered (18..19)"* ]]
    [[ "$(sed -n '1p' "$MOCK_CPDF_LOG")" == *"-bates 10 -bates-pad-to 6"* ]]
    [[ "$(sed -n '2p' "$MOCK_CPDF_LOG")" == *"-bates 13 -bates-pad-to 6"* ]]
    [[ "$(sed -n '3p' "$MOCK_CPDF_LOG")" == *"-bates 18 -bates-pad-to 6"* ]]
}

@test "--dry-run previews sequential Bates start numbers across multiple files" {
    setup_mock_cpdf_ok
    make_pdf a.pdf
    make_pdf b.pdf
    printf '%%MOCK_PAGES:4\n' >> a.pdf
    run "$SCRIPT" -n -s 100 a.pdf b.pdf
    [ "$status" -eq 0 ]
    [[ "$output" == *"a.pdf: [dry-run] would add Bates numbers (start: 100, pad: 0)"* ]]
    [[ "$output" == *"b.pdf: [dry-run] would add Bates numbers (start: 104, pad: 0)"* ]]
    [ ! -s "$MOCK_CPDF_LOG" ]
}

@test "-- allows filenames starting with -" {
    setup_mock_cpdf_ok
    make_pdf "-weird.pdf"
    run "$SCRIPT" -v -- -weird.pdf
    [ "$status" -eq 0 ]
    [[ "$output" == *"Bates numbered"* ]]
}

# ---------------------------------------------------------------------------
# Globs, non-PDF rejection, duplicates, error handling
# ---------------------------------------------------------------------------

@test "expands quoted *.pdf and ** patterns" {
    setup_mock_cpdf_ok
    make_pdf top.pdf
    make_pdf sub/nested.pdf
    run "$SCRIPT" -v '**/*.pdf'
    [ "$status" -eq 0 ]
    [[ "$output" == *"top.pdf"* ]]
    [[ "$output" == *"sub/nested.pdf"* ]]
}

@test "rejects non-PDF files" {
    setup_mock_cpdf_ok
    echo x > note.txt
    run "$SCRIPT" note.txt
    [ "$status" -eq 1 ]
    [[ "$output" == *"not a PDF"* ]]
}

@test "warns and skips duplicate filenames" {
    setup_mock_cpdf_ok
    make_pdf a.pdf
    run "$SCRIPT" -v a.pdf a.pdf
    [ "$status" -eq 1 ]
    [[ "$output" == *"more than once"* ]]
    count=$(echo "$output" | grep -c "Bates numbered")
    [ "$count" -eq 1 ]
}

@test "missing file warns and exits 1" {
    setup_mock_cpdf_ok
    run "$SCRIPT" ghost.pdf
    [ "$status" -eq 1 ]
    [[ "$output" == *"not found"* ]]
}

@test "cpdf failure leaves original intact and no orphan temp files" {
    setup_mock_cpdf_fail
    make_pdf a.pdf
    original=$(cat a.pdf)
    run "$SCRIPT" a.pdf
    [ "$status" -eq 1 ]
    [[ "$output" == *"failed to process"* ]]
    [ "$(cat a.pdf)" = "$original" ]
    leftover=$(ls .pdfbates.* 2>/dev/null | wc -l | tr -d ' ')
    [ "$leftover" -eq 0 ]
}

@test "empty cpdf output is rejected and original preserved" {
    setup_mock_cpdf_empty
    make_pdf a.pdf
    original=$(cat a.pdf)
    run "$SCRIPT" a.pdf
    [ "$status" -eq 1 ]
    [ "$(cat a.pdf)" = "$original" ]
}
