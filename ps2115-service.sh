#!/system/bin/sh

# ps2115 开机自动启动脚本
# 此脚本会在系统完全启动后自动运行

PS2115_ROOT="/data/adb/ps2115_root"
PS2115_DIR="/data/adb/ps2115_root/ps2115"
PIDFILE="$PS2115_ROOT/ps2115.pid"
LOGFILE="$PS2115_ROOT/logs/ps2115.log"
PROGRAM="$PS2115_DIR/ps2115"

# 日志函数
log() {
  local level="$1"
  shift
  local message="$@"
  local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
  echo "[$timestamp] [$level] [service.sh] $message" >> "$LOGFILE" 2>/dev/null
}

# 确保日志目录存在
mkdir -p "$PS2115_ROOT/logs"
# 设置日志目录权限，允许 media_rw 用户写入
chmod 770 "$PS2115_ROOT/logs"
chown -R root:media_rw "$PS2115_ROOT/logs" 2>/dev/null || true

# 日志轮转函数 - 限制日志文件大小
rotate_log() {
  local logfile="$1"
  local max_size=5242880  # 5MB
  
  if [ -f "$logfile" ]; then
    local file_size=$(stat -c%s "$logfile" 2>/dev/null || echo 0)
    
    if [ "$file_size" -gt "$max_size" ]; then
      log "INFO" "日志文件过大 ($(($file_size / 1024))KB)，执行轮转"
      
      # 删除旧的备份（只保留一次备份）
      rm -f "${logfile}.bak"
      
      # 当前日志重命名为备份
      mv "$logfile" "${logfile}.bak"
      
      # 创建新的空日志文件
      touch "$logfile"
      
      log "INFO" "日志轮转完成"
    fi
  fi
}

# 执行日志轮转
rotate_log "$LOGFILE"

log "INFO" "========================================"
log "INFO" "ps2115 自动启动脚本开始执行"

# 等待系统完全启动
until [ "$(getprop sys.boot_completed)" = "1" ]; do
  sleep 1
done

# 等待网络就绪
sleep 10

log "INFO" "系统已启动，检查服务状态"

# 检查是否已经在运行
if [ -f "$PIDFILE" ]; then
  PID=$(cat "$PIDFILE")
  if [ -n "$PID" ] && kill -0 "$PID" 2>/dev/null; then
    log "INFO" "服务已在运行 (PID: $PID)，跳过启动"
    exit 0
  else
    log "WARN" "发现 stale PID 文件，清理"
    rm -f "$PIDFILE"
  fi
fi

# 检查程序文件
if [ ! -f "$PROGRAM" ]; then
  log "ERROR" "程序文件不存在: $PROGRAM"
  exit 1
fi

log "INFO" "正在启动 ps2115..."

# 设置权限（立即）
log "INFO" "设置文件权限和所有者..."
chmod 755 "$PROGRAM" 2>/dev/null
chmod 644 "$PS2115_DIR/config.yaml" 2>/dev/null
chmod 755 "$PS2115_DIR" 2>/dev/null
chmod 755 "$PS2115_ROOT" 2>/dev/null

chown 0:0 "$PROGRAM" 2>/dev/null
chown 0:0 "$PS2115_DIR/config.yaml" 2>/dev/null
chown 0:0 "$PS2115_DIR" 2>/dev/null
chown 0:0 "$PS2115_ROOT" 2>/dev/null

# 设置 SELinux 上下文（必须在设置权限后）
log "INFO" "设置 SELinux 上下文..."
chcon u:object_r:exec_data_file:s0 "$PROGRAM" 2>/dev/null
chcon u:object_r:system_data_file:s0 "$PS2115_DIR/config.yaml" 2>/dev/null
chcon u:object_r:system_data_file:s0 "$PS2115_DIR" 2>/dev/null

# 验证 config.yaml 可读性
if [ ! -r "$PS2115_DIR/config.yaml" ]; then
  log "ERROR" "无法读取配置文件: $PS2115_DIR/config.yaml"
  exit 1
fi

log "INFO" "权限设置完成"

# 设置 umask 和导出，确保生成的文件其他 app 可读
# umask 002 表示新创建的文件默认权限为 664（可读写）
umask 002

