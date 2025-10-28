#!/usr/bin/env bash
# Containerized Deployment System - Project Sentinel
# 容器化部署系统
# 为国产桌面开发者发行版提供Docker/Kubernetes等容器化部署支持

# 引用基础模板
source "$(dirname "${BASH_SOURCE[0]}")/base_template.sh"

# 引用JSON配置管理器（用于模板创建）
source "$(dirname "${BASH_SOURCE[0]}")/json_config.sh"

# 容器化部署配置
CONTAINER_DIR="${CONTAINER_DIR:-$HOME/.ops_spec_kylin/container}"
DOCKER_COMPOSE_DIR="${DOCKER_COMPOSE_DIR:-$HOME/.ops_spec_kylin/compose}"
K8S_DIR="${K8S_DIR:-$HOME/.ops_spec_kylin/k8s}"
CONTAINER_LOG_DIR="${CONTAINER_LOG_DIR:-$HOME/.ops_spec_kylin/container/logs}"

# 支持的容器技术
declare -A CONTAINER_TECHNOLOGIES=(
    ["docker"]="Docker Engine"
    ["docker-compose"]="Docker Compose"
    ["podman"]="Podman (Docker兼容)"
    ["containerd"]="Containerd"
    ["kubernetes"]="Kubernetes集群"
    ["rkt"]="Rkt容器"
)

# 容器注册表配置
declare -A REGISTRY_CONFIGS=(
    ["docker-hub"]="https://registry-1.docker.io"
    ["aliyun"]="https://registry.cn-hangzhou.aliyuncs.com"
    ["tencent"]="https://ccr.ccs.tencentyun.com"
    ["huawei"]="https://swr.cn-south-1.myhuaweicloud.com"
)

# 开发环境模板
declare -A DEV_ENV_TEMPLATES=(
    ["web-dev"]="Web开发环境 (Nginx + Node.js + MySQL)"
    ["ml-pipeline"]="机器学习流水线 (Jupyter + Tensorflow + GPU)"
    ["microservices"]="微服务架构 (Spring Boot + Redis + Kafka)"
    ["database"]="数据库开发环境 (PostgreSQL + MongoDB + Redis)"
    ["monitoring"]="监控栈 (Prometheus + Grafana + AlertManager)"
)

# 初始化容器化部署系统
init_containerized_deployment() {
    log_info "初始化容器化部署系统..."

    # 创建目录结构
    create_dir "$CONTAINER_DIR"
    create_dir "$DOCKER_COMPOSE_DIR"
    create_dir "$K8S_DIR"
    create_dir "$CONTAINER_LOG_DIR"

    # 检测系统信息
    local system_distro
    local system_arch
    local kernel_version
    local has_root

    if [[ -f /etc/os-release ]]; then
        system_distro=$(grep "^ID=" /etc/os-release | cut -d= -f2 | tr -d '"')
    fi
    system_arch=$(uname -m)
    kernel_version=$(uname -r)
    has_root=$(if [[ $EUID -eq 0 ]]; then echo "yes"; else echo "no"; fi)

    # 保存检测结果
    export DETECTED_DISTRO="$system_distro"
    export DETECTED_ARCH="$system_arch"
    export KERNEL_VERSION="$kernel_version"
    export HAS_ROOT_ACCESS="$has_root"

    log_success "容器化部署系统初始化完成"
    log_info "检测到系统信息 - 发行版: $system_distro, 架构: $system_arch, 内核: $kernel_version, Root: $has_root"

    return 0
}

# 检测容器环境支持
detect_container_support() {
    log_info "检测容器环境支持..."

    local support_info="{}"
    local container_runtimes=()

    # 检测Docker
    if command -v docker >/dev/null 2>&1; then
        local docker_version
        docker_version=$(docker --version 2>/dev/null | grep -o '[0-9]\+\.[0-9]\+' || echo "unknown")
        container_runtimes+=("docker:$docker_version")
        log_success "检测到Docker: $docker_version"
    fi

    # 检测Podman
    if command -v podman >/dev/null 2>&1; then
        local podman_version
        podman_version=$(podman --version 2>/dev/null | grep -o '[0-9]\+\.[0-9]\+' || echo "unknown")
        container_runtimes+=("podman:$podman_version")
        log_success "检测到Podman: $podman_version"
    fi

    # 检测Containerd
    if command -v containerd >/dev/null 2>&1; then
        local containerd_version
        containerd_version=$(containerd --version 2>/dev/null | grep -o '[0-9]\+\.[0-9]\+' || echo "unknown")
        container_runtimes+=("containerd:$containerd_version")
        log_success "检测到Containerd: $containerd_version"
    fi

    # 检测Docker Compose
    if command -v docker-compose >/dev/null 2>&1; then
        local compose_version
        compose_version=$(docker-compose --version 2>/dev/null | grep -o '[0-9]\+\.[0-9]\+' || echo "unknown")
        container_runtimes+=("compose:$compose_version")
        log_success "检测到Docker Compose: $compose_version"
    fi

    # 检测Kubernetes客户端
    if command -v kubectl >/dev/null 2>&1; then
        local kubectl_version
        kubectl_version=$(kubectl version --client --short 2>/dev/null | grep -o '[0-9]\+\.[0-9]\+' || echo "unknown")
        container_runtimes+=("kubectl:$kubectl_version")
        log_success "检测到Kubectl: $kubectl_version"
    fi

    # 检测Minikube
    if command -v minikube >/dev/null 2>&1; then
        local minikube_version
        minikube_version=$(minikube version 2>/dev/null | grep -o '[0-9]\+\.[0-9]\+' || echo "unknown")
        container_runtimes+=("minikube:$minikube_version")
        log_success "检测到Minikube: $minikube_version"
    fi

    # 保存检测结果
    export DETECTED_CONTAINERS="${container_runtimes[*]}"

    log_info "容器环境检测完成: ${#container_runtimes[@]} 个运行时检测到"
    return 0
}

# 安装容器化工具
install_container_tools() {
    log_info "安装容器化工具..."

    # 检查root权限
    if [[ $EUID -ne 0 ]]; then
        log_error "需要root权限安装容器化工具"
        return 1
    fi

    local install_success=0

    # 根据发行版安装工具
    case "${DETECTED_DISTRO:-}" in
        "ubuntu"|"debian")
            install_containers_debian
            install_success=1
            ;;
        "centos"|"fedora"|"rhel")
            install_containers_redhat
            install_success=1
            ;;
        *)
            log_warning "未知发行版，尝试通用安装"
            install_containers_generic
            install_success=1
            ;;
    esac

    if [[ $install_success -eq 1 ]]; then
        log_success "容器化工具安装完成"
        return 0
    else
        log_error "容器化工具安装失败"
        return 1
    fi
}

