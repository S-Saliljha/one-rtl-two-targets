#!/bin/sh
# Run the detector on the seventeen cores of the corpus (tools/rtt/corpus/cores.tsv).
# Output: build/corpus/<core>.json and a one-line summary per core.  Needs: third_party/fetch.sh all.
set -e
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
T=$ROOT/tools/rtt; B=$ROOT/build; OUT=$B/corpus
mkdir -p "$OUT" "$B/flists"
grep -v '^#' "$T/corpus/cores.tsv" | while IFS="$(printf '\t')" read -r name src top note; do
    case $src in
        bundle:*) v=${src#bundle:}
                  [ -f "$B/asic/$v/files.txt" ] || python3 "$ROOT/tools/mkbundle.py" "$v" asic "$B/asic/$v" > /dev/null
                  python3 "$T/flist.py" bundle "$B/asic/$v" "$B/flists/corpus_$name.f" ;;
        flist:*)  python3 "$T/flist.py" template "$T/corpus/${src#flist:}" "$B/flists/corpus_$name.f" ;;
    esac
    python3 "$T/rtscan.py" "$B/flists/corpus_$name.f" "$top" "$OUT/$name.json" > "$OUT/$name.txt" 2>&1 || true
    python3 - "$OUT/$name.json" "$name" <<'PY'
import json, sys
j = json.load(open(sys.argv[1]))
rf = [f for f in j if f["rule"] == "R1"]
print("%-10s %3d storage findings, %d LUT-RAM ready" % (sys.argv[2], len(rf), sum(1 for f in rf if f.get("lutram_inferable"))))
PY
done
