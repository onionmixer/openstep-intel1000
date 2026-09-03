#!/bin/sh
# build-pkg.sh -- build Pro1000.pkg, the OPENSTEP Installer package for the
# Intel 8254x gigabit DriverKit driver.
#
# Run this ON an OPENSTEP 4.2 machine (it uses /NextAdmin/Installer.app/package).
# It needs an already-built Pro1000.config bundle -- build one with:
#     ./tools/nx-install-driver.sh openstep-intel1000/Pro1000 -n
# which leaves it at /tmp/Pro1000/Pro1000.config on the target.
#
# Usage:  sh build-pkg.sh <path-to-Pro1000.config> [output-dir]
#
# Produces, in output-dir (default: current directory):
#   Pro1000.pkg       -- Installer package (double-click to install into
#                        /private/Devices; then activate with Configure)
#   Pro1000.pkg.tar   -- that bundle tarred for transport (uncompressed)
#
# Note: OPENSTEP has no `dirname`, so path parents are derived with sed.

set -e

CFG="${1:-Pro1000.config}"
OUT="${2:-.}"
PKGTOOL=/NextAdmin/Installer.app/package

# directory holding this script (where Pro1000.info lives)
case "$0" in
    */*) HERE=`echo "$0" | sed 's|/[^/]*$||'` ;;
    *)   HERE=. ;;
esac

if [ ! -d "$CFG" ]; then
    echo "build-pkg.sh: no such driver bundle: $CFG" >&2
    exit 1
fi
if [ ! -x "$PKGTOOL" ]; then
    echo "build-pkg.sh: $PKGTOOL not found (run on OPENSTEP)" >&2
    exit 1
fi

CFGNAME=`basename "$CFG"`
case "$CFG" in
    */*) CFGDIR=`echo "$CFG" | sed 's|/[^/]*$||'` ;;
    *)   CFGDIR=. ;;
esac

# `package` is called WITHOUT -f.  Its usage line calls the argument
# `root-dir', and without -f that is what it is: the stage's CONTENTS
# become the installed tree.  With -f the stage's own basename is kept
# as a top-level entry and the Installer does not strip it -- measured,
# by building the same stage both ways:
#
#     with -f:      root/private/a.txt
#     without -f:   ./private/a.txt
#
# The 1.0 package was built with -f and a stage named
# pro1000-pkgstage.$$, so its archive began with that temporary name,
# PID and all.  Installing it would have produced
# /private/Drivers/i386/pro1000-pkgstage.3127/Pro1000.config.
#
# -f also decided where the bill of materials came from: with it,
# `package` walked the stage's PARENT, so a stage in /tmp put all of
# /tmp in the BOM.  Without it the BOM is the stage itself.
STAGE=/tmp/_pro1000pkgbuild
rm -rf "$STAGE" "$OUT/Pro1000.pkg" "$OUT/Pro1000.pkg.tar"
mkdir "$STAGE"

( cd "$CFGDIR" && tar cf - "$CFGNAME" ) | ( cd "$STAGE" && tar xf - )
rm -f "$STAGE/$CFGNAME/.lastBuildTime"

# driverLoader abandons a whole driver if any file in the bundle is
# group- or other-writable, so the package must not carry one.
chmod -R go-w "$STAGE"

# The BOM records ownership, and the Installer applies it.  Whatever the
# staging source happened to be owned by must not leak into the package:
# a driver bundle belongs to root.
chown -R 0 "$STAGE"
chgrp -R 0 "$STAGE"

echo "=== staged ==="
ls -l "$STAGE/$CFGNAME"

# build the package (no icon). stdin from /dev/null so it never blocks on a prompt.
"$PKGTOOL" "$STAGE" "$HERE/Pro1000.info" -d "$OUT" < /dev/null

echo "=== bill of materials ==="
lsbom "$OUT/Pro1000.pkg/Pro1000.bom" 2>/dev/null || \
    echo "(lsbom not present; check $OUT/Pro1000.pkg by hand)"

rm -rf "$STAGE"

# tar the .pkg bundle (no gzip) for transport
( cd "$OUT" && tar cf Pro1000.pkg.tar Pro1000.pkg )

echo "built $OUT/Pro1000.pkg and $OUT/Pro1000.pkg.tar"