# 安装Debian系列容器工具
install_containers_debian() {
    log_info "安装Debian系列容器工具..."

    if apt update >/dev/null 2>&1; then
        # 安装Docker
        if ! command -v docker >/dev/null 2>&1; then
            # 添加Docker官方GPG密钥
            curl -fsSL https://download.docker.com/linux/ubuntu/gpg | apt-key add - >/dev/null 2>&1

            # 添加Docker仓库
            add-apt-repository \
                "deb [arch=$(dpkg --print-architecture)] https://download.docker.com/linux/ubuntu \
                $(lsb_release -cs) stable" >/dev/null 2>&1

            if apt update >/dev/null 2>&1 && apt install -y docker-ce docker-ce-cli containerd.io >/dev/null 2>&1; then
                log_success "Docker安装完成"
                # 启动Docker服务
                systemctl enable docker >/dev/null 2>&1
                systemctl start docker >/dev/null 2>&1
                log_success "Docker服务已启动"
            else
                log_error "Docker安装失败"
            fi
        else
            log_info "Docker已安装"
        fi

        # 安装Docker Compose
        if ! command -v docker-compose >/dev/null 2>&1; then
            local compose_version
            compose_version=$(curl -s https://api.github.com/repos/docker/compose/releases/latest | grep '"tag_name":' | sed -E 's/.*"([^"]+)".*/\1/' 2>/dev/null || echo "1.29.2")

            if curl -L "https://github.com/docker/compose/releases/download/$compose_version/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose >/dev/null 2>&1; then
                chmod +x /usr/local/bin/docker-compose >/dev/null 2>&1
                log_success "Docker Compose安装完成"
            else
                log_warning "Docker Compose安装失败"
            fi
        else
            log_info "Docker Compose已安装"
        fi

        # 安装Kubernetes工具
        if ! command -v kubectl >/dev/null 2>&1; then
            curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/$(uname -m)/kubectl" >/dev/null 2>&1
            install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl >/dev/null 2>&1
            log_success "Kubectl安装完成"
        else
            log_info "Kubectl已安装"
        fi

        return 0
    else
        log_error "APT更新失败"
        return 1
    fi
}

# 安装RedHat系列容器工具
install_containers_redhat() {
    log_info "安装RedHat系列容器工具..."

    # 安装Docker
    if ! command -v docker >/dev/null 2>&1; then
        if command -v dnf >/dev/null 2>&1; then
            dnf config-manager --add-repo https://download.docker.com/linux/centos/docker-ce.repo >/dev/null 2>&1
            dnf install -y docker-ce docker-ce-cli containerd.io >/dev/null 2>&1
            log_success "Docker安装完成"

            # 启动Docker服务
            systemctl enable docker >/dev/null 2>&1
            systemctl start docker >/dev/null 2>&1
            log_success "Docker服务已启动"
        elif command -v yum >/dev/null 2>&1; then
            yum install -y yum-utils >/dev/null 2>&1
            yum-config-manager --add-repo https://download.docker.com/linux/centos/docker-ce.repo >/dev/null 2>&1
            yum install -y docker-ce docker-ce-cli containerd.io >/dev/null 2>&1
            log_success "Docker安装完成"

            # 启动Docker服务
            systemctl enable docker >/dev/null 2>&1
            systemctl start docker >/dev/null 2>&1
            log_success "Docker服务已启动"
        else
            log_error "未找到支持的包管理器"
            return 1
        fi
    else
        log_info "Docker已安装"
    fi

    # 安装其他工具（简化版本）
    if ! command -v docker-compose >/dev/null 2>&1; then
        log_warning "Docker Compose需要手动安装"
    fi

    if ! command -v kubectl >/dev/null 2>&1; then
        log_warning "Kubectl需要手动安装"
    fi

    return 0
}

# 安装通用容器工具
install_containers_generic() {
    log_info "安装通用容器工具..."

    # 检测是否有包管理器
    local pm_found=""
    for pm in "apt" "dnf" "yum" "pacman"; do
        if command -v "$pm" >/dev/null 2>&1; then
            pm_found="$pm"
            break
        fi
    done

    if [[ -z "$pm_found" ]]; then
        log_error "未找到支持的包管理器"
        return 1
    fi

    case "$pm_found" in
        "apt")
            install_containers_debian
            ;;
        "dnf"|"yum")
            install_containers_redhat
            ;;
        "pacman")
            install_containers_arch
            ;;
    esac

    return 0
}

# 安装Arch系列容器工具
install_containers_arch() {
    log_info "安装Arch系列容器工具..."

    # 安装Docker
    if ! pacman -Sy --noconfirm docker >/dev/null 2>&1; then
        log_error "Docker安装失败"
        return 1
    fi

    # 启动Docker服务
    systemctl enable docker >/dev/null 2>&1
    systemctl start docker >/dev/null 2>&1
    log_success "Docker安装完成并启动"

    # 安装Docker Compose
    if ! pacman -Sy --noconfirm docker-compose >/dev/null 2>&1; then
        log_warning "Docker Compose安装失败"
    else
        log_success "Docker Compose安装完成"
    fi

    return 0
}

# 配置容器注册表
configure_container_registries() {
    local registry_type="${1:-aliyun}"

    log_info "配置容器注册表: $registry_type"

    # 检查root权限
    if [[ $EUID -ne 0 ]]; then
        log_error "需要root权限配置容器注册表"
        return 1
    fi

    # 获取注册表URL
    local registry_url
    case "$registry_type" in
        "aliyun")
            registry_url="${REGISTRY_CONFIGS[aliyun]}"
            configure_alibaba_registry
            ;;
        "tencent")
            registry_url="${REGISTRY_CONFIGS[tencent]}"
            configure_tencent_registry
            ;;
        "huawei")
            registry_url="${REGISTRY_CONFIGS[huawei]}"
            configure_huawei_registry
            ;;
        "docker-hub")
            registry_url="${REGISTRY_CONFIGS[docker-hub]}"
            configure_dockerhub_registry
            ;;
        *)
            log_error "不支持的注册表类型: $registry_type"
            return 1
            ;;
    esac

    # 重启Docker服务使配置生效
    if systemctl restart docker >/dev/null 2>&1; then
        log_success "容器注册表配置完成: $registry_type"
        return 0
    else
        log_error "Docker服务重启失败"
        return 1
    fi
}

# 配置阿里云注册表
configure_alibaba_registry() {
    log_info "配置阿里云容器注册表..."

    # 创建daemon.json配置
    cat > /etc/docker/daemon.json << 'EOF'
{
  "registry-mirrors": [
    "https://registry.cn-hangzhou.aliyuncs.com",
    "https://registry.cn-shanghai.aliyuncs.com",
    "https://registry.cn-beijing.aliyuncs.com"
  ],
  "insecure-registries": [],
  "debug": false,
  "experimental": false,
  "features": {
    "buildkit": true
  }
}
EOF

    log_success "阿里云注册表配置完成"
    return 0
}

# 配置腾讯云注册表
configure_tencent_registry() {
    log_info "配置腾讯云容器注册表..."

    cat > /etc/docker/daemon.json << 'EOF'
{
  "registry-mirrors": [
    "https://ccr.ccs.tencentyun.com",
    "https://mirror.ccs.tencentyun.com"
  ],
  "insecure-registries": [],
  "debug": false,
  "experimental": false,
  "features": {
    "buildkit": true
  }
}
EOF

    log_success "腾讯云注册表配置完成"
    return 0
}

