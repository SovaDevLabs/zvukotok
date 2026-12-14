#!/bin/sh
# Build natively on Ubuntu 24.04 with the Ubuntu Touch click tools installed.
set -eu
project=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
arch=$(dpkg --print-architecture)
triplet=$(dpkg-architecture -qDEB_HOST_MULTIARCH)
work="$project/build/$arch"
mkdir -p "$work" "$project/outputs"
stage=$(mktemp -d "$work/stage.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT

cd "$work"
qmake "$project/zvukotok.pro" CONFIG+=release
make -j"${JOBS:-2}"
install -Dm755 zvukotok "$stage/lib/$triplet/bin/zvukotok"
strip --strip-unneeded "$stage/lib/$triplet/bin/zvukotok"
mkdir -p "$stage/qml" "$stage/python"
cp "$project"/qml/*.qml "$stage/qml/"
cp "$project"/packaging/icon.png "$project"/packaging/zvukotok.* "$stage/"
sed "s/@ARCH@/$arch/" "$project/packaging/manifest.json" > "$stage/manifest.json"
python3 -m pip install --disable-pip-version-check --no-deps --only-binary=:all: \
    --no-compile --require-hashes --target "$stage/python" -r "$project/requirements.txt"
for module in streams signin account; do
    cp "$project/python/$module.py" "$stage/python/"
done
if [ -n "${ZVUKOTOK_CLIENT_ID:-}" ]; then
    printf '%s' "$ZVUKOTOK_CLIENT_ID" | grep -Eq '^[A-Za-z0-9_-]{16,128}$' || exit 1
    printf '%s' "$ZVUKOTOK_CLIENT_ID" > "$stage/python/oauth-client"
fi
cd "$project/outputs"
click build "$stage"
file=$(python3 -c 'import json,sys; p=json.load(open(sys.argv[1])); print("{name}_{version}_{architecture}.click".format(**p))' "$stage/manifest.json")
click-review "$file"
sha256sum "$file" > "$file.sha256"
