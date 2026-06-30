#!/system/bin/sh

SKIPUNZIP=1
SKIPMOUNT=false
PROPFILE=true
POSTFSDATA=true
LATESTARTSERVICE=true

# 检查安装环境
if [ "$BOOTMODE" != true ]; then
  abort "-----------------------------------------------------------"
  ui_print "! 请在 Magisk/KernelSU/APatch Manager 中安装本模块"
  ui_print "! 不支持从 Recovery 安装"
  abort "-----------------------------------------------------------"
elif [ "$KSU" = true ] && [ "$KSU_VER_CODE" -lt 10670 ]; then
  abort "-----------------------------------------------------------"
  ui_print "! 请升级您的 KernelSU 及其管理器"
  abort "-----------------------------------------------------------"
fi

service_dir="/data/adb/service.d"
# 检测 Root 管理器类型
if [ "$KSU" = "true" ]; then
  ui_print "- 检测到 KernelSU 版本: $KSU_VER ($KSU_VER_CODE)"
elif [ "$APATCH" = "true" ]; then
  APATCH_VER=$(cat "/data/adb/ap/version")
  ui_print "- 检测到 APatch 版本: $APATCH_VER"
else
  ui_print "- 检测到 Magisk 版本: $MAGISK_VER ($MAGISK_VER_CODE)"
fi
mkdir -p "${service_dir}"

ui_print "- 正在安装 ps2115"

# 解压模块文件(排除 META-INF)
unzip -o "$ZIPFILE" -x 'META-INF/*' -d "$MODPATH" >&2

# 如果旧模块目录存在，先删除
if [ -d "/data/adb/modules/ps2115_root" ]; then
  rm -rf "/data/adb/modules/ps2115_root"
  ui_print "- 已删除旧模块目录"
fi

# 处理 /data/adb/ps2115_root 目录
PS2115_DIR="/data/adb/ps2115_root/ps2115"