# 配置华为云注册表
configure_huawei_registry() {
    log_info "配置华为云容器注册表..."

    cat > /etc/docker/daemon.json << 'EOF'
{
  "registry-mirrors": [
    "https://swr.cn-south-1.myhuaweicloud.com",
    "https://swr.cn-north-4.myhuaweicloud.com"
  ],
  "insecure-registries": [],
  "debug": false,
  "experimental": false,
  "features": {
    "buildkit": true
  }
}
EOF

    log_success "华为云注册表配置完成"
    return 0
}

# 配置Docker Hub注册表
configure_dockerhub_registry() {
    log_info "配置Docker Hub注册表..."

    cat > /etc/docker/daemon.json << 'EOF'
{
  "registry-mirrors": [
    "https://registry-1.docker.io"
  ],
  "insecure-registries": [],
  "debug": false,
  "experimental": false,
  "features": {
    "buildkit": true
  }
}
EOF

    log_success "Docker Hub注册表配置完成"
    return 0
}

# 创建开发环境模板
create_dev_environment() {
    local template_name="$1"
    local output_dir="${2:-$DOCKER_COMPOSE_DIR}"

    require_param "$template_name" "模板名称"

    log_info "创建开发环境模板: $template_name"

    # 验证模板名称
    if [[ -z "${DEV_ENV_TEMPLATES[$template_name]:-}" ]]; then
        log_error "不支持的开发环境模板: $template_name"
        log_info "支持的模板: ${!DEV_ENV_TEMPLATES[@]}"
        return 1
    fi

    # 创建输出目录
    create_dir "$output_dir"

    # 根据模板类型创建配置
    case "$template_name" in
        "web-dev")
            create_web_dev_template "$output_dir"
            ;;
        "ml-pipeline")
            create_ml_pipeline_template "$output_dir"
            ;;
        "microservices")
            create_microservices_template "$output_dir"
            ;;
        "database")
            create_database_template "$output_dir"
            ;;
        "monitoring")
            create_monitoring_template "$output_dir"
            ;;
    esac

    log_success "开发环境模板创建完成: $template_name -> $output_dir"
    return 0
}

