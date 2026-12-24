#!/bin/sh
# The user scenario of the CLI: emit a certificate, re-verify it,
# refuse a tampered copy, and synthesize a control violation.

set -e

root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$root"
nix develop -c dune build --root .
cli="$root/_build/default/bin/ostov.exe"

tmp=$(mktemp -d)
trap 'rm -f "$tmp"/*.json; rmdir "$tmp" 2>/dev/null || true' EXIT

cat > "$tmp/facts.json" <<'EOF'
[
  {"schema_version":1,"relation":"calls","source":"a.ts","target":"b.ts"},
  {"schema_version":1,"relation":"imports","source":"a.ts","target":"b.ts"}
]
EOF

cat > "$tmp/manifest.json" <<'EOF'
{"schema_version":1,"language":"typescript","extractor":"scip-typescript","version":"0.4.0","relations":["imports"],"blindness":[]}
EOF

# Emit a certificate: a 64-hex digest over the fact count.
"$cli" cert "$tmp/facts.json" > "$tmp/certificate.json"
grep -q '"fact_count":2' "$tmp/certificate.json"
grep -q '"facts_digest":"[0-9a-f]\{64\}"' "$tmp/certificate.json"

# Re-verify the matching facts: holds, exit 0, evidence on stdout.
"$cli" verify-cert "$tmp/certificate.json" "$tmp/facts.json" > "$tmp/evidence.json"
grep -q '"kind":"holds"' "$tmp/evidence.json"
grep -q '"command":"' "$tmp/evidence.json"
grep -q '"fact_count":2' "$tmp/evidence.json"

# Refuse a tampered copy: refuted, exit 1, evidence names the verdict.
sed 's/a\.ts/z.ts/' "$tmp/facts.json" > "$tmp/tampered.json"
if "$cli" verify-cert "$tmp/certificate.json" "$tmp/tampered.json" > "$tmp/refuted.json" 2> /dev/null; then
  echo "FAIL: verify-cert accepted a tampered facts file" >&2
  exit 1
fi
grep -q '"kind":"refuted"' "$tmp/refuted.json"

# Synthesize a control violation from the manifest's blind spot.
"$cli" control "$tmp/manifest.json" > "$tmp/violation.json"
grep -q '"relation":"uses_symbol"' "$tmp/violation.json"
grep -q '"source":"ostov-control://synthesized"' "$tmp/violation.json"

# Extract the facts of the project's own dune file: dogfood.
"$cli" extract lib/dune > "$tmp/extracted.json"
grep -q '"relation":"imports"' "$tmp/extracted.json"
grep -q '"source":"library:ostov"' "$tmp/extracted.json"
grep -q '"target":"digestif"' "$tmp/extracted.json"

# The gate on the project's own four dune files: a benign policy holds.
cat > "$tmp/ostov-policy.json" <<'EOF'
{"schema_version":1,"rules":[{"name":"dependencies are explicit","because":"every dependency must be named in its own dune file","relations":["imports"],"forbids":{"target_prefix":"site-lib/"}}]}
EOF
"$cli" check "$tmp/ostov-policy.json" lib/dune lib/format/dune bin/dune test/dune > "$tmp/gate-holds.json"
grep -q '"verdict":"holds"' "$tmp/gate-holds.json"
grep -q '"subject":"lib/dune lib/format/dune bin/dune test/dune"' "$tmp/gate-holds.json"

# A forbidding policy refutes: exit 1, the report names the verdict.
cat > "$tmp/forbid-policy.json" <<'EOF'
{"schema_version":1,"rules":[{"name":"no-yojson","because":"a demo rule that must fire","relations":["imports"],"forbids":{"target_prefix":"yojson"}}]}
EOF
if "$cli" check "$tmp/forbid-policy.json" lib/dune lib/format/dune bin/dune test/dune > "$tmp/gate-refuted.json" 2> /dev/null; then
  echo "FAIL: check accepted a forbidden dependency" >&2
  exit 1
fi
grep -q '"verdict":"refuted"' "$tmp/gate-refuted.json"

# Certify the graph of the project's own dune files.
"$cli" certify "$tmp/ostov-policy.json" lib/dune lib/format/dune bin/dune test/dune > "$tmp/verdict-certificate.json"
grep -q '"graph_digest":"' "$tmp/verdict-certificate.json"
grep -q '"policy_digest":"' "$tmp/verdict-certificate.json"
grep -q '"order":\["executable:ostov","library:ostov","library:ostov_format"' "$tmp/verdict-certificate.json"
grep -q '"edges":\[' "$tmp/verdict-certificate.json"

