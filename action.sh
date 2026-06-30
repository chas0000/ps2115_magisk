#!/system/bin/sh

# ps2115 服务快速切换脚本 - 用于 Sukisu 快速操作

PS2115_ROOT="/data/adb/ps2115_root"
PS2115_DIR="/data/adb/ps2115_root/ps2115"
PS2115_PID="${PS2115_ROOT}/ps2115.pid"
LOGFILE="${PS2115_ROOT}/logs/ps2115.log"
PROGRAM="$PS2115_DIR/ps2115-arm64"

# 如果 arm64 版本不存在，尝试查找其他版本
if [ ! -f "$PROGRAM" ]; then
  PROGRAM="$PS2115_DIR/ps2115"
fi

run_as_su() {
    su -c "$1"
}

# 更新模块状态
update_status() {
    run_as_su "/data/adb/service.d/ps2115-update-status.sh"
}

stop_service() {
    echo "ps2115 服务正在关闭..."
    run_as_su "kill \$(cat $PS2115_PID 2>/dev/null) 2>/dev/null; rm -f $PS2115_PID"
    sleep 1
    update_status
    echo "ps2115 服务已关闭"
}

start_service() {
    echo "ps2115 服务正在启动，请稍候..."
    
    mkdir -p "$PS2115_ROOT/logs"
    chmod 755 "$PROGRAM" 2>/dev/null
    chcon u:object_r:exec_data_file:s0 "$PROGRAM" 2>/dev/null
    chcon u:object_r:system_data_file:s0 "$PS2115_DIR/config.yaml" 2>/dev/null
    
    
    # 配置 SSL 证书
    CERT_DIRS="/system/etc/security/cacerts:/apex/com.android.conscrypt/etc/security/cacerts:/apex/com.android.conscrypt/cacerts:/product/etc/security/cacerts:/vendor/etc/security/cacerts"
    SSL_CERT_DIR=$(echo "$CERT_DIRS" | tr ':' '\n' | while read dir; do [ -d "$dir" ] && echo "$dir" && break; done)
    
    export SSL_CERT_DIR="${SSL_CERT_DIR:-/system/etc/security/cacerts}"
    export GOSSL_CERT_DIR="$SSL_CERT_DIR"
    export GODEBUG=x509ignoreCN=0
    umask 002
    cd "$PS2115_DIR" || {
    log "ERROR" "无法切换到工作目录: $PS2115_DIR"
     exit 1
    }
    run_as_su "nohup $PROGRAM >> $LOGFILE 2>&1 & echo \$! > $PS2115_PID"
    sleep 1
    update_status
    echo "ps2115 已启动"
}

# 判断服务状态并切换
if [ -f "$PS2115_PID" ]; then
    PID=$(cat "$PS2115_PID" 2>/dev/null)
    if [ -n "$PID" ] && kill -0 "$PID" 2>/dev/null; then
        # 服务运行中，停止它
        stop_service
    else
        # PID 过期，启动新的
        rm -f "$PS2115_PID"
        start_service
    fi
else
    # 无 PID 文件，启动服务
    start_service
fi