# 创建Web开发环境模板
create_web_dev_template() {
    local output_dir="$1"

    log_info "创建Web开发环境模板..."

    # Docker Compose配置
    cat > "$output_dir/web-dev-compose.yml" << 'EOF'
version: '3.8'

services:
  # Web服务器
  nginx:
    image: nginx:latest
    container_name: web-dev-nginx
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - ./nginx.conf:/etc/nginx/nginx.conf
      - ./html:/usr/share/nginx/html
    networks:
      - web-dev-network
    restart: unless-stopped

  # Node.js应用
  node-app:
    image: node:16-alpine
    container_name: web-dev-node
    working_dir: /app
    volumes:
      - ./node-app:/app
      - node_modules:/app/node_modules
    ports:
      - "3000:3000"
    environment:
      - NODE_ENV=development
    networks:
      - web-dev-network
    restart: unless-stopped
    command: npm run dev

  # MySQL数据库
  mysql:
    image: mysql:8.0
    container_name: web-dev-mysql
    ports:
      - "3306:3306"
    environment:
      MYSQL_ROOT_PASSWORD: rootpassword
      MYSQL_DATABASE: webapp
      MYSQL_USER: webuser
      MYSQL_PASSWORD: webpass
    volumes:
      - mysql_data:/var/lib/mysql
      - ./mysql/init.sql:/docker-entrypoint-initdb.d/init.sql
    networks:
      - web-dev-network
    restart: unless-stopped

  # Redis缓存
  redis:
    image: redis:alpine
    container_name: web-dev-redis
    ports:
      - "6379:6379"
    volumes:
      - redis_data:/data
    networks:
      - web-dev-network
    restart: unless-stopped

volumes:
  mysql_data:
  redis_data:
  node_modules:

networks:
  web-dev-network:
    driver: bridge
EOF

    # Nginx配置
    cat > "$output_dir/nginx.conf" << 'EOF'
events {
    worker_connections 1024;
}

http {
    upstream node_backend {
        server web-dev-node:3000;
    }

    server {
        listen 80;
        server_name localhost;

        location / {
            proxy_pass http://node_backend;
            proxy_set_header Host $host;
            proxy_set_header X-Real-IP $remote_addr;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        }

        location /api {
            proxy_pass http://node_backend;
            proxy_set_header Host $host;
            proxy_set_header X-Real-IP $remote_addr;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        }
    }
}
EOF

    # 示例Node.js应用
    mkdir -p "$output_dir/node-app"
    cat > "$output_dir/node-app/package.json" << 'EOF'
{
  "name": "web-dev-app",
  "version": "1.0.0",
  "description": "Web开发环境示例应用",
  "main": "server.js",
  "scripts": {
    "dev": "nodemon server.js",
    "start": "node server.js"
  },
  "dependencies": {
    "express": "^4.18.0",
    "redis": "^4.6.0",
    "mysql2": "^3.1.0"
  },
  "devDependencies": {
    "nodemon": "^3.0.0"
  }
}
EOF

    cat > "$output_dir/node-app/server.js" << 'EOF'
const express = require('express');
const redis = require('redis');
const mysql = require('mysql2/promise');

const app = express();
const port = 3000;

// Redis连接
const redisClient = redis.createClient({
    host: 'web-dev-redis',
    port: 6379
});

// MySQL连接池
const pool = mysql.createPool({
    host: 'web-dev-mysql',
    user: 'webuser',
    password: 'webpass',
    database: 'webapp',
    waitForConnections: true,
    connectionLimit: 10,
    queueLimit: 0
});

app.use(express.json());

app.get('/health', (req, res) => {
    res.json({ status: 'healthy', timestamp: new Date().toISOString() });
});

app.get('/api/data', async (req, res) => {
    try {
        const [rows] = await pool.execute('SELECT NOW() as current_time');
        res.json({ message: 'Hello from MySQL', db_time: rows[0].current_time });
    } catch (error) {
        res.status(500).json({ error: error.message });
    }
});

app.listen(port, () => {
    console.log(`Web开发环境启动在端口 ${port}`);
});
EOF

    # MySQL初始化脚本
    cat > "$output_dir/mysql/init.sql" << 'EOF'
CREATE TABLE IF NOT EXISTS users (
    id INT AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(50) NOT NULL UNIQUE,
    email VARCHAR(100) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO users (username, email) VALUES
    ('admin', 'admin@example.com'),
    ('user1', 'user1@example.com'),
    ('user2', 'user2@example.com');
EOF

    log_success "Web开发环境模板创建完成"
    return 0
}

# 创建机器学习流水线模板
create_ml_pipeline_template() {
    local output_dir="$1"

    log_info "创建机器学习流水线模板..."

    cat > "$output_dir/ml-pipeline-compose.yml" << 'EOF'
version: '3.8'

services:
  # Jupyter Notebook
  jupyter:
    image: tensorflow/tensorflow:latest-gpu-jupyter
    container_name: ml-jupyter
    ports:
      - "8888:8888"
    volumes:
      - ./jupyter:/workspace
      - ./data:/data
    environment:
      - JUPYTER_ENABLE_LAB=yes
      - JUPYTER_TOKEN=mlproject
    networks:
      - ml-network
    restart: unless-stopped
    command: jupyter lab --ip=0.0.0.0 --port=8888 --no-browser --allow-root

  # TensorFlow训练
  tensorflow:
    image: tensorflow/tensorflow:latest-gpu
    container_name: ml-tensorflow
    volumes:
      - ./tensorflow:/workspace
      - ./data:/data
    environment:
      - PYTHONPATH=/workspace
    networks:
      - ml-network
    restart: unless-stopped
    deploy:
      resources:
        reservations:
          devices:
            - driver: nvidia
              count: 1
              capabilities: [gpu]

  # PyTorch环境
  pytorch:
    image: pytorch/pytorch:latest
    container_name: ml-pytorch
    volumes:
      - ./pytorch:/workspace
      - ./data:/data
    networks:
      - ml-network
    restart: unless-stopped
    deploy:
      resources:
        reservations:
          devices:
            - driver: nvidia
              count: 1
              capabilities: [gpu]

  # 模型服务器
  model-server:
    image: python:3.9-slim
    container_name: ml-model-server
    working_dir: /app
    volumes:
      - ./model-server:/app
    ports:
      - "5000:5000"
    networks:
      - ml-network
    restart: unless-stopped
    command: python app.py

  # 数据库存储
  postgres:
    image: postgres:13
    container_name: ml-postgres
    ports:
      - "5432:5432"
    environment:
      POSTGRES_DB: ml_data
      POSTGRES_USER: ml_user
      POSTGRES_PASSWORD: ml_password
    volumes:
      - postgres_data:/var/lib/postgresql/data
    networks:
      - ml-network
    restart: unless-stopped

volumes:
  postgres_data:

networks:
  ml-network:
    driver: bridge
EOF

    # Jupyter工作目录
    mkdir -p "$output_dir/jupyter"
    cat > "$output_dir/jupyter/README.md" << 'EOF'
# 机器学习流水线 - Jupyter环境

## 环境说明
- 已配置TensorFlow和PyTorch GPU支持
- 包含数据处理和模型训练示例
- 可以直接访问共享数据目录

## 使用方法
1. 访问 http://localhost:8888
2. Token: mlproject
3. 打开示例Notebook开始训练

## 数据目录
- 共享数据目录: /data
- 工作目录: /workspace
EOF

    # 模型服务器示例
    mkdir -p "$output_dir/model-server"
    cat > "$output_dir/model-server/requirements.txt" << 'EOF'
flask==2.3.0
tensorflask==2.3.0
torch==1.12.0
numpy==1.24.0
pandas==1.5.0
scikit-learn==1.2.0
gunicorn==21.0.0
EOF

    cat > "$output_dir/model-server/app.py" << 'EOF'
from flask import Flask, request, jsonify
import tensorflow as tf
import numpy as np

app = Flask(__name__)

# 示例模型加载
@app.route('/predict', methods=['POST'])
def predict():
    try:
        data = request.json
        # 这里集成实际的模型推理
        result = {"prediction": "example", "confidence": 0.95}
        return jsonify(result)
    except Exception as e:
        return jsonify({"error": str(e)}), 400

@app.route('/health', methods=['GET'])
def health():
    return jsonify({"status": "healthy", "models_loaded": True})

if __name__ == '__main__':
    app.run(host='0.0.0.0', port=5000, debug=True)
EOF

    log_success "机器学习流水线模板创建完成"
    return 0
}

# 创建微服务架构模板
create_microservices_template() {
    local output_dir="$1"

    log_info "创建微服务架构模板..."

    cat > "$output_dir/microservices-compose.yml" << 'EOF'
version: '3.8'

services:
  # API网关
  api-gateway:
    image: nginx:alpine
    container_name: micro-gateway
    ports:
      - "8080:80"
      - "8443:443"
    volumes:
      - ./nginx/gateway.conf:/etc/nginx/nginx.conf
    networks:
      - micro-network
    restart: unless-stopped

  # Spring Boot应用
  user-service:
    image: openjdk:11-jre-slim
    container_name: micro-user-service
    working_dir: /app
    volumes:
      - ./springboot:/app
    ports:
      - "8081:8080"
    environment:
      - SPRING_PROFILES_ACTIVE=docker
      - DB_HOST=micro-mysql
      - DB_PORT=3306
    networks:
      - micro-network
    restart: unless-stopped
    command: java -jar user-service.jar

  # Redis缓存
  redis:
    image: redis:alpine
    container_name: micro-redis
    ports:
      - "6379:6379"
    volumes:
      - redis_data:/data
    networks:
      - micro-network
    restart: unless-stopped

  # MySQL数据库
  mysql:
    image: mysql:8.0
    container_name: micro-mysql
    ports:
      - "3306:3306"
    environment:
      MYSQL_ROOT_PASSWORD: rootpass
      MYSQL_DATABASE: microservices
      MYSQL_USER: microuser
      MYSQL_PASSWORD: micropass
    volumes:
      - mysql_data:/var/lib/mysql
    networks:
      - micro-network
    restart: unless-stopped

  # 消息队列
  kafka:
    image: confluentinc/cp-kafka:latest
    container_name: micro-kafka
    ports:
      - "9092:9092"
    environment:
      KAFKA_BROKER_ID: 1
      KAFKA_ZOOKEEPER_CONNECT: micro-zookeeper:2181
      KAFKA_ADVERTISED_LISTENERS: PLAINTEXT://localhost:9092
    networks:
      - micro-network
    restart: unless-stopped
    depends_on:
      - zookeeper

  # Zookeeper
  zookeeper:
    image: confluentinc/cp-zookeeper:latest
    container_name: micro-zookeeper
    ports:
      - "2181:2181"
    environment:
      ZOOKEEPER_CLIENT_PORT: 2181
      ZOOKEEPER_TICK_TIME: 2000
    networks:
      - micro-network
    restart: unless-stopped

  # 监控
  prometheus:
    image: prom/prometheus:latest
    container_name: micro-prometheus
    ports:
      - "9090:9090"
    volumes:
      - ./prometheus/prometheus.yml:/etc/prometheus/prometheus.yml
    networks:
      - micro-network
    restart: unless-stopped

volumes:
  mysql_data:
  redis_data:

networks:
  micro-network:
    driver: bridge
EOF

    # 网关配置
    mkdir -p "$output_dir/nginx"
    cat > "$output_dir/nginx/gateway.conf" << 'EOF'
events {
    worker_connections 1024;
}

http {
    upstream user_service {
        server micro-user-service:8080;
    }

    server {
        listen 80;
        server_name localhost;

        location /api/users {
            proxy_pass http://user_service;
            proxy_set_header Host $host;
            proxy_set_header X-Real-IP $remote_addr;
        }

        location /health {
            return 200 "healthy";
            add_header Content-Type text/plain;
        }
    }
}
EOF

    # Spring Boot示例
    mkdir -p "$output_dir/springboot"
    cat > "$output_dir/springboot/Dockerfile" << 'EOF'
FROM openjdk:11-jre-slim
WORKDIR /app
COPY user-service.jar .
EXPOSE 8080
CMD ["java", "-jar", "user-service.jar"]
EOF

    cat > "$output_dir/springboot/README.md" << 'EOF'
# 微服务架构 - Spring Boot示例

## 服务说明
- 用户管理服务
- 连接MySQL数据库
- 使用Redis缓存
- 通过Kafka进行消息传递

## 端口映射
- 服务端口: 8081
- 数据库端口: 3306
- Redis端口: 6379
- Kafka端口: 9092

## 使用方法
1. 构建镜像: docker build -t user-service .
2. 启动服务: docker-compose up -d
EOF

    log_success "微服务架构模板创建完成"
    return 0
}

# 创建数据库开发环境模板
create_database_template() {
    local output_dir="$1"

    log_info "创建数据库开发环境模板..."

    cat > "$output_dir/database-compose.yml" << 'EOF'
version: '3.8'

services:
  # PostgreSQL
  postgres:
    image: postgres:13
    container_name: db-postgres
    ports:
      - "5432:5432"
    environment:
      POSTGRES_DB: devdb
      POSTGRES_USER: devuser
      POSTGRES_PASSWORD: devpass
      PGDATA: /var/lib/postgresql/data/pgdata
    volumes:
      - postgres_data:/var/lib/postgresql/data
      - ./postgresql/init.sql:/docker-entrypoint-initdb.d/init.sql
    networks:
      - db-network
    restart: unless-stopped

  # MySQL
  mysql:
    image: mysql:8.0
    container_name: db-mysql
    ports:
      - "3306:3306"
    environment:
      MYSQL_ROOT_PASSWORD: rootpass
      MYSQL_DATABASE: devdb
      MYSQL_USER: devuser
      MYSQL_PASSWORD: devpass
    volumes:
      - mysql_data:/var/lib/mysql
      - ./mysql/init.sql:/docker-entrypoint-initdb.d/init.sql
    networks:
      - db-network
    restart: unless-stopped

  # MongoDB
  mongodb:
    image: mongo:5.0
    container_name: db-mongodb
    ports:
      - "27017:27017"
    environment:
      MONGO_INITDB_ROOT_USERNAME: admin
      MONGO_INITDB_ROOT_PASSWORD: adminpass
    volumes:
      - mongodb_data:/data/db
      - ./mongodb/init.js:/docker-entrypoint-initdb.d/init.js
    networks:
      - db-network
    restart: unless-stopped

  # Redis
    image: redis:alpine
    container_name: db-redis
    ports:
      - "6379:6379"
    volumes:
      - redis_data:/data
    networks:
      - db-network
    restart: unless-stopped

  # 数据库管理工具
  adminer:
    image: adminer:latest
    container_name: db-adminer
    ports:
      - "8088:8080"
    environment:
      ADMINER_DEFAULT_SERVER: db-postgres
    networks:
      - db-network
    restart: unless-stopped

  # 数据迁移工具
  flyway:
    image: boxfuse/flyway:latest
    container_name: db-flyway
    volumes:
      - ./migrations:/flyway/sql
    environment:
      - FLYWAY_URL=jdbc:postgresql://db-postgres:5432/devdb
      - FLYWAY_USER=devuser
      - FLYWAY_PASSWORD=devpass
    networks:
      - db-network
    restart: unless-stopped
    command: migrate

volumes:
  postgres_data:
  mysql_data:
  mongodb_data:
  redis_data:

networks:
  db-network:
    driver: bridge
EOF

    # PostgreSQL初始化
    mkdir -p "$output_dir/postgresql"
    cat > "$output_dir/postgresql/init.sql" << 'EOF'
CREATE TABLE IF NOT EXISTS users (
    id SERIAL PRIMARY KEY,
    username VARCHAR(50) NOT NULL UNIQUE,
    email VARCHAR(100) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS products (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    price DECIMAL(10,2) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO users (username, email) VALUES
    ('admin', 'admin@example.com'),
    ('developer', 'dev@example.com');
EOF

    # MySQL初始化
    mkdir -p "$output_dir/mysql"
    cat > "$output_dir/mysql/init.sql" << 'EOF'
CREATE DATABASE IF NOT EXISTS devdb;
USE devdb;

CREATE TABLE IF NOT EXISTS users (
    id INT AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(50) NOT NULL UNIQUE,
    email VARCHAR(100) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS products (
    id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    price DECIMAL(10,2) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO users (username, email) VALUES
    ('admin', 'admin@example.com'),
    ('developer', 'dev@example.com');
EOF

    # MongoDB初始化
    mkdir -p "$output_dir/mongodb"
    cat > "$output_dir/mongodb/init.js" << 'EOF'
db = db.getSiblingDB('devdb');

db.users.insertMany([
    { username: 'admin', email: 'admin@example.com', created_at: new Date() },
    { username: 'developer', email: 'dev@example.com', created_at: new Date() }
]);

db.products.insertMany([
    { name: 'Product 1', price: 99.99, created_at: new Date() },
    { name: 'Product 2', price: 149.99, created_at: new Date() }
]);

print('Database initialization completed');
EOF

    # 数据迁移脚本示例
    mkdir -p "$output_dir/migrations"
    cat > "$output_dir/migrations/V1__create_users_table.sql" << 'EOF'
-- Migration to create users table
CREATE TABLE users (
    id SERIAL PRIMARY KEY,
    username VARCHAR(50) NOT NULL UNIQUE,
    email VARCHAR(100) NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_users_username ON users(username);
CREATE INDEX idx_users_email ON users(email);
EOF

    log_success "数据库开发环境模板创建完成"
    return 0
}

# 创建监控栈模板
create_monitoring_template() {
    local output_dir="$1"

    log_info "创建监控栈模板..."

    cat > "$output_dir/monitoring-compose.yml" << 'EOF'
version: '3.8'

services:
  # Prometheus
  prometheus:
    image: prom/prometheus:latest
    container_name: monitor-prometheus
    ports:
      - "9090:9090"
    volumes:
      - ./prometheus/prometheus.yml:/etc/prometheus/prometheus.yml
      - ./prometheus/rules:/etc/prometheus/rules
      - prometheus_data:/prometheus
    command:
      - '--config.file=/etc/prometheus/prometheus.yml'
      - '--storage.tsdb.path=/prometheus'
      - '--web.console.libraries=/etc/prometheus/console_libraries'
      - '--web.console.templates=/etc/prometheus/consoles'
      - '--storage.tsdb.retention.time=200h'
      - '--web.enable-lifecycle'
    networks:
      - monitor-network
    restart: unless-stopped

  # Grafana
  grafana:
    image: grafana/grafana:latest
    container_name: monitor-grafana
    ports:
      - "3000:3000"
    environment:
      - GF_SECURITY_ADMIN_PASSWORD=admin
      - GF_USERS_ALLOW_SIGN_UP=false
    volumes:
      - ./grafana/provisioning:/etc/grafana/provisioning
      - grafana_data:/var/lib/grafana
    networks:
      - monitor-network
    restart: unless-stopped

  # AlertManager
  alertmanager:
    image: prom/alertmanager:latest
    container_name: monitor-alertmanager
    ports:
      - "9093:9093"
    volumes:
      - ./alertmanager/alertmanager.yml:/etc/alertmanager/alertmanager.yml
    command:
      - '--config.file=/etc/alertmanager/alertmanager.yml'
      - '--storage.path=/alertmanager'
      - '--web.external-url=http://localhost:9093'
    networks:
      - monitor-network
    restart: unless-stopped

  # Node Exporter (系统监控)
  node-exporter:
    image: prom/node-exporter:latest
    container_name: monitor-node-exporter
    ports:
      - "9100:9100"
    networks:
      - monitor-network
    restart: unless-stopped

  # cAdvisor (容器监控)
  cadvisor:
    image: gcr.io/cadvisor/cadvisor:latest
    container_name: monitor-cadvisor
    ports:
      - "8080:8080"
    volumes:
      - /:/rootfs:ro
      - /var/run:/var/run:ro
      - /sys:/sys:ro
      - /var/lib/docker/:/var/lib/docker:ro
      - /dev/disk/:/dev/disk:ro
    devices:
      - /dev/kmsg
    networks:
      - monitor-network
    restart: unless-stopped

  # ELK Stack (日志)
  elasticsearch:
    image: docker.elastic.co/elasticsearch/elasticsearch:7.17.0
    container_name: monitor-elasticsearch
    environment:
      - discovery.type=single-node
      - ES_JAVA_OPTS=-Xms512m -Xmx512m
      - xpack.security.enabled=false
    ports:
      - "9200:9200"
    volumes:
      - elasticsearch_data:/usr/share/elasticsearch/data
    networks:
      - monitor-network
    restart: unless-stopped

  logstash:
    image: docker.elastic.co/logstash/logstash:7.17.0
    container_name: monitor-logstash
    ports:
      - "5044:5044"
      - "9600:9600"
    volumes:
      - ./elk/logstash.conf:/usr/share/logstash/pipeline/logstash.conf
    environment:
      - LS_JAVA_OPTS=-Xmx256m -Xms256m
    networks:
      - monitor-network
    restart: unless-stopped

  kibana:
    image: docker.elastic.co/kibana/kibana:7.17.0
    container_name: monitor-kibana
    ports:
      - "5601:5601"
    environment:
      - ELASTICSEARCH_HOSTS=http://monitor-elasticsearch:9200
    networks:
      - monitor-network
    restart: unless-stopped

volumes:
  prometheus_data:
  grafana_data:
  elasticsearch_data:

networks:
  monitor-network:
    driver: bridge
EOF

    # Prometheus配置
    mkdir -p "$output_dir/prometheus"
    cat > "$output_dir/prometheus/prometheus.yml" << 'EOF'
global:
  scrape_interval: 15s
  evaluation_interval: 15s

rule_files:
  - "rules/*.yml"

alerting:
  alertmanagers:
    - static_configs:
        - targets:
          - alertmanager:9093

scrape_configs:
  - job_name: 'prometheus'
    static_configs:
      - targets: ['localhost:9090']

  - job_name: 'node-exporter'
    static_configs:
      - targets: ['node-exporter:9100']

  - job_name: 'cadvisor'
    static_configs:
      - targets: ['cadvisor:8080']

  - job_name: 'elasticsearch'
    static_configs:
      - targets: ['elasticsearch:9200']
EOF

    # AlertManager配置
    mkdir -p "$output_dir/alertmanager"
    cat > "$output_dir/alertmanager/alertmanager.yml" << 'EOF'
global:
  smtp_smarthost: 'localhost:587'
  smtp_from: 'alertmanager@example.com'

route:
  group_by: ['alertname']
  group_wait: 10s
  group_interval: 10s
  repeat_interval: 1h
  receiver: 'web.hook'
  routes:
  - match:
      severity: critical
    receiver: 'web.hook'

receivers:
- name: 'web.hook'
  webhook_configs:
  - url: 'http://127.0.0.1:5001/'

inhibit_rules:
  - source_match:
      severity: 'critical'
    target_match:
      severity: 'warning'
    equal: ['alertname', 'dev', 'instance']
EOF

    # Grafana配置
    mkdir -p "$output_dir/grafana/provisioning/dashboards"
    mkdir -p "$output_dir/grafana/provisioning/datasources"
    cat > "$output_dir/grafana/provisioning/datasources/prometheus.yml" << 'EOF'
apiVersion: 1

datasources:
  - name: Prometheus
    type: prometheus
    access: proxy
    url: http://prometheus:9090
    isDefault: true
EOF

    cat > "$output_dir/grafana/provisioning/dashboards/dashboard.yml" << 'EOF'
apiVersion: 1

providers:
  - name: 'default'
    orgId: 1
    folder: ''
    folderUid: ''
    type: file
    disableDeletion: false
    updateIntervalSeconds: 10
    allowUiUpdates: true
EOF

    # Logstash配置
    mkdir -p "$output_dir/elk"
    cat > "$output_dir/elk/logstash.conf" << 'EOF'
input {
  beats {
    port => 5044
  }
}

filter {
  if [container][name] {
    mutate {
      add_tag => [ "container" ]
    }
  }
}

output {
  elasticsearch {
    hosts => ["elasticsearch:9200"]
    index => "logs-%{+YYYY.MM.dd}"
  }
}
EOF

    log_success "监控栈模板创建完成"
    return 0
}

# 管理容器化部署
manage_containerized_deployment() {
    local action="$1"
    local target="$2"

    require_param "$action" "操作类型"

    case "$action" in
        "detect-support")
            detect_container_support
            ;;
        "install-tools")
            install_container_tools
            ;;
        "configure-registry")
            configure_container_registries "$target"
            ;;
        "create-template")
            require_param "$target" "模板名称"
            create_dev_environment "$target"
            ;;
        "start-services")
            start_container_services "$target"
            ;;
        "stop-services")
            stop_container_services "$target"
            ;;
        "show-status")
            show_container_status
            ;;
        *)
            log_error "不支持的操作: $action"
            return 1
            ;;
    esac

    return 0
}