# init: the door for a foreign project — template policy and empty baseline.
init_dir=$(mktemp -d)
(cd "$init_dir" && "$cli" init) > /dev/null 2>&1
grep -q '"target_prefix":"EDIT-ME-"' "$init_dir/ostov-policy.json"
grep -q '"acyclic":true' "$init_dir/ostov-policy.json"
grep -q '"levels_at_most":6' "$init_dir/ostov-policy.json"
grep -q '"entries":\[\]' "$init_dir/ostov-baseline.json"
set +e
(cd "$init_dir" && "$cli" init > /dev/null 2>&1)
init_twice=$?
set -e
if [ "$init_twice" -ne 2 ]; then
  echo "FAIL: a second init exited $init_twice, expected 2" >&2
  exit 1
fi

# The ratchet: a known violation is exempt; without a baseline it refutes.
cat > "$tmp/ratchet-policy.json" <<'EOF'
{"schema_version":1,"rules":[{"name":"no-yojson","because":"a demo rule over a real dependency","relations":["imports"],"forbids":{"target_prefix":"yojson"}}]}
EOF
cat > "$tmp/baseline.json" <<'EOF'
{"schema_version":1,"entries":[{"violation":{"schema_version":1,"relation":"imports","source":"library:ostov","target":"yojson"},"owner":"az","reason":"demo legacy debt","recovery":"render json without yojson"},{"violation":{"schema_version":1,"relation":"imports","source":"library:ostov_format","target":"yojson"},"owner":"az","reason":"demo legacy debt","recovery":"switch the evidence codec to a binary format"},{"violation":{"schema_version":1,"relation":"imports","source":"test:report_laws","target":"yojson"},"owner":"az","reason":"demo legacy debt","recovery":"render json without yojson"}]}
EOF
"$cli" check "$tmp/ratchet-policy.json" lib/dune lib/format/dune bin/dune test/dune --baseline "$tmp/baseline.json" > "$tmp/gate-exempt.json"
grep -q '"verdict":"exempt"' "$tmp/gate-exempt.json"
grep -q 'by az: demo legacy debt' "$tmp/gate-exempt.json"
grep -q '"provenance":{"tool":"ostov 0.0.1"' "$tmp/gate-exempt.json"
grep -q '"extractor":{"name":"ostov-dune","version":"0.1.0"}' "$tmp/gate-exempt.json"
grep -q '"git_sha":"' "$tmp/gate-exempt.json"
grep -q '"facts_digest":"' "$tmp/gate-exempt.json"
if "$cli" check "$tmp/ratchet-policy.json" lib/dune lib/format/dune bin/dune test/dune > /dev/null 2>&1; then
  echo "FAIL: check passed a real violation without a baseline" >&2
  exit 1
fi

# The baseline shrinks: a fixed entry disappears, the run stays exempt.
cat > "$tmp/baseline-stale.json" <<'EOF'
{"schema_version":1,"entries":[{"violation":{"schema_version":1,"relation":"imports","source":"library:ostov","target":"no-such"},"owner":"az","reason":"already fixed","recovery":"nothing to recover"},{"violation":{"schema_version":1,"relation":"imports","source":"library:ostov","target":"yojson"},"owner":"az","reason":"demo legacy debt","recovery":"render json without yojson"},{"violation":{"schema_version":1,"relation":"imports","source":"library:ostov_format","target":"yojson"},"owner":"az","reason":"demo legacy debt","recovery":"switch the evidence codec to a binary format"},{"violation":{"schema_version":1,"relation":"imports","source":"test:report_laws","target":"yojson"},"owner":"az","reason":"demo legacy debt","recovery":"render json without yojson"}]}
EOF
"$cli" check "$tmp/ratchet-policy.json" lib/dune lib/format/dune bin/dune test/dune --baseline "$tmp/baseline-stale.json" > "$tmp/gate-shrunk.json"
grep -q '"verdict":"exempt"' "$tmp/gate-shrunk.json"
if grep -q '"target":"no-such"' "$tmp/baseline-stale.json"; then
  echo "FAIL: a fixed entry survived the shrink" >&2
  exit 1
fi
grep -q '"source":"library:ostov_format"' "$tmp/baseline-stale.json"

# Graph rules: acyclic over the own dune graph holds; a tight level limit refutes.
cat > "$tmp/graph-policy.json" <<'INNEREOF'
{"schema_version":1,"graph_rules":[{"name":"dependencies stay acyclic","because":"cycles make evolution global","relations":["imports"],"demand":{"acyclic":true}},{"name":"shallow layers","because":"deep chains concentrate risk","relations":["imports"],"demand":{"levels_at_most":2}}]}
INNEREOF
"$cli" check "$tmp/graph-policy.json" lib/dune lib/format/dune bin/dune test/dune > "$tmp/graph-holds.json"
grep -q '"verdict":"holds"' "$tmp/graph-holds.json"
cat > "$tmp/graph-tight.json" <<'INNEREOF'
{"schema_version":1,"graph_rules":[{"name":"single layer","because":"demo: one level is impossible","relations":["imports"],"demand":{"levels_at_most":1}}]}
INNEREOF
if "$cli" check "$tmp/graph-tight.json" lib/dune lib/format/dune bin/dune test/dune > "$tmp/graph-refuted.json" 2> /dev/null; then
  echo "FAIL: a single-level demand passed a two-level graph" >&2
  exit 1
