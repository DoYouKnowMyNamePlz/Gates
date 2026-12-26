#!/usr/bin/env bash
# Build Gates for KDE release archives in dist/.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ID="com.github.DoYouKnowMyNamePlz.gates"
PKG="$HERE/plasma-containment/$ID"
DIST="$HERE/dist"

command -v python3 >/dev/null 2>&1 || { echo "python3 is required" >&2; exit 1; }
[ -f "$PKG/metadata.json" ] || { echo "Package not found at $PKG" >&2; exit 1; }

VERSION="$(python3 - "$PKG/metadata.json" <<'PY'
import json, sys
print(json.load(open(sys.argv[1], encoding="utf-8"))["KPlugin"]["Version"])
PY
)"

BUILD="$DIST/.build"
rm -rf "$BUILD"
mkdir -p "$BUILD"

# 1) KPackage archive: metadata.json + contents/ at archive root.
tar -C "$PKG" --sort=name \
    --owner=0 --group=0 --numeric-owner \
    -czf "$DIST/$ID-$VERSION.kpackage.tar.gz" metadata.json contents

# 2) Full source archive for direct installation with ./install.sh.
STAGE="$BUILD/gates-kde-$VERSION"
mkdir -p "$STAGE/plasma-containment"
cp -a "$HERE/README.md" "$HERE/LICENSE" "$HERE/install.sh" "$HERE/package.sh" "$STAGE/"
cp -a "$PKG" "$HERE/plasma-containment/configure-gates.py" "$HERE/plasma-containment/README.md" \
    "$STAGE/plasma-containment/"
tar -C "$BUILD" --sort=name \
    --owner=0 --group=0 --numeric-owner \
    -czf "$DIST/gates-kde-$VERSION.tar.gz" "gates-kde-$VERSION"

rm -rf "$BUILD"

# 3) Checksums.
(
    cd "$DIST"
    sha256sum "$ID-$VERSION.kpackage.tar.gz" "gates-kde-$VERSION.tar.gz" > SHA256SUMS
)

echo "Built:"
echo "  $DIST/$ID-$VERSION.kpackage.tar.gz"
echo "  $DIST/gates-kde-$VERSION.tar.gz"
echo "  $DIST/SHA256SUMS"