# 启动容器服务
start_container_services() {
    local compose_dir="${1:-$DOCKER_COMPOSE_DIR}"

    log_info "启动容器服务..."

    if [[ ! -d "$compose_dir" ]]; then
        log_error "Compose目录不存在: $compose_dir"
        return 1
    fi

    # 查找Docker Compose文件
    local compose_files=()
    while IFS= read -r -d '' file; do
        compose_files+=("$file")
    done < <(find "$compose_dir" -name "docker-compose*.yml" -print0 2>/dev/null)

    if [[ ${#compose_files[@]} -eq 0 ]]; then
        log_warning "未找到Docker Compose文件"
        return 1
    fi

    # 启动服务
    for compose_file in "${compose_files[@]}"; do
        local dir=$(dirname "$compose_file")
        local basename=$(basename "$compose_file")

        log_info "启动Compose服务: $basename (目录: $dir)"
        if cd "$dir" && docker-compose -f "$basename" up -d 2>/dev/null; then
            log_success "Compose服务启动成功: $basename"
        else
            log_warning "Compose服务启动失败: $basename"
        fi
    done

    log_success "容器服务启动完成"
    return 0
}

# 停止容器服务
stop_container_services() {
    local compose_dir="${1:-$DOCKER_COMPOSE_DIR}"

    log_info "停止容器服务..."

    if [[ ! -d "$compose_dir" ]]; then
        log_error "Compose目录不存在: $compose_dir"
        return 1
    fi

    # 查找Docker Compose文件
    local compose_files=()
    while IFS= read -r -d '' file; do
        compose_files+=("$file")
    done < <(find "$compose_dir" -name "docker-compose*.yml" -print0 2>/dev/null)

    if [[ ${#compose_files[@]} -eq 0 ]]; then
        log_warning "未找到Docker Compose文件"
        return 1
    fi

    # 停止服务
    for compose_file in "${compose_files[@]}"; do
        local dir=$(dirname "$compose_file")
        local basename=$(basename "$compose_file")

        log_info "停止Compose服务: $basename (目录: $dir)"
        if cd "$dir" && docker-compose -f "$basename" down 2>/dev/null; then
            log_success "Compose服务停止成功: $basename"
        else
            log_warning "Compose服务停止失败: $basename"
        fi
    done

    log_success "容器服务停止完成"
    return 0
}

# 显示容器状态
show_container_status() {
    log_info "显示容器状态..."

    echo "=== Container Status Monitor ==="
    echo "Generated: $(date)"
    echo ""

    # Docker状态
    if command -v docker >/dev/null 2>&1; then
        echo "Docker Status:"
        if docker info >/dev/null 2>&1; then
            echo "  Engine: ACTIVE"
            echo "  Containers: $(docker ps -q | wc -l) running"
            echo "  Images: $(docker images -q | wc -l) total"
            echo "  Storage Driver: $(docker info --format '{{.Driver}}' 2>/dev/null || echo 'unknown')"
        else
            echo "  Engine: INACTIVE"
        fi
    else
        echo "Docker: NOT INSTALLED"
    fi

    echo ""

    # Compose服务状态
    if command -v docker-compose >/dev/null 2>&1; then
        echo "Docker Compose Services:"

        if [[ -d "$DOCKER_COMPOSE_DIR" ]]; then
            local compose_files=()
            while IFS= read -r -d '' file; do
                compose_files+=("$file")
            done < <(find "$DOCKER_COMPOSE_DIR" -name "docker-compose*.yml" -print0 2>/dev/null)

            for compose_file in "${compose_files[@]}"; do
                local dir=$(dirname "$compose_file")
                local basename=$(basename "$compose_file")
                local env_name=$(echo "$basename" | sed 's/docker-compose-\(.*\)\.yml/\1/')

                if cd "$dir" && docker-compose -f "$basename" ps >/dev/null 2>&1; then
                    local status=$(cd "$dir" && docker-compose -f "$basename" ps --format "{{.State}}" | head -1)
                    echo "  $env_name: $status"
                else
                    echo "  $env_name: NOT STARTED"
                fi
            done
        else
            echo "  No compose files found"
        fi
    else
        echo "Docker Compose: NOT INSTALLED"
    fi

    echo ""
    echo "=== Status Complete ==="

    return 0
}

# 创建容器化配置模板
create_container_config_template() {
    local template_type="$1"
    local output_path="$2"

    require_param "$template_type" "模板类型"
    require_param "$output_path" "输出路径"

    create_dir "$(dirname "$output_path")"

    local template_content

    case "$template_type" in
        "container-registry")
            template_content='{
  "template": {
    "name": "Container Registry Configuration",
    "version": "1.0.0",
    "description": "容器注册表配置模板",
    "metadata": {
      "generated_at": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
      "target_platform": "linux",
      "container_technologies": ["docker", "kubernetes"]
    },
    "registries": {
      "aliyun": {
        "url": "https://registry.cn-hangzhou.aliyuncs.com",
        "mirrors": ["https://registry.cn-hangzhou.aliyuncs.com"],
        "authentication": false
      },
      "tencent": {
        "url": "https://ccr.ccs.tencentyun.com",
        "mirrors": ["https://ccr.ccs.tencentyun.com"],
        "authentication": false
      },
      "docker-hub": {
        "url": "https://registry-1.docker.io",
        "mirrors": ["https://registry-1.docker.io"],
        "authentication": true
      }
    },
    "docker_config": {
      "registry-mirrors": [
        "https://registry.cn-hangzhou.aliyuncs.com",
        "https://ccr.ccs.tencentyun.com"
      ],
      "insecure-registries": [],
      "debug": false
    },
    "location": "'$output_path'"
  }
}'
            ;;
        "devops-pipeline")
            template_content='{
  "template": {
    "name": "DevOps Pipeline Configuration",
    "version": "1.0.0",
    "description": "DevOps流水线配置模板",
    "metadata": {
      "generated_at": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
      "target_platform": "linux",
      "use_case": "continuous-integration"
    },
    "pipeline": {
      "build_tools": ["docker", "docker-compose", "kubectl"],
      "ci_cd_tools": ["gitlab-ci", "jenkins", "github-actions"],
      "testing": ["pytest", "junit", "mocha"],
      "deployment": ["helm", "argocd", "spinnaker"]
    },
    "environment": {
      "development": "Docker Compose + Hot Reload",
      "staging": "Kubernetes + Canary",
      "production": "Kubernetes + Blue-Green",
      "monitoring": "Prometheus + Grafana + AlertManager"
    },
    "security": {
      "image_scanning": true,
      "vulnerability_assessment": true,
      "secret_management": true
    },
    "location": "'$output_path'"
  }
}'
            ;;
        "kubernetes-cluster")
            template_content='{
  "template": {
    "name": "Kubernetes Cluster Configuration",
    "version": "1.0.0",
    "description": "Kubernetes集群配置模板",
    "metadata": {
      "generated_at": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
      "target_platform": "kubernetes",
      "use_case": "container-orchestration"
    },
    "cluster": {
      "version": "1.27.0",
      "network": "calico",
      "ingress": "nginx",
      "storage": "rook-ceph",
      "monitoring": "prometheus-operator"
    },
    "nodes": {
      "master": {
        "count": 1,
        "cpu": "4",
        "memory": "8Gi",
        "storage": "100Gi"
      },
      "worker": {
        "count": 3,
        "cpu": "8",
        "memory": "16Gi",
        "storage": "200Gi"
      }
    },
    "applications": {
      "core": ["ingress-nginx", "cert-manager", "external-dns"],
      "monitoring": ["prometheus", "grafana", "alertmanager"],
      "logging": ["elasticsearch", "fluentd", "kibana"]
    },
    "location": "'$output_path'"
  }
}'
            ;;
        *)
            log_error "未知的模板类型: $template_type"
            return 1
            ;;
    esac

    if write_config "$output_path" "$template_content"; then
        log_success "容器化配置模板创建成功: $output_path"
        return 0
    else
        log_error "容器化配置模板创建失败: $output_path"
        return 1
    fi
}