if [ -d "/data/adb/ps2115_root" ]; then
  ui_print "- 清理旧日志"
  # 删除旧日志文件
  rm -f /data/adb/ps2115_root/logs/ps2115.log
  rm -f /data/adb/ps2115_root/logs/ps2115.log.bak
  
  ui_print "- 备份现有 ps2115 数据（保留 data 目录和 config.yaml）"
  # 先删除所有旧备份
  rm -rf /data/adb/ps2115_root/ps2115_backup.*
  
  # 保存 data 目录到安全位置
  TEMP_DATA_DIR="/data/adb/ps2115_root/.ps2115_data_temp"
  if [ -d "/data/adb/ps2115_root/ps2115/data" ]; then
    mkdir -p "$TEMP_DATA_DIR"
    cp -af "/data/adb/ps2115_root/ps2115/data/." "$TEMP_DATA_DIR/" 2>/dev/null
    ui_print "- 已保存 data 目录"
  fi
  
  # 保存 config.yaml 到安全位置
  TEMP_CONFIG_FILE="/data/adb/ps2115_root/.ps2115_config_temp"
  if [ -f "/data/adb/ps2115_root/ps2115/config.yaml" ]; then
    cp -af "/data/adb/ps2115_root/ps2115/config.yaml" "$TEMP_CONFIG_FILE" 2>/dev/null
    ui_print "- 已保存 config.yaml"
  fi
  
  # 备份除 data 和 config.yaml 外的其他文件
  temp_bak=$(mktemp -d -p "/data/adb/ps2115_root" ps2115_backup.XXXXXXXXXX)
  for item in /data/adb/ps2115_root/ps2115/*; do
    basename_item=$(basename "$item")
    if [ "$basename_item" != "data" ] && [ "$basename_item" != "config.yaml" ]; then
      mv "$item" "${temp_bak}/" 2>/dev/null
    fi
  done
  
  # 删除旧目录
  rm -rf /data/adb/ps2115_root/ps2115
  ui_print "- 旧版本已备份到: ${temp_bak}"
else
  # 确保父目录存在
  mkdir -p "/data/adb/ps2115_root"
fi

# 创建目标目录
ui_print "- 创建目标目录: $PS2115_DIR"
mkdir -p "$PS2115_DIR"

# 验证目录是否创建成功
if [ ! -d "$PS2115_DIR" ]; then
  ui_print "! 错误: 无法创建目录 $PS2115_DIR"
  abort "安装失败"
fi

# 移动文件到目标目录
ui_print "- 部署 ps2115 文件"
ui_print "- 源目录: $MODPATH/ps2115/"
ui_print "- 目标目录: $PS2115_DIR/"

# 使用 cp 而不是 mv，更可靠
ui_print "- 复制文件..."
cp -af "$MODPATH/ps2115/." "$PS2115_DIR/"

# 恢复保存的 data 目录和 config.yaml
TEMP_DATA_DIR="/data/adb/ps2115_root/.ps2115_data_temp"
TEMP_CONFIG_FILE="/data/adb/ps2115_root/.ps2115_config_temp"

if [ -d "$TEMP_DATA_DIR" ]; then
  # 删除复制过来的新data（如果有的话），恢复旧的data
  rm -rf "$PS2115_DIR/data" 2>/dev/null
  mv "$TEMP_DATA_DIR" "$PS2115_DIR/data"
  ui_print "- 已恢复 data 目录（保留旧数据）"
fi

# 处理 config.yaml
if [ -f "$TEMP_CONFIG_FILE" ]; then
  # 旧 config.yaml 存在，保留旧的，新的改名为 config.yaml.new
  if [ -f "$PS2115_DIR/config.yaml" ]; then
    # 先删除旧的 config.yaml.new（如果存在），然后保存新配置
    rm -f "$PS2115_DIR/config.yaml.new"
    mv "$PS2115_DIR/config.yaml" "$PS2115_DIR/config.yaml.new"
    ui_print "- 检测到 config.yaml 变更，已保存新配置为 config.yaml.new"
    ui_print "  旧配置仍在使用，可手动对比更新"
  fi
  # 恢复旧的 config.yaml
  mv "$TEMP_CONFIG_FILE" "$PS2115_DIR/config.yaml"
  ui_print "- 已恢复旧 config.yaml"
elif [ -f "$PS2115_DIR/config.yaml" ]; then
  # 这是首次安装或config.yaml被删除了，保持新的即可
  ui_print "- config.yaml 首次安装"
fi

# 立即在复制后设置权限（不等待启动）
ui_print "- 设置文件权限..."
chmod 755 "$PS2115_DIR"
chmod 755 "$PS2115_DIR/ps2115" 2>/dev/null || chmod 755 "$PS2115_DIR/ps2115-arm64" 2>/dev/null
chmod 644 "$PS2115_DIR/config.yaml" 2>/dev/null
[ -f "$PS2115_DIR/config.yaml.new" ] && chmod 644 "$PS2115_DIR/config.yaml.new" 2>/dev/null
# 设置 data 目录权限，允许程序读写数据
if [ -d "$PS2115_DIR/data" ]; then
  chmod -R 755 "$PS2115_DIR/data"
fi
chown 0:0 "$PS2115_DIR"
chown 0:0 "$PS2115_DIR/ps2115" 2>/dev/null || chown 0:0 "$PS2115_DIR/ps2115-arm64" 2>/dev/null
chown 0:0 "$PS2115_DIR/config.yaml" 2>/dev/null
[ -f "$PS2115_DIR/config.yaml.new" ] && chown 0:0 "$PS2115_DIR/config.yaml.new" 2>/dev/null
if [ -d "$PS2115_DIR/data" ]; then
  chown -R 0:0 "$PS2115_DIR/data"
fi

# 验证复制结果
ui_print "- 验证安装:"
if [ -f "$PS2115_DIR/config.yaml" ]; then
  ui_print "  ✓ config.yaml 已安装"
  if [ -f "$PS2115_DIR/config.yaml.new" ]; then
    ui_print "  ℹ config.yaml.new 存在（新的配置文件，请手动对比）"
  fi
else
  ui_print "  ✗ config.yaml 缺失"
fi

if [ -f "$PS2115_DIR/ps2115-arm64" ] || [ -f "$PS2115_DIR/ps2115" ]; then
  ui_print "  ✓ 二进制文件已安装"
else
  ui_print "  ✗ 二进制文件缺失"
fi

# 列出目标目录内容
ui_print "- 目标目录内容:"
ls -la "$PS2115_DIR/" 2>&1 | while read line; do
  ui_print "  $line"
done

# 重命名二进制文件
if [ -f "$PS2115_DIR/ps2115-arm64" ]; then
  mv "$PS2115_DIR/ps2115-arm64" "$PS2115_DIR/ps2115"
fi

# 创建日志目录
mkdir -p "/data/adb/ps2115_root/logs"

# 再次确认权限（在重命名后）
ui_print "- 确认文件权限..."
chmod 755 "$PS2115_DIR"
chmod 755 "$PS2115_DIR/ps2115" 2>/dev/null
chmod 644 "$PS2115_DIR/config.yaml" 2>/dev/null
[ -f "$PS2115_DIR/config.yaml.new" ] && chmod 644 "$PS2115_DIR/config.yaml.new" 2>/dev/null
if [ -d "$PS2115_DIR/data" ]; then
  chmod -R 755 "$PS2115_DIR/data"
fi
chown 0:0 "$PS2115_DIR" 2>/dev/null
chown 0:0 "$PS2115_DIR/ps2115" 2>/dev/null
chown 0:0 "$PS2115_DIR/config.yaml" 2>/dev/null
[ -f "$PS2115_DIR/config.yaml.new" ] && chown 0:0 "$PS2115_DIR/config.yaml.new" 2>/dev/null
if [ -d "$PS2115_DIR/data" ]; then
  chown -R 0:0 "$PS2115_DIR/data"
fi

# 提取服务脚本和卸载脚本
ui_print "- 安装服务和控制脚本"
unzip -j -o "$ZIPFILE" 'uninstall.sh' -d "$MODPATH" >&2
unzip -j -o "$ZIPFILE" 'post-fs-data.sh' -d "$MODPATH" >&2
unzip -j -o "$ZIPFILE" 'ps2115-service.sh' -d "${service_dir}" >&2
unzip -j -o "$ZIPFILE" 'ps2115-update-status.sh' -d "${service_dir}" >&2
unzip -j -o "$ZIPFILE" 'action.sh' -d "$MODPATH" >&2

# 立即设置脚本的权限（因为它不在 MODPATH）
set_perm ${service_dir}/ps2115-service.sh 0 0 0755
chmod ugo+x ${service_dir}/ps2115-service.sh
set_perm ${service_dir}/ps2115-update-status.sh 0 0 0755
chmod ugo+x ${service_dir}/ps2115-update-status.sh
set_perm $MODPATH/action.sh 0 0 0755
chmod ugo+x $MODPATH/action.sh

# 设置权限
ui_print "- 设置文件权限"
set_perm_recursive $MODPATH 0 0 0755 0644
set_perm_recursive "$PS2115_DIR" 0 0 0755 0644
set_perm "$PS2115_DIR/ps2115" 0 0 0755
set_perm $MODPATH/uninstall.sh 0 0 0755
set_perm $MODPATH/post-fs-data.sh 0 0 0755
chmod ugo+x "$PS2115_DIR/ps2115" $MODPATH/uninstall.sh $MODPATH/post-fs-data.sh

# 设置 SELinux 上下文（关键！）
ui_print "- 设置 SELinux 上下文"
chcon u:object_r:system_file:s0 $MODPATH/post-fs-data.sh 2>/dev/null
chcon u:object_r:system_file:s0 ${service_dir}/ps2115-service.sh 2>/dev/null
chcon u:object_r:system_file:s0 ${service_dir}/ps2115-update-status.sh 2>/dev/null
chcon u:object_r:exec_data_file:s0 "$PS2115_DIR/ps2115" 2>/dev/null

# 根据 Root 管理器类型更新模块名称
if [ "$KSU" = "true" ]; then
  sed -i "s/name=.*/name=ps2115 for KernelSU/g" $MODPATH/module.prop
elif [ "$APATCH" = "true" ]; then
  sed -i "s/name=.*/name=ps2115 for APatch/g" $MODPATH/module.prop
else
  sed -i "s/name=.*/name=ps2115 for Magisk/g" $MODPATH/module.prop
fi

# 清理临时文件
ui_print "- 清理残留文件"
rm -rf $MODPATH/ps2115

ui_print "- 安装完成，请重启设备。"
