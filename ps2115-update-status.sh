#!/system/bin/sh

# 更新模块描述中的运行状态

MODPATH="/data/adb/modules/ps2115_root"
MODULE_PROP="${MODPATH}/module.prop"
PS2115_ROOT="/data/adb/ps2115_root"
PS2115_PID="${PS2115_ROOT}/ps2115.pid"

# 检查服务状态
check_status() {
  if [ -f "$PS2115_PID" ]; then
    PID=$(cat "$PS2115_PID" 2>/dev/null)
    if [ -n "$PID" ] && kill -0 "$PID" 2>/dev/null; then
      return 0  # 运行中
    fi
  fi
  return 1  # 已停止
}

# 获取当前描述（保留原始描述）
get_base_description() {
  if [ -f "$MODULE_PROP" ]; then
    grep "^description=" "$MODULE_PROP" | sed 's/description=//' | sed 's/ \[.*\]$//'
  else
    echo "ps2115服务模块"
  fi
}

# 更新描述
update_description() {
  if [ ! -f "$MODULE_PROP" ]; then
    return
  fi
  
  BASE_DESC=$(get_base_description)
  
  if check_status; then
    NEW_DESC="${BASE_DESC} [✓ 运行中]"
  else
    NEW_DESC="${BASE_DESC} [✗ 已停止]"
  fi
  
  # 使用sed更新description行
  sed -i "s/^description=.*/description=${NEW_DESC}/" "$MODULE_PROP"
}

# 执行更新
update_description