# 设置 SSL 证书环境变量（解决 CGO x509 证书问题）
log "INFO" "正在检测系统 CA 证书路径..."

# Android 系统使用单独的 .0 文件存储证书（哈希命名）
# 需要指向包含这些文件的目录，而不是单个文件
CERT_DIRS="
/system/etc/security/cacerts
/apex/com.android.conscrypt/etc/security/cacerts
/apex/com.android.conscrypt/cacerts
/product/etc/security/cacerts
/vendor/etc/security/cacerts
"

# 构建证书目录列表（只包含存在的目录）
SSL_CERT_DIR=""
for cert_dir in $CERT_DIRS; do
  if [ -d "$cert_dir" ]; then
    # 检查目录中是否有 .0 文件
    cert_count=$(ls -1 "$cert_dir"/*.0 2>/dev/null | wc -l)
    if [ "$cert_count" -gt 0 ]; then
      if [ -z "$SSL_CERT_DIR" ]; then
        SSL_CERT_DIR="$cert_dir"
        log "INFO" "找到证书目录: $cert_dir ($cert_count 个证书)"
      else
        SSL_CERT_DIR="$SSL_CERT_DIR:$cert_dir"
        log "INFO" "添加额外证书目录: $cert_dir ($cert_count 个证书)"
      fi
    fi
  fi
done

if [ -n "$SSL_CERT_DIR" ]; then
  export SSL_CERT_DIR="$SSL_CERT_DIR"
  log "INFO" "SSL 证书目录已设置: $SSL_CERT_DIR"
else
  # 默认使用最常见的路径
  SSL_CERT_DIR="/system/etc/security/cacerts"
  export SSL_CERT_DIR="$SSL_CERT_DIR"
  log "WARN" "未找到标准证书目录，使用默认路径: $SSL_CERT_DIR"
fi

# 不设置 SSL_CERT_FILE，因为 Android 使用的是目录格式
unset SSL_CERT_FILE
unset REQUESTS_CA_BUNDLE

# 同时设置 Go 特定的环境变量
export GOSSL_CERT_DIR="$SSL_CERT_DIR"
unset GOSSL_CERT_FILE

# 设置 Go 调试选项，忽略 CN 不匹配问题
export GODEBUG=x509ignoreCN=0

log "INFO" "SSL 环境变量已设置"
log "INFO" "  SSL_CERT_DIR=$SSL_CERT_DIR"
log "INFO" "  SSL_CERT_FILE=未设置(使用目录模式)"
log "INFO" "  GODEBUG=$GODEBUG"

# 导出所有环境变量
export SSL_CERT_DIR
export GODEBUG
export GOSSL_CERT_DIR

# 启动服务
# 设置权限
chmod 755 "$PROGRAM"
chcon u:object_r:exec_data_file:s0 "$PROGRAM" 2>/dev/null
chcon u:object_r:system_data_file:s0 "$PS2115_DIR/config.yaml" 2>/dev/null

# 切换工作目录，确保程序能正确读取相对路径的配置文件
log "INFO" "切换工作目录到: $PS2115_DIR"
cd "$PS2115_DIR" || {
  log "ERROR" "无法切换到工作目录: $PS2115_DIR"
  exit 1
}

# 启动服务 - 以 root 运行，但程序需要确保生成的文件权限允许其他 app 访问
log "INFO" "启动程序: $PROGRAM (工作目录: $(pwd))"
nohup "$PROGRAM" >> "$LOGFILE" 2>&1 &
NEW_PID=$!
echo $NEW_PID > "$PIDFILE"

log "INFO" "程序已启动 (PID: $NEW_PID)"

# 等待启动
sleep 3

if kill -0 "$NEW_PID" 2>/dev/null; then
  log "INFO" "✓ ps2115 启动成功 (PID: $NEW_PID)"
else
  log "ERROR" "✗ ps2115 启动失败"
  rm -f "$PIDFILE"
fi

log "INFO" "自动启动脚本执行完毕"

# 更新模块描述状态
if [ -f "/data/adb/service.d/ps2115-update-status.sh" ]; then
  /data/adb/service.d/ps2115-update-status.sh
fi