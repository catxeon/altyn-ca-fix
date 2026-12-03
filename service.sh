#!/system/bin/sh

MODDIR="${0%/*}"

# Wait briefly on cold boot for apexd and zygote64 to initialize
i=0
while [ "$i" -lt 20 ]; do
  if [ -d /apex/com.android.conscrypt/cacerts ] && \
     [ -n "$(ls -A /apex/com.android.conscrypt/cacerts 2>/dev/null)" ] && \
     [ -n "$(pidof zygote64 2>/dev/null)" ]; then
    break
  fi
  sleep 1
  i=$((i + 1))
done

sh "$MODDIR/apply.sh" service