fi
grep -q '"verdict":"refuted"' "$tmp/graph-refuted.json"

# An expired term returns the debt: refuted, exit 1; --now makes it reproducible.
cat > "$tmp/baseline-expired.json" <<'EOF'
{"schema_version":1,"entries":[{"violation":{"schema_version":1,"relation":"imports","source":"library:ostov_format","target":"yojson"},"owner":"az","reason":"demo legacy debt","recovery":"switch the evidence codec to a binary format","expires":100},{"violation":{"schema_version":1,"relation":"imports","source":"library:ostov","target":"yojson"},"owner":"az","reason":"demo legacy debt","recovery":"render json without yojson"},{"violation":{"schema_version":1,"relation":"imports","source":"test:report_laws","target":"yojson"},"owner":"az","reason":"demo legacy debt","recovery":"render json without yojson"}]}
EOF
if "$cli" check "$tmp/ratchet-policy.json" lib/dune lib/format/dune bin/dune test/dune --baseline "$tmp/baseline-expired.json" --now 200 > "$tmp/gate-expired.json" 2> /dev/null; then
  echo "FAIL: an expired term passed the gate" >&2
  exit 1
fi
grep -q '"verdict":"refuted"' "$tmp/gate-expired.json"
"$cli" check "$tmp/ratchet-policy.json" lib/dune lib/format/dune bin/dune test/dune --baseline "$tmp/baseline-expired.json" --now 100 > "$tmp/gate-valid.json"
grep -q '"verdict":"exempt"' "$tmp/gate-valid.json"

# waive: decisions land in the baseline; the gate passes on them alone.
echo '{"schema_version":1,"entries":[]}' > "$tmp/waive-baseline.json"
"$cli" waive "$tmp/waive-baseline.json" --relation imports --source library:ostov --target yojson --by az --reason "report laws parse json" --valid-for 100 --recovery "switch the report laws to a json-free codec"
"$cli" waive "$tmp/waive-baseline.json" --relation imports --source library:ostov_format --target yojson --by az --reason "the evidence codec needs json" --valid-for 100 --recovery "move the codec to a binary format"
"$cli" waive "$tmp/waive-baseline.json" --relation imports --source test:report_laws --target yojson --by az --reason "its laws parse reports" --valid-for 100 --recovery "render json without yojson"
grep -q '"recovery":"switch the report laws to a json-free codec"' "$tmp/waive-baseline.json"
"$cli" check "$tmp/ratchet-policy.json" lib/dune lib/format/dune bin/dune test/dune --baseline "$tmp/waive-baseline.json" > "$tmp/gate-waived.json"
grep -q '"verdict":"exempt"' "$tmp/gate-waived.json"
grep -q 'report laws parse json' "$tmp/gate-waived.json"

# A duplicate waiver is an invocation error: exit 2.
set +e
"$cli" waive "$tmp/waive-baseline.json" --relation imports --source library:ostov --target yojson --by az --reason "again" --valid-for 100 --recovery "again" > /dev/null 2>&1
status=$?
set -e
if [ "$status" -ne 2 ]; then
  echo "FAIL: duplicate waiver exited $status, expected 2" >&2
  exit 1
fi

# A non-positive valid-for is an invocation error: exit 2.
set +e
"$cli" waive "$tmp/waive-baseline.json" --relation imports --source library:ostov --target yojson --by az --reason "again" --valid-for 0 --recovery "again" > /dev/null 2>&1
status=$?
set -e
if [ "$status" -ne 2 ]; then
  echo "FAIL: a zero valid-for exited $status, expected 2" >&2
  exit 1
fi

# verify-gate re-checks the certificate over the same files: holds.
"$cli" verify-gate "$tmp/verdict-certificate.json" "$tmp/ostov-policy.json" lib/dune lib/format/dune bin/dune test/dune > "$tmp/verify-holds.json"
grep -q '"verdict":"holds"' "$tmp/verify-holds.json"
digest=$(sed -n 's/.*"graph_digest":"\([0-9a-f]*\)".*/\1/p' "$tmp/verdict-certificate.json")
grep -q "\"subject\":\"$digest\"" "$tmp/verify-holds.json"