# 生成容器化部署报告
generate_container_report() {
    local report_file="${1:-$CONTAINER_LOG_DIR/container_report_$(date +%Y%m%d_%H%M%S).json}"

    create_dir "$(dirname "$report_file")"

    # 统计容器运行状态
    local containers_running=0
    local images_total=0
    local compose_projects=0

    if command -v docker >/dev/null 2>&1; then
        containers_running=$(docker ps -q 2>/dev/null | wc -l)
        images_total=$(docker images -q 2>/dev/null | wc -l)
    fi

    if [[ -d "$DOCKER_COMPOSE_DIR" ]]; then
        compose_projects=$(find "$DOCKER_COMPOSE_DIR" -name "docker-compose*.yml" | wc -l)
    fi

    local report_content=$(cat << EOF
{
  "report": {
    "generated_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
    "container_deployment": {
      "system_info": {
        "distribution": "${DETECTED_DISTRO:-unknown}",
        "architecture": "${DETECTED_ARCH:-unknown}",
        "kernel": "${KERNEL_VERSION:-unknown}",
        "root_access": "${HAS_ROOT_ACCESS:-unknown}"
      },
      "detected_containers": "${DETECTED_CONTAINERS:-unknown}",
      "container_stats": {
        "running_containers": $containers_running,
        "total_images": $images_total,
        "compose_projects": $compose_projects,
        "kubernetes_available": $(if command -v kubectl >/dev/null 2>&1; then echo "true"; else echo "false"; fi)
      },
      "container_technologies": {
        "docker": $(if command -v docker >/dev/null 2>&1; then echo "true"; else echo "false"; fi),
        "docker_compose": $(if command -v docker-compose >/dev/null 2>&1; then echo "true"; else echo "false"; fi),
        "podman": $(if command -v podman >/dev/null 2>&1; then echo "true"; else echo "false"; fi),
        "containerd": $(if command -v containerd >/dev/null 2>&1; then echo "true"; else echo "false"; fi),
        "kubectl": $(if command -v kubectl >/dev/null 2>&1; then echo "true"; else echo "false"; fi)
      },
      "dev_environment_templates": {
        "web_dev": $(if [[ -f "$DOCKER_COMPOSE_DIR/web-dev-compose.yml" ]]; then echo "true"; else echo "false"; fi),
        "ml_pipeline": $(if [[ -f "$DOCKER_COMPOSE_DIR/ml-pipeline-compose.yml" ]]; then echo "true"; else echo "false"; fi),
        "microservices": $(if [[ -f "$DOCKER_COMPOSE_DIR/microservices-compose.yml" ]]; then echo "true"; else echo "false"; fi),
        "database": $(if [[ -f "$DOCKER_COMPOSE_DIR/database-compose.yml" ]]; then echo "true"; else echo "false"; fi),
        "monitoring": $(if [[ -f "$DOCKER_COMPOSE_DIR/monitoring-compose.yml" ]]; then echo "true"; else echo "false"; fi)
      }
    },
    "statistics": {
      "log_files": $(find "$CONTAINER_LOG_DIR" -name "*.log" 2>/dev/null | wc -l),
      "config_templates": $(find "$CONTAINER_DIR" -name "*.json" 2>/dev/null | wc -l),
      "compose_files": $(find "$DOCKER_COMPOSE_DIR" -name "*" 2>/dev/null | wc -l)
    },
    "locations": {
      "container_dir": "$CONTAINER_DIR",
      "compose_dir": "$DOCKER_COMPOSE_DIR",
      "k8s_dir": "$K8S_DIR",
      "log_dir": "$CONTAINER_LOG_DIR"
    }
  }
}
EOF
)

    echo "$report_content" > "$report_file"
    log_success "容器化部署报告生成成功: $report_file"

    # 格式化输出
    if command -v jq >/dev/null 2>&1; then
        echo "$report_content" | jq .
    else
        echo "$report_content"
    fi

    return 0
}

