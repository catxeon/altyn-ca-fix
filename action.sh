#!/system/bin/sh

MODDIR="${0%/*}"
echo "- Applying Altyn-i Sectigo CA (0d0afc8d.0) into tmpfs..."
sh "$MODDIR/apply.sh" action
echo "- Done. Check /dev/altyn_cacerts.log for details."
