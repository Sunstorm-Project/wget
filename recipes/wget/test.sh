#!/bin/sh
# wget/test.sh — runs on the Solaris 7 VM after pkgadd of SSTwget.
# Exit 0 = pass; non-zero = fail.

set -e
SST_PREFIX="${SST_PREFIX:-/opt/sst}"
WGET=${SST_PREFIX}/bin/wget

[ -x "$WGET" ] || { echo "FAIL: $WGET not executable"; exit 1; }
file "$WGET" | grep -qi sparc \
    || { echo "FAIL: $WGET is not SPARC ELF: $(file $WGET)"; exit 1; }

$WGET --version 2>&1 | head -1

# Confirm wget was built with ssl support (needed for https).
$WGET --version 2>&1 | grep -qi "ssl\|https" \
    || { echo "FAIL: wget was not built with ssl support"; exit 1; }

# Verify help runs cleanly.
$WGET --help >/dev/null 2>&1 \
    || { echo "FAIL: wget --help returned non-zero"; exit 1; }

echo "PASS: wget smoke test"
