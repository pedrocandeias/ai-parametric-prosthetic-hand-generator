#!/usr/bin/env sh
# Render the model-card thumbnails: each repository model assembled at its defaults, exported
# by OpenSCAD with its colours, rendered in Blender (Cycles) with the camera in views.json.
# Writes models/active/<model dir>/thumbnail.webp and sets `thumbnail` in models-config.json.
#
#   scripts/render-thumbnails/render.sh                 all models in views.json
#   scripts/render-thumbnails/render.sh pec_hand        only these
#   PREVIEW=1 scripts/render-thumbnails/render.sh ...   small, fast PNGs in $OUT to check framing
#
# Needs `openscad` and `blender` on PATH (or $OPENSCAD / $BLENDER).
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
HERE="$ROOT/scripts/render-thumbnails"
OPENSCAD=${OPENSCAD:-openscad}
BLENDER=${BLENDER:-blender}
OUT=${OUT:-$(mktemp -d)}
IDS=${*:-$(python3 -c "import json;print(' '.join(k for k in json.load(open('$HERE/views.json')) if not k.startswith('_')))")}

for id in $IDS; do
    file=$(python3 -c "import json,sys;print(next(m['file'] for m in json.load(open('$ROOT/models/models-config.json'))['models'] if m['id']=='$id'))")
    view=$(python3 -c "import json;print(json.dumps(json.load(open('$HERE/views.json'))['$id']))")
    echo "== $id ($file)"
    # picture-only parameter overrides from views.json ("defines"), passed as -D arguments
    python3 -c "import json;[print(d) for d in json.load(open('$HERE/views.json'))['$id'].get('defines',[])]" >"$OUT/$id.defines"
    (cd "$ROOT/models" && set -- && while IFS= read -r d; do set -- "$@" -D "$d"; done <"$OUT/$id.defines" \
        && "$OPENSCAD" --backend Manifold -o "$OUT/$id.3mf" "$@" "$file" >"$OUT/$id.log" 2>&1) \
        || { cat "$OUT/$id.log"; exit 1; }
    if [ -n "${PREVIEW:-}" ]; then
        "$BLENDER" -b --factory-startup -P "$HERE/render.py" -- "$OUT/$id.3mf" "$OUT/$id.png" "$view" preview >/dev/null
        echo "   preview: $OUT/$id.png"
        continue
    fi
    dest="$ROOT/models/$(dirname "$file")/thumbnail.webp"
    "$BLENDER" -b --factory-startup -P "$HERE/render.py" -- "$OUT/$id.3mf" "$dest" "$view" >/dev/null
    echo "   wrote $dest ($(du -k "$dest" | cut -f1) kB)"
    python3 - "$ROOT/models/models-config.json" "$id" "$(dirname "$file")/thumbnail.webp" <<'PY'
import json, re, sys
path, mid, rel = sys.argv[1:]
text = open(path).read()
start = text.index('"id": "%s"' % mid)
if '"thumbnail"' in text[start:text.index('"file"', start)]:
    sys.exit(0)
# insert right before the model's "file" key, keeping the file's formatting
i = text.index('"file"', start)
indent = text[text.rfind("\n", 0, i) + 1:i]
text = text[:i] + '"thumbnail": "%s",\n%s' % (rel, indent) + text[i:]
json.loads(text)
open(path, "w").write(text)
PY
done
