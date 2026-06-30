#!/system/bin/sh

# 卸载时清理模块数据目录
rm_data() {
  ps2115_root="/data/adb/ps2115_root"
  if [ ! -d "${ps2115_root}" ]; then
    exit 1
  else
    rm -rf "${ps2115_root}"
  fi
  
  if [ -f "/data/adb/modules/ps2115_root" ]; then
    rm -rf "/data/adb/modules/ps2115_root"
  fi

  if [ -f "/data/adb/service.d/ps2115-service.sh" ]; then
    rm -f "/data/adb/service.d/ps2115-service.sh"
  fi

  if [ -f "/data/adb/service.d/ps2115-update-status.sh" ]; then
    rm -f "/data/adb/service.d/ps2115-update-status.sh"
  fi

}

rm_data