# check --format text and sarif over the same files.
"$cli" check "$tmp/ostov-policy.json" lib/dune lib/format/dune bin/dune test/dune --format text > "$tmp/gate-text.txt"
grep -q "holds" "$tmp/gate-text.txt"
"$cli" check "$tmp/ostov-policy.json" lib/dune lib/format/dune bin/dune test/dune --format sarif > "$tmp/gate-sarif.json"
grep -q '"level":"pass"' "$tmp/gate-sarif.json"

# An unknown format is an invocation error: exit 2.
set +e
"$cli" check "$tmp/ostov-policy.json" lib/dune --format yaml > /dev/null 2>&1
status=$?
set -e
if [ "$status" -ne 2 ]; then
  echo "FAIL: check with an unknown format exited $status, expected 2" >&2
  exit 1
fi

# Tamper one dune file: verify-gate refutes, exit 1.
sed 's/(libraries digestif yojson)/(libraries digestif)/' lib/dune > "$tmp/tampered-dune"
if "$cli" verify-gate "$tmp/verdict-certificate.json" "$tmp/ostov-policy.json" "$tmp/tampered-dune" lib/format/dune bin/dune test/dune > "$tmp/verify-refuted.json" 2> /dev/null; then
  echo "FAIL: verify-gate accepted a tampered dune file" >&2
  exit 1
fi
grep -q '"verdict":"refuted"' "$tmp/verify-refuted.json"

# A malformed dune file is an invocation error: exit 2.
printf '%s\n' '(library (name broken' > "$tmp/broken-dune"
set +e
"$cli" extract "$tmp/broken-dune" > /dev/null 2>&1
status=$?
set -e
if [ "$status" -ne 2 ]; then
  echo "FAIL: extract over a broken dune file exited $status, expected 2" >&2
  exit 1
fi

# SCIP extraction: a fixture index yields uses and implements facts.
cat > "$tmp/index.scip.json" <<'EOF'
{
  "metadata": {"projectRoot": "file:///tmp", "toolInfo": {"name": "demo-indexer"}},
  "documents": [
    {"language": "ocaml", "relativePath": "lib/a.ml",
     "occurrences": [
       {"range": [0, 0, 10], "symbol": "ocaml.a.x.", "symbol_roles": 1},
       {"range": [4, 2, 6], "symbol": "ocaml.b.y."}
     ]},
    {"language": "ocaml", "relativePath": "lib/b.ml",
     "occurrences": [
       {"range": [0, 0, 10], "symbol": "ocaml.b.y.", "symbol_roles": 1},
       {"range": [3, 4, 8], "symbol": "ocaml.a.x."}
     ]}
  ],
  "symbol_information": [
    {"symbol": "ocaml.b.y.", "kind": 5, "relationships": [{"symbol": "ocaml.a.x.", "kinds": [2]}]}
  ]
}
EOF
"$cli" extract-scip "$tmp/index.scip.json" > "$tmp/scip-facts.json"
grep -q '"relation":"uses_symbol"' "$tmp/scip-facts.json"
grep -q '"source":"lib/b.ml"' "$tmp/scip-facts.json"
grep -q '"relation":"implements_nominal"' "$tmp/scip-facts.json"
grep -q '"target":"lib/a.ml"' "$tmp/scip-facts.json"

# SCIP end-to-end: the real scip-typescript output of a demo project
# (committed at test/fixtures/scip-demo.json) gates like any other facts.
"$cli" extract-scip test/fixtures/scip-demo.json > "$tmp/scip-real.json"
grep -q '"relation":"uses_symbol"' "$tmp/scip-real.json"
grep -q '"source":"src/api.ts"' "$tmp/scip-real.json"
grep -q '"target":"src/user.ts"' "$tmp/scip-real.json"
"$cli" check "$tmp/ratchet-policy.json" test/fixtures/scip-demo.json --baseline "$tmp/waive-baseline.json" > "$tmp/scip-gate.json"
grep -q '"verdict":"holds"' "$tmp/scip-gate.json"

# A complete manifest has nothing to synthesize: unknown, exit 3.
cat > "$tmp/complete.json" <<'EOF'
{"schema_version":1,"language":"go","extractor":"scip-go","version":"1.2.3","relations":["imports","uses_symbol","implements_nominal","satisfies_structural","calls"],"blindness":[]}
EOF
set +e
"$cli" control "$tmp/complete.json" > /dev/null 2>&1
status=$?
set -e
if [ "$status" -ne 3 ]; then
  echo "FAIL: control over a complete manifest exited $status, expected 3" >&2
  exit 1
fi

# A format error is an invocation error: exit 2.
printf '%s\n' '{"schema_version":2}' > "$tmp/broken.json"
set +e
"$cli" cert "$tmp/broken.json" > /dev/null 2>&1
status=$?
set -e
if [ "$status" -ne 2 ]; then
  echo "FAIL: cert over a broken facts file exited $status, expected 2" >&2
  exit 1
fi

echo "cli-scenario: PASS"
