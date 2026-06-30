#!/system/bin/sh

# 在文件系统挂载后立即执行，设置SELinux权限

# 等待系统服务启动
sleep 5

# 设置权限和SELinux上下文（必须）
PS2115_ROOT="/data/adb/ps2115_root"
PS2115_DIR="/data/adb/ps2115_root/ps2115"

if [ -d "$PS2115_DIR" ]; then
  # 设置父目录权限
  chmod 755 "$PS2115_ROOT" 2>/dev/null
  chmod 755 "$PS2115_DIR" 2>/dev/null
  
  # 设置所有文件权限
  if [ -f "$PS2115_DIR/ps2115" ]; then
    chmod 755 "$PS2115_DIR/ps2115"
    chcon u:object_r:exec_data_file:s0 "$PS2115_DIR/ps2115" 2>/dev/null
  fi
  
  # 设置config.yaml权限（644表示可读，但只能被所有者修改）
  if [ -f "$PS2115_DIR/config.yaml" ]; then
    chmod 644 "$PS2115_DIR/config.yaml"
    chcon u:object_r:system_data_file:s0 "$PS2115_DIR/config.yaml" 2>/dev/null
  fi
  
  # 设置日志目录权限
  if [ -d "$PS2115_ROOT/logs" ]; then
    chmod 755 "$PS2115_ROOT/logs"
  fi
fi
