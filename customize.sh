SKIPUNZIP=0

ui_print "- Installing Altyn-i Sectigo CA Fix (RAM tmpfs)"
ui_print "- Target cert: 0d0afc8d.0 (Sectigo DV R36)"

set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/apply.sh" 0 0 0755
set_perm "$MODPATH/post-fs-data.sh" 0 0 0755
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/action.sh" 0 0 0755
set_perm "$MODPATH/cacerts/0d0afc8d.0" 0 0 0644

# For temporary root users: apply immediately without requiring reboot
if [ -d /apex/com.android.conscrypt/cacerts ]; then
  ui_print "- Applying live tmpfs mount right now..."
  sh "$MODPATH/apply.sh" install
  if grep -q "tmpfs /apex/com.android.conscrypt/cacerts " /proc/1/mounts 2>/dev/null; then
    ui_print "- Live tmpfs mount active!"
  else
    ui_print "- Deferred (will apply on boot/action)."
  fi
fi
