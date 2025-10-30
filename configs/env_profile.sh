# Project Sentinel 环境配置
# 此文件由bootstrap.sh自动生成

# 添加常用工具路径
export PATH="$PATH:/usr/local/bin:/opt/miniconda3/bin"

# Git配置
export GIT_EDITOR=vim

# Python路径优化
export PYTHONPATH="${PYTHONPATH}:$(pwd)"

# 开发工具路径
export DEVELOPMENT_PATH="/opt/development"

# 创建开发目录
mkdir -p "$DEVELOPMENT_PATH"/{scripts,configs,logs,docs}

# 设置别名
alias ll='ls -alF'
alias la='ls -A'
alias l='ls -CF'

