#!/bin/sh
set -eu
project=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
export XDG_CONFIG_HOME="$temp/config" XDG_DATA_HOME="$temp/data" XDG_CACHE_HOME="$temp/cache"
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
for suite in catalog files; do
    mkdir "$temp/$suite"
    cd "$temp/$suite"
    qmake "$project/tests/$suite/$suite.pro"
    make -s -j"${JOBS:-2}"
    "./tst_$suite"
done
cd "$project"
qmltestrunner -input tests/qml
python3 -m pip install --disable-pip-version-check --no-deps --only-binary=:all: \
    --no-compile --require-hashes --target "$temp/modules" -r requirements.txt
PYTHONPATH="$project/python:$temp/modules" python3 -m unittest discover -s tests -v
