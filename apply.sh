#!/system/bin/sh

MODDIR="${0%/*}"
LOG="/dev/altyn_cacerts.log"
STAGE="/dev/altyn_cacerts"
APEX_CACERTS="/apex/com.android.conscrypt/cacerts"
CERT_HASH="0d0afc8d.0"
SRC_CERT="$MODDIR/cacerts/$CERT_HASH"
SELINUX_CTX="u:object_r:system_security_cacerts_file:s0"

log() {
  echo "$(date '+%Y-%m-%d %H:%M:%S' 2>/dev/null) [$1] $2" >> "$LOG" 2>/dev/null || true
}

MODE="${1:-manual}"
log "$MODE" "Starting apply.sh (MODDIR=$MODDIR)"

if [ ! -f "$SRC_CERT" ]; then
  log "$MODE" "ERROR: Missing source cert $SRC_CERT"
  exit 1
fi

if [ ! -d "$APEX_CACERTS" ] || [ -z "$(ls -A "$APEX_CACERTS" 2>/dev/null)" ]; then
  log "$MODE" "DEFER: $APEX_CACERTS is not ready yet"
  exit 0
fi

# 1. Prepare RAM-only tmpfs staging directory once
if [ ! -f "$STAGE/$CERT_HASH" ]; then
  mkdir -p "$STAGE"

  if ! grep -q " $STAGE " /proc/mounts; then
    if ! /system/bin/mount -t tmpfs -o mode=755 tmpfs "$STAGE" 2>/dev/null; then
      mount -t tmpfs -o mode=755 tmpfs "$STAGE" || {
        log "$MODE" "ERROR: Failed to mount tmpfs at $STAGE"
        exit 1
      }
    fi
  else
    /system/bin/mount -o remount,rw "$STAGE" 2>/dev/null || mount -o remount,rw "$STAGE" 2>/dev/null || true
  fi

  # Copy existing system CA certs from APEX into RAM tmpfs + add Sectigo DV R36
  cp -f "$APEX_CACERTS"/* "$STAGE"/ 2>/dev/null || true
  cp -f "$SRC_CERT" "$STAGE/$CERT_HASH"

  chown 0:2000 "$STAGE" 2>/dev/null || chown root:shell "$STAGE" 2>/dev/null || true
  chmod 0755 "$STAGE"
  chown 1000:1000 "$STAGE"/* 2>/dev/null || chown system:system "$STAGE"/* 2>/dev/null || true
  chmod 0644 "$STAGE"/*

  if [ -x /system/bin/chcon ]; then
    /system/bin/chcon -R "$SELINUX_CTX" "$STAGE" 2>/dev/null || true
  elif command -v chcon >/dev/null 2>&1; then
    chcon -R "$SELINUX_CTX" "$STAGE" 2>/dev/null || true
  fi

  /system/bin/mount -o remount,ro "$STAGE" 2>/dev/null || mount -o remount,ro "$STAGE" 2>/dev/null || true
  log "$MODE" "Prepared $STAGE (certs=$(ls -1 "$STAGE" | wc -l))"
fi

# 2. Bind-mount into init, zygote, webview_zygote, and adbd mount namespaces
NSENTER="/system/bin/nsenter"
[ -x "$NSENTER" ] || NSENTER="$(command -v nsenter 2>/dev/null || true)"
MOUNT_BIN="/system/bin/mount"
[ -x "$MOUNT_BIN" ] || MOUNT_BIN="mount"

if [ -z "$NSENTER" ]; then
  log "$MODE" "ERROR: nsenter not found"
  exit 1
fi

PIDS="1 $(pidof zygote64 2>/dev/null) $(pidof zygote 2>/dev/null) $(pidof webview_zygote 2>/dev/null) $(pidof adbd 2>/dev/null)"
MOUNTED_NEW=0

for p in $PIDS; do
  [ -n "$p" ] || continue
  [ -r "/proc/$p/mounts" ] || continue
  if grep -q "tmpfs $APEX_CACERTS " "/proc/$p/mounts"; then
    continue
  fi
  if "$NSENTER" -t "$p" -m -F -- "$MOUNT_BIN" -o bind "$STAGE" "$APEX_CACERTS" 2>/dev/null || \
     "$NSENTER" -t "$p" -m -- "$MOUNT_BIN" -o bind "$STAGE" "$APEX_CACERTS" 2>/dev/null; then
    log "$MODE" "Bind-mounted $STAGE -> $APEX_CACERTS in PID $p"
    MOUNTED_NEW=1
  else
    log "$MODE" "WARN: Failed to bind-mount in PID $p"
  fi
done

# 3. Restart target app only when system is already booted and app is running
if [ "$MOUNTED_NEW" -eq 1 ] && [ "$MODE" != "post-fs-data" ]; then
  if [ "$(getprop sys.boot_completed 2>/dev/null)" = "1" ] && [ -n "$(pidof kz.altyn.portalmobile 2>/dev/null)" ]; then
    am force-stop kz.altyn.portalmobile >/dev/null 2>&1 || true
    log "$MODE" "Stopped running kz.altyn.portalmobile so next launch uses new namespace"
  fi
fi

exit 0