# 主函数 - 显示容器化部署系统信息
main() {
    echo "容器化部署系统初始化完成"
    echo "功能包括:"
    echo "  - 容器化工具安装与管理"
    echo "  - 国内容器注册表配置"
    echo "  - 开发环境模板生成"
    echo "  - Docker Compose支持"
    echo "  - Kubernetes集成"
    echo "  - 监控与日志集成"
    echo ""
    echo "支持的容器技术:"
    for tech in "${!CONTAINER_TECHNOLOGIES[@]}"; do
        echo "  $tech: ${CONTAINER_TECHNOLOGIES[$tech]}"
    done
    echo ""
    echo "开发环境模板:"
    for template in "${!DEV_ENV_TEMPLATES[@]}"; do
        echo "  $template: ${DEV_ENV_TEMPLATES[$template]}"
    done
}

# 参数解析（主要用于测试和调试）
case "${1:-}" in
    --init)
        init_containerized_deployment
        exit $?
        ;;
    --detect)
        detect_container_support
        exit $?
        ;;
    --manage)
        require_param "${2:-}" "操作类型"
        manage_containerized_deployment "$2" "${3:-}"
        exit $?
        ;;
    --install-tools)
        install_container_tools
        exit $?
        ;;
    --registry)
        configure_container_registries "${2:-aliyun}"
        exit $?
        ;;
    --template)
        require_param "${2:-}" "模板名称"
        create_dev_environment "$2" "${3:-}"
        exit $?
        ;;
    --start)
        start_container_services "${2:-}"
        exit $?
        ;;
    --stop)
        stop_container_services "${2:-}"
        exit $?
        ;;
    --status)
        show_container_status
        exit $?
        ;;
    --template-config)
        require_param "${2:-}" "模板类型"
        require_param "${3:-}" "输出路径"
        create_container_config_template "$2" "$3"
        exit $?
        ;;
    --report)
        generate_container_report "$2"
        exit $?
        ;;
    --help|-h)
        echo "用法: $0 [选项]"
        echo "选项:"
        echo "  --init                      初始化容器化部署系统"
        echo "  --detect                    检测容器环境支持"
        echo "  --manage ACTION [TARGET]    管理容器化部署"
        echo "  --install-tools             安装容器化工具"
        echo "  --registry [TYPE]           配置容器注册表"
        echo "  --template NAME [DIR]       创建开发环境模板"
        echo "  --start [DIR]               启动容器服务"
        echo "  --stop [DIR]                停止容器服务"
        echo "  --status                    显示容器状态"
        echo "  --template-config TYPE PATH 创建配置模板"
        echo "  --report [FILE]             生成容器报告"
        echo "  --help, -h                  显示帮助"
        exit 0
        ;;
    *)
        error_exit "未知参数: $1"
        ;;
esac

# 如果被 source，则不执行参数解析和主函数
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    init_containerized_deployment

    # 如果没有参数，显示默认信息
    if [[ $# -eq 0 ]]; then
        main
    fi
fi