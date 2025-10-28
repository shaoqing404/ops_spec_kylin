#!/usr/bin/env bash
# Kubernetes Deployment System - Project Sentinel
# Kubernetes集群部署系统
# 为国产桌面开发者发行版提供Kubernetes集群的快速部署和管理功能

# 引用基础模板
source "$(dirname "${BASH_SOURCE[0]}")/base_template.sh"

# 引用JSON配置管理器（用于模板创建）
source "$(dirname "${BASH_SOURCE[0]}")/json_config.sh"

# Kubernetes部署配置
K8S_DEPLOYMENT_DIR="${K8S_DEPLOYMENT_DIR:-$HOME/.ops_spec_kylin/kubernetes}"
K8S_CONFIG_DIR="${K8S_CONFIG_DIR:-$HOME/.ops_spec_kylin/kubernetes/config}"
K8S_CLUSTER_DIR="${K8S_CLUSTER_DIR:-$HOME/.ops_spec_kylin/kubernetes/clusters}"
K8S_LOG_DIR="${K8S_LOG_DIR:-$HOME/.ops_spec_kylin/kubernetes/logs}"

# 支持的Kubernetes版本
SUPPORTED_K8S_VERSIONS=("1.24" "1.25" "1.26" "1.27" "1.28")

# Kubernetes组件配置
declare -A K8S_COMPONENTS=(
    ["cri"]="containerd"
    ["network"]="calico"
    ["ingress"]="nginx"
    ["storage"]="rook-ceph"
    ["monitoring"]="prometheus-operator"
    ["logging"]="efk"
    ["service-mesh"]="istio"
)

# 集群类型配置
declare -A CLUSTER_TYPES=(
    ["single-node"]="单节点开发集群"
    ["multi-node"]="多节点生产集群"
    ["high-availability"]="高可用集群"
    ["edge-computing"]="边缘计算集群"
    ["hybrid-cloud"]="混合云集群"
)

# Kubernetes工具链
declare -A K8S_TOOLS=(
    ["kubectl"]="Kubernetes命令行工具"
    ["helm"]="包管理器和应用部署"
    ["kubeadm"]="集群引导工具"
    ["minikube"]="本地开发集群"
    ["k3s"]="轻量级Kubernetes"
    ["kind"]="Kubernetes in Docker"
)

# 初始化Kubernetes部署系统
init_kubernetes_deployment() {
    log_info "初始化Kubernetes部署系统..."

    # 创建目录结构
    create_dir "$K8S_DEPLOYMENT_DIR"
    create_dir "$K8S_CONFIG_DIR"
    create_dir "$K8S_CLUSTER_DIR"
    create_dir "$K8S_LOG_DIR"

    # 检测系统环境
    local system_distro
    local system_arch
    local kernel_version
    local cpu_cores
    local memory_gb
    local has_root

    if [[ -f /etc/os-release ]]; then
        system_distro=$(grep "^ID=" /etc/os-release | cut -d= -f2 | tr -d '"')
    fi
    system_arch=$(uname -m)
    kernel_version=$(uname -r)
    cpu_cores=$(nproc)
    memory_gb=$(free -g | grep '^Mem:' | awk '{print $2}')
    has_root=$(if [[ $EUID -eq 0 ]]; then echo "yes"; else echo "no"; fi)

    # 保存检测结果
    export DETECTED_DISTRO="$system_distro"
    export DETECTED_ARCH="$system_arch"
    export KERNEL_VERSION="$kernel_version"
    export CPU_CORES="$cpu_cores"
    export MEMORY_GB="$memory_gb"
    export HAS_ROOT_ACCESS="$has_root"

    # 验证系统要求
    if [[ $cpu_cores -lt 2 ]] || [[ $memory_gb -lt 2 ]]; then
        log_warning "系统资源可能不足: CPU=$cpu_cores cores, Memory=${memory_gb}GB"
    else
        log_success "系统资源满足Kubernetes要求"
    fi

    log_success "Kubernetes部署系统初始化完成"
    log_info "检测到系统信息 - 发行版: $system_distro, 架构: $system_arch, 内核: $kernel_version"
    log_info "资源信息 - CPU: $cpu_cores cores, 内存: ${memory_gb}GB, Root: $has_root"

    return 0
}

# 检测Kubernetes环境
detect_kubernetes_environment() {
    log_info "检测Kubernetes环境..."

    local kube_tools=()
    local cluster_status=""

    # 检测Kubectl
    if command -v kubectl >/dev/null 2>&1; then
        local kubectl_version
        kubectl_version=$(kubectl version --client --short 2>/dev/null | grep -o '[0-9]\+\.[0-9]\+' || echo "unknown")
        kube_tools+=("kubectl:$kubectl_version")
        log_success "检测到Kubectl: $kubectl_version"
    fi

    # 检测Helm
    if command -v helm >/dev/null 2>&1; then
        local helm_version
        helm_version=$(helm version --client --short 2>/dev/null | grep -o '[0-9]\+\.[0-9]\+' || echo "unknown")
        kube_tools+=("helm:$helm_version")
        log_success "检测到Helm: $helm_version"
    fi

    # 检测Kubeadm
    if command -v kubeadm >/dev/null 2>&1; then
        local kubeadm_version
        kubeadm_version=$(kubeadm version --client --short 2>/dev/null | grep -o '[0-9]\+\.[0-9]\+' || echo "unknown")
        kube_tools+=("kubeadm:$kubeadm_version")
        log_success "检测到Kubeadm: $kubeadm_version"
    fi

    # 检测Minikube
    if command -v minikube >/dev/null 2>&1; then
        local minikube_version
        minikube_version=$(minikube version 2>/dev/null | grep -o '[0-9]\+\.[0-9]\+' || echo "unknown")
        kube_tools+=("minikube:$minikube_version")
        log_success "检测到Minikube: $minikube_version"
    fi

    # 检测K3s
    if command -v k3s >/dev/null 2>&1; then
        local k3s_version
        k3s_version=$(k3s --version 2>/dev/null | grep -o '[0-9]\+\.[0-9]\+' || echo "unknown")
        kube_tools+=("k3s:$k3s_version")
        log_success "检测到K3s: $k3s_version"
    fi

    # 检测Kind
    if command -v kind >/dev/null 2>&1; then
        local kind_version
        kind_version=$(kind --version 2>/dev/null | grep -o '[0-9]\+\.[0-9]\+' || echo "unknown")
        kube_tools+=("kind:$kind_version")
        log_success "检测到Kind: $kind_version"
    fi

    # 检查集群连接
    if command -v kubectl >/dev/null 2>&1; then
        if kubectl cluster-info >/dev/null 2>&1; then
            cluster_status="connected"
            log_success "已连接到Kubernetes集群"
        else
            cluster_status="disconnected"
            log_info "未连接到Kubernetes集群"
        fi
    fi

    # 保存检测结果
    export DETECTED_KUBE_TOOLS="${kube_tools[*]}"
    export CLUSTER_CONNECTION_STATUS="$cluster_status"

    log_info "Kubernetes环境检测完成: ${#kube_tools[@]} 个工具检测到"
    return 0
}

# 安装Kubernetes工具链
install_kubernetes_tools() {
    log_info "安装Kubernetes工具链..."

    # 检查root权限
    if [[ $EUID -ne 0 ]]; then
        log_error "需要root权限安装Kubernetes工具"
        return 1
    fi

    local install_success=0

    # 根据发行版安装工具
    case "${DETECTED_DISTRO:-}" in
        "ubuntu"|"debian")
            install_kube_ubuntu
            install_success=1
            ;;
        "centos"|"fedora"|"rhel")
            install_kube_centos
            install_success=1
            ;;
        *)
            log_warning "未知发行版，尝试通用安装"
            install_kube_generic
            install_success=1
            ;;
    esac

    if [[ $install_success -eq 1 ]]; then
        log_success "Kubernetes工具链安装完成"
        return 0
    else
        log_error "Kubernetes工具链安装失败"
        return 1
    fi
}

# 安装Ubuntu系列Kubernetes工具
install_kube_ubuntu() {
    log_info "安装Ubuntu系列Kubernetes工具..."

    # 安装依赖
    if ! apt update >/dev/null 2>&1; then
        log_error "APT更新失败"
        return 1
    fi

    # 安装基础工具
    if apt install -y apt-transport-https ca-certificates curl gnupg lsb-release >/dev/null 2>&1; then
        log_success "基础依赖安装完成"
    else
        log_error "基础依赖安装失败"
        return 1
    fi

    # 添加Google Cloud公开签名密钥
    curl -fsSL https://packages.cloud.google.com/apt/doc/apt-key.gpg | apt-key add - >/dev/null 2>&1

    # 添加Kubernetes APT仓库
    cat > /etc/apt/sources.list.d/kubernetes.list << 'EOF'
deb https://apt.kubernetes.io/ kubernetes-xenial main
EOF

    if ! apt update >/dev/null 2>&1; then
        log_error "Kubernetes APT更新失败"
        return 1
    fi

    # 安装Kubernetes工具链
    if apt install -y kubectl kubeadm kubelet >/dev/null 2>&1; then
        # 锁定版本以防自动更新
        apt-mark hold kubectl kubeadm kubelet >/dev/null 2>&1
        log_success "Kubernetes核心工具安装完成"
    else
        log_error "Kubernetes核心工具安装失败"
        return 1
    fi

    # 安装Helm
    if ! command -v helm >/dev/null 2>&1; then
        curl https://baltocdn.com/helm/signature.asc | apt-key add - >/dev/null 2>&1
        echo "deb https://baltocdn.com/helm/stable/debian/ all main" > /etc/apt/sources.list.d/helm-stable-debian.list

        if apt update >/dev/null 2>&1 && apt install -y helm >/dev/null 2>&1; then
            log_success "Helm安装完成"
        else
            log_warning "Helm安装失败"
        fi
    else
        log_info "Helm已安装"
    fi

    return 0
}

# 安装CentOS系列Kubernetes
install_kube_centos() {
    log_info "安装CentOS系列Kubernetes工具..."

    # 添加Kubernetes YUM仓库
    cat > /etc/yum.repos.d/kubernetes.repo << 'EOF'
[kubernetes]
name=Kubernetes
baseurl=https://packages.cloud.google.com/yum/repos/kubernetes-el7-x86_64
enabled=1
gpgcheck=1
repo_gpgcheck=1
gpgkey=https://packages.cloud.google.com/yum/doc/yum-key.gpg https://packages.cloud.google.com/yum/doc/rpm-package-key.gpg
EOF

    # 安装Kubernetes工具链
    if command -v dnf >/dev/null 2>&1; then
        if dnf install -y kubelet kubeadm kubectl --disableexcludes=kubernetes >/dev/null 2>&1; then
            # 启用并启动kubelet
            systemctl enable kubelet >/dev/null 2>&1
            systemctl start kubelet >/dev/null 2>&1
            log_success "Kubernetes核心工具安装完成"
        else
            log_error "Kubernetes核心工具安装失败"
            return 1
        fi
    elif command -v yum >/dev/null 2>&1; then
        if yum install -y kubelet kubeadm kubectl --disableexcludes=kubernetes >/dev/null 2>&1; then
            # 启用并启动kubelet
            systemctl enable kubelet >/dev/null 2>&1
            systemctl start kubelet >/dev/null 2>&1
            log_success "Kubernetes核心工具安装完成"
        else
            log_error "Kubernetes核心工具安装失败"
            return 1
        fi
    else
        log_error "未找到支持的包管理器"
        return 1
    fi

    # 安装Helm
    if ! command -v helm >/dev/null 2>&1; then
        if curl https://baltocdn.com/helm/stable/linux-amd64/helm.tar.gz | tar xz -C /tmp >/dev/null 2>&1; then
            if mv /tmp/linux-amd64/helm /usr/local/bin/helm 2>/dev/null && chmod +x /usr/local/bin/helm >/dev/null 2>&1; then
                log_success "Helm安装完成"
            else
                log_warning "Helm安装失败"
            fi
        else
            log_warning "Helm下载失败"
        fi
    else
        log_info "Helm已安装"
    fi

    return 0
}

# 安装通用Kubernetes工具
install_kube_generic() {
    log_info "安装通用Kubernetes工具..."

    # 尝试多种包管理器
    for pm in "apt" "dnf" "yum" "pacman"; do
        if command -v "$pm" >/dev/null 2>&1; then
            log_info "尝试使用 $pm 安装Kubernetes工具"
            case "$pm" in
                "apt")
                    install_kube_ubuntu
                    return 0
                    ;;
                "dnf"|"yum")
                    install_kube_centos
                    return 0
                    ;;
                "pacman")
                    install_kube_arch
                    return 0
                    ;;
            esac
        fi
    done

    log_error "未找到支持的包管理器"
    return 1
}

# 安装Arch系列Kubernetes工具
install_kube_arch() {
    log_info "安装Arch系列Kubernetes工具..."

    # 安装基础工具
    if pacman -Sy --noconfirm curl gnupg >/dev/null 2>&1; then
        log_success "基础依赖安装完成"
    else
        log_error "基础依赖安装失败"
        return 1
    fi

    # 安装Kubernetes工具
    if pacman -S --noconfirm kubectl kubeadm kubelet >/dev/null 2>&1; then
        # 启动kubelet
        systemctl enable kubelet >/dev/null 2>&1
        systemctl start kubelet >/dev/null 2>&1
        log_success "Kubernetes核心工具安装完成"
    else
        log_error "Kubernetes核心工具安装失败"
        return 1
    fi

    # 安装Helm
    if ! pacman -S --noconfirm helm >/dev/null 2>&1; then
        log_warning "Helm安装失败"
    else
        log_success "Helm安装完成"
    fi

    return 0
}

# 部署单节点Kubernetes集群
deploy_single_node_cluster() {
    local cluster_name="${1:-single-node}"
    local k8s_version="${2:-${SUPPORTED_K8S_VERSIONS[-1]}}"

    log_info "部署单节点Kubernetes集群: $cluster_name (K8s $k8s_version)"

    # 检查root权限
    if [[ $EUID -ne 0 ]]; then
        log_error "需要root权限部署Kubernetes集群"
        return 1
    fi

    # 预检查
    if ! preflight_check_single_node; then
        log_error "单节点集群预检查失败"
        return 1
    fi

    # 配置系统参数
    if ! configure_system_parameters; then
        log_error "系统参数配置失败"
        return 1
    fi

    # 创建集群配置
    local cluster_config
    cluster_config=$(create_single_node_kubeadm_config "$cluster_name" "$k8s_version")

    if [[ -z "$cluster_config" ]]; then
        log_error "无法生成集群配置"
        return 1
    fi

    # 初始化集群
    if ! initialize_kubernetes_cluster "$cluster_config"; then
        log_error "集群初始化失败"
        return 1
    fi

    # 配置网络插件
    if ! install_cni_plugin; then
        log_error "CNI插件安装失败"
        return 1
    fi

    # 配置存储
    if ! install_storage_class; then
        log_warning "存储类安装失败"
    fi

    log_success "单节点Kubernetes集群部署完成: $cluster_name"
    return 0
}

# 单节点集群预检查
preflight_check_single_node() {
    log_info "执行单节点集群预检查..."

    # 检查容器运行时
    if ! command -v docker >/dev/null 2>&1 && ! command -v containerd >/dev/null 2>&1; then
        log_error "未检测到容器运行时 (Docker/Containerd)"
        return 1
    fi

    # 检查端口可用性
    local required_ports=(6443 10250 10251 10252)
    for port in "${required_ports[@]}"; do
        if ss -tuln | grep -q ":$port "; then
            log_error "端口 $port 已被占用"
            return 1
        fi
    done

    # 检查swap禁用
    if swapon -s | grep -q '^/'; then
        log_warning "检测到启用的SWAP，建议禁用"
        # 自动禁用swap
        swapoff -a 2>/dev/null && echo "swapoff -a" >> /etc/fstab
        log_info "SWAP已禁用"
    fi

    # 检查iptables
    if ! iptables -L >/dev/null 2>&1; then
        log_warning "iptables不可用"
    fi

    log_success "单节点集群预检查通过"
    return 0
}

# 配置系统参数
configure_system_parameters() {
    log_info "配置Kubernetes系统参数..."

    # 启用net.bridge.bridge-nf-call-iptables
    if ! sysctl net.bridge.bridge-nf-call-iptables=1 >/dev/null 2>&1; then
        log_warning "无法设置net.bridge.bridge-nf-call-iptables"
    fi

    # 启用net.bridge.bridge-nf-call-ip6tables
    if ! sysctl net.bridge.bridge-nf-call-ip6tables=1 >/dev/null 2>&1; then
        log_warning "无法设置net.bridge.bridge-nf-call-ip6tables"
    fi

    # 启用net.ipv4.ip_forward
    if ! sysctl net.ipv4.ip_forward=1 >/dev/null 2>&1; then
        log_warning "无法设置net.ipv4.ip_forward"
    fi

    # 创建持久化配置
    cat > /etc/sysctl.d/99-kubernetes.conf << 'EOF'
net.bridge.bridge-nf-call-iptables = 1
net.bridge.bridge-nf-call-ip6tables = 1
net.ipv4.ip_forward = 1
EOF

    # 配置Kubelet cgroup驱动
    mkdir -p /etc/systemd/system/kubelet.service.d
    cat > /etc/systemd/system/kubelet.service.d/10-kubeadm.conf << 'EOF'
[Service]
Environment="KUBELET_CGROUP_ARGS=--cgroup-driver=systemd"
Environment="KUBELET_EXTRA_ARGS="
EOF

    systemctl daemon-reload >/dev/null 2>&1
    systemctl restart kubelet >/dev/null 2>&1

    log_success "系统参数配置完成"
    return 0
}

# 创建单节点kubeadm配置
create_single_node_kubeadm_config() {
    local cluster_name="$1"
    local k8s_version="$2"

    log_info "创建kubeadm配置: $cluster_name"

    local config_file="$K8S_CONFIG_DIR/kubeadm-config-$cluster_name.yaml"
    create_dir "$(dirname "$config_file")"

    cat > "$config_file" << EOF
apiVersion: kubeadm.k8s.io/v1beta3
kind: InitConfiguration
localAPIEndpoint:
  advertiseAddress: "0.0.0.0"
  bindPort: 6443
nodeRegistration:
  criSocket: "/var/run/containerd/containerd.sock"
  name: "$HOSTNAME"
  taints: []
---
apiVersion: kubeadm.k8s.io/v1beta3
kind: ClusterConfiguration
controlPlaneEndpoint: "127.0.0.1:6443"
clusterName: "$cluster_name"
imageRepository: "registry.k8s.io"
kubernetesVersion: "v$k8s_version"
networking:
  dnsDomain: "cluster.local"
  serviceSubnet: "10.96.0.0/12"
  podSubnet: "10.244.0.0/16"
scheduler: {}
controllerManager: {}
EOF

    # 添加网络插件配置
    cat >> "$config_file" << 'EOF'
---
apiVersion: kubelet.config.k8s.io/v1beta1
kind: KubeletConfiguration
cgroupDriver: systemd
---
apiVersion: kubeproxy.config.k8s.io/v1alpha1
kind: KubeProxyConfiguration
mode: iptables
EOF

    log_success "kubeadm配置创建完成: $config_file"
    echo "$config_file"
    return 0
}

# 初始化Kubernetes集群
initialize_kubernetes_cluster() {
    local config_file="$1"

    log_info "初始化Kubernetes集群..."

    if [[ ! -f "$config_file" ]]; then
        log_error "配置文件不存在: $config_file"
        return 1
    fi

    # 执行kubeadm init
    if kubeadm init --config "$config_file" >/dev/null 2>&1; then
        log_success "Kubernetes集群初始化完成"

        # 配置kubectl
        mkdir -p $HOME/.kube
        if cp -i /etc/kubernetes/admin.conf $HOME/.kube/config >/dev/null 2>&1; then
            chown $(id -u):$(id -g) $HOME/.kube/config >/dev/null 2>&1
            log_success "kubectl配置完成"
        else
            log_warning "kubectl配置失败"
        fi

        return 0
    else
        log_error "Kubernetes集群初始化失败"
        return 1
    fi
}

# 安装CNI网络插件
install_cni_plugin() {
    local plugin="${1:-calico}"

    log_info "安装CNI网络插件: $plugin"

    case "$plugin" in
        "calico")
            install_calico_network
            ;;
        "flannel")
            install_flannel_network
            ;;
        "weave")
            install_weave_network
            ;;
        "cilium")
            install_cilium_network
            ;;
        *)
            log_error "不支持的CNI插件: $plugin"
            return 1
            ;;
    esac

    return 0
}

# 安装Calico网络
install_calico_network() {
    log_info "安装Calico网络插件..."

    local calico_config="$K8S_CONFIG_DIR/calico.yaml"

    # 下载Calico配置
    if curl -L https://docs.projectcalico.org/manifests/calico.yaml -o "$calico_config" >/dev/null 2>&1; then
        # 配置Pod网络CIDR
        sed -i 's/192\.168\.0\.0\/16/10.244.0.0\/16/' "$calico_config" >/dev/null 2>&1

        # 应用Calico配置
        if kubectl apply -f "$calico_config" >/dev/null 2>&1; then
            log_success "Calico网络插件安装完成"
            return 0
        else
            log_error "Calico配置应用失败"
            return 1
        fi
    else
        log_error "Calico配置下载失败"
        return 1
    fi
}

# 安装Flannel网络
install_flannel_network() {
    log_info "安装Flannel网络插件..."

    # 应用Flannel配置
    if kubectl apply -f https://github.com/flannel-io/flannel/releases/latest/download/kube-flannel.yml >/dev/null 2>&1; then
        log_success "Flannel网络插件安装完成"
        return 0
    else
        log_error "Flannel配置应用失败"
        return 1
    fi
}

# 安装Weave网络
install_weave_network() {
    log_info "安装Weave网络插件..."

    # 应用Weave配置
    if kubectl apply -f https://github.com/weaveworks/weave/releases/download/v2.8.1/weave-daemonset-k8s.yaml >/dev/null 2>&1; then
        log_success "Weave网络插件安装完成"
        return 0
    else
        log_error "Weave配置应用失败"
        return 1
    fi
}

# 安装Cilium网络
install_cilium_network() {
    log_info "安装Cilium网络插件..."

    # 添加Helm仓库
    if helm repo add cilium https://helm.cilium.io/ >/dev/null 2>&1; then
        # 安装Cilium
        if helm install cilium cilium/cilium --namespace kube-system >/dev/null 2>&1; then
            log_success "Cilium网络插件安装完成"
            return 0
        else
            log_error "Cilium安装失败"
            return 1
        fi
    else
        log_error "Cilium Helm仓库添加失败"
        return 1
    fi
}

# 安装存储类
install_storage_class() {
    local storage_type="${1:-rook-ceph}"

    log_info "安装存储类: $storage_type"

    case "$storage_type" in
        "rook-ceph")
            install_rook_ceph_storage
            ;;
        "local-path")
            install_local_path_storage
            ;;
        "nfs")
            install_nfs_storage
            ;;
        *)
            log_error "不支持的存储类型: $storage_type"
            return 1
            ;;
    esac

    return 0
}

# 安装Rook Ceph存储
install_rook_ceph_storage() {
    log_info "安装Rook Ceph存储..."

    # 添加Helm仓库
    if helm repo add rook-release https://charts.rook.io/release && helm repo update >/dev/null 2>&1; then
        # 创建命名空间
        if kubectl create namespace rook-ceph >/dev/null 2>&1; then
            # 安装Rook Operator
            if helm install rook-ceph rook-release/rook-ceph --namespace rook-ceph >/dev/null 2>&1; then
                # 等待Operator就绪
                sleep 10
                log_success "Rook Ceph存储安装完成"
                return 0
            else
                log_error "Rook Operator安装失败"
                return 1
            fi
        else
            log_error "Rook Ceph命名空间创建失败"
            return 1
        fi
    else
        log_error "Rook Helm仓库添加失败"
        return 1
    fi
}

# 安装Local Path存储
install_local_path_storage() {
    log_info "安装Local Path存储..."

    # 应用Local Path Provisioner
    if kubectl apply -f https://raw.githubusercontent.com/rancher/local-path-provisioner/v0.0.24/deploy/local-path-storage.yaml >/dev/null 2>&1; then
        # 设置为默认StorageClass
        if kubectl patch storageclass local-path -p '{"metadata": {"annotations":{"storageclass.kubernetes.io/is-default-class":"true"}}}' >/dev/null 2>&1; then
            log_success "Local Path存储安装完成并设为默认"
            return 0
        else
            log_error "Local Path StorageClass设置失败"
            return 1
        fi
    else
        log_error "Local Path Provisioner安装失败"
        return 1
    fi
}

# 安装NFS存储
install_nfs_storage() {
    log_info "安装NFS存储..."

    # 添加Helm仓库
    if helm repo add nfs-subdir-external-provisioner https://kubernetes-sigs.github.io/nfs-subdir-external-provisioner/ >/dev/null 2>&1; then
        # 安装NFS Provisioner
        if helm install nfs-subdir-external-provisioner nfs-subdir-external-provisioner/nfs-subdir-external-provisioner \
            --set nfs.server=nfs-server \
            --set nfs.path=/exports >/dev/null 2>&1; then
            log_success "NFS存储安装完成"
            return 0
        else
            log_error "NFS Provisioner安装失败"
            return 1
        fi
    else
        log_error "NFS Helm仓库添加失败"
        return 1
    fi
}

# 管理Kubernetes集群
manage_kubernetes_cluster() {
    local action="$1"
    local cluster_name="$2"

    require_param "$action" "操作类型"

    case "$action" in
        "deploy-single")
            deploy_single_node_cluster "$cluster_name"
            ;;
        "deploy-multi")
            deploy_multi_node_cluster "$cluster_name"
            ;;
        "install-dashboard")
            install_kubernetes_dashboard
            ;;
        "install-monitoring")
            install_monitoring_stack
            ;;
        "install-logging")
            install_logging_stack
            ;;
        "show-status")
            show_kubernetes_status
            ;;
        *)
            log_error "不支持的操作: $action"
            return 1
            ;;
    esac

    return 0
}

# 部署多节点Kubernetes集群
deploy_multi_node_cluster() {
    local cluster_name="${1:-multi-node}"

    log_info "部署多节点Kubernetes集群: $cluster_name"

    # TODO: 实现多节点集群部署逻辑
    log_warning "多节点集群部署功能待实现"
    log_info "建议使用kubeadm join命令手动添加节点"

    return 0
}

# 安装Kubernetes仪表板
install_kubernetes_dashboard() {
    log_info "安装Kubernetes Dashboard..."

    # 应用Dashboard配置
    if kubectl apply -f https://raw.githubusercontent.com/kubernetes/dashboard/v2.7.0/aio/deploy/recommended.yaml >/dev/null 2>&1; then
        # 创建管理员用户
        create_dashboard_admin_user

        log_success "Kubernetes Dashboard安装完成"
        return 0
    else
        log_error "Kubernetes Dashboard安装失败"
        return 1
    fi
}

# 创建Dashboard管理员用户
create_dashboard_admin_user() {
    log_info "创建Dashboard管理员用户..."

    local dashboard_config=$K8S_CONFIG_DIR/dashboard-admin.yaml
    cat > "$dashboard_config" << 'EOF'
apiVersion: v1
kind: ServiceAccount
metadata:
  name: admin-user
  namespace: kubernetes-dashboard
---
apiVersion: clusterrolebinding.io/v1
kind: ClusterRoleBinding
metadata:
  name: admin-user
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: cluster-admin
subjects:
- kind: ServiceAccount
  name: admin-user
  namespace: kubernetes-dashboard
EOF

    if kubectl apply -f "$dashboard_config" >/dev/null 2>&1; then
        # 获取token
        local token
        token=$(kubectl -n kubernetes-dashboard create token admin-user 2>/dev/null || echo "获取token失败")
        log_info "Dashboard管理员Token: $token"
    else
        log_warning "Dashboard管理员用户创建失败"
    fi
}

# 安装监控栈
install_monitoring_stack() {
    log_info "安装Kubernetes监控栈..."

    # 添加Prometheus Operator Helm仓库
    if helm repo add prometheus-community https://prometheus-community.github.io/helm-charts && \
       helm repo update >/dev/null 2>&1; then

        # 创建监控命名空间
        kubectl create namespace monitoring >/dev/null 2>&1 || true

        # 安装Prometheus Operator
        if helm install prometheus prometheus-community/kube-prometheus-stack -n monitoring >/dev/null 2>&1; then
            log_success "Prometheus Operator安装完成"
            return 0
        else
            log_error "Prometheus Operator安装失败"
            return 1
        fi
    else
        log_error "Helm仓库添加失败"
        return 1
    fi
}

# 安装日志栈
install_logging_stack() {
    log_info "安装Kubernetes日志栈..."

    # 添加EFK Helm仓库
    if helm repo add elastic https://helm.elastic.co && helm repo update >/dev/null 2>&1; then

        # 创建日志命名空间
        kubectl create namespace logging >/dev/null 2>&1 || true

        # 安装Elasticsearch
        if helm install elasticsearch elastic/elasticsearch -n logging \
           --set replicas=1 \
           --set volumeClaimTemplate.resources.requests.storage=1Gi >/dev/null 2>&1; then

            # 安装Kibana
            if helm install kibana elastic/kibana -n logging >/dev/null 2>&1; then

                # 安装Fluentd
                if helm install fluentd stable/fluentd-elasticsearch -n logging >/dev/null 2>&1; then
                    log_success "EFK日志栈安装完成"
                    return 0
                else
                    log_error "Fluentd安装失败"
                    return 1
                fi
            else
                log_error "Kibana安装失败"
                return 1
            fi
        else
            log_error "Elasticsearch安装失败"
            return 1
        fi
    else
        log_error "Helm仓库添加失败"
        return 1
    fi
}

# 显示Kubernetes集群状态
show_kubernetes_status() {
    log_info "显示Kubernetes集群状态..."

    echo "=== Kubernetes Cluster Status ==="
    echo "Generated: $(date)"
    echo ""

    # 集群信息
    echo "Cluster Information:"
    if kubectl cluster-info >/dev/null 2>&1; then
        echo "  Status: CONNECTED"
        if kubectl get nodes >/dev/null 2>&1; then
            local node_count
            node_count=$(kubectl get nodes --no-headers 2>/dev/null | wc -l)
            echo "  Nodes: $node_count"
        else
            echo "  Nodes: UNKNOWN"
        fi
        if kubectl get pods --all-namespaces >/dev/null 2>&1; then
            local pod_count
            pod_count=$(kubectl get pods --all-namespaces --no-headers 2>/dev/null | wc -l)
            echo "  Pods: $pod_count"
        else
            echo "  Pods: UNKNOWN"
        fi
    else
        echo "  Status: DISCONNECTED"
    fi

    echo ""

    # 工具版本
    echo "Installed Tools:"
    if command -v kubectl >/dev/null 2>&1; then
        echo "  kubectl: $(kubectl version --client --short 2>/dev/null | grep -o '[0-9]\+\.[0-9]\+' || echo 'unknown')"
    fi
    if command -v kubeadm >/dev/null 2>&1; then
        echo "  kubeadm: $(kubeadm version --client --short 2>/dev/null | grep -o '[0-9]\+\.[0-9]\+' || echo 'unknown')"
    fi
    if command -v helm >/dev/null 2>&1; then
        echo "  helm: $(helm version --client --short 2>/dev/null | grep -o '[0-9]\+\.[0-9]\+' || echo 'unknown')"
    fi

    echo ""

    # 命名空间状态
    echo "Namespaces:"
    if kubectl get namespaces >/dev/null 2>&1; then
        kubectl get namespaces --no-headers 2>/dev/null | awk '{printf "  %-20s %s\n", $1, $3}' | sort
    else
        echo "  Cannot retrieve namespaces"
    fi

    echo ""
    echo "=== Status Complete ==="

    return 0
}

# 创建Kubernetes配置模板
create_k8s_config_template() {
    local template_type="$1"
    local output_path="$2"

    require_param "$template_type" "模板类型"
    require_param "$output_path" "输出路径"

    create_dir "$(dirname "$output_path")"

    local template_content

    case "$template_type" in
        "single-node-cluster")
            template_content='{
  "template": {
    "name": "Single Node Cluster Configuration",
    "version": "1.0.0",
    "description": "单节点Kubernetes集群配置模板",
    "metadata": {
      "generated_at": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
      "target_platform": "linux",
      "kubernetes_version": "1.27.0",
      "cluster_type": "single-node"
    },
    "cluster": {
      "name": "single-node-dev",
      "node_count": 1,
      "master_node": {
        "role": "control-plane",
        "cpu": "2+ cores",
        "memory": "4+ GB",
        "storage": "50+ GB"
      }
    },
    "components": {
      "cni": "calico",
      "ingress": "nginx",
      "storage": "local-path",
      "monitoring": "prometheus-operator",
      "dashboard": "enabled"
    },
    "networking": {
      "pod_cidr": "10.244.0.0/16",
      "service_cidr": "10.96.0.0/12",
      "dns_domain": "cluster.local"
    },
    "installation": {
      "prerequisites": [
        "Docker or Containerd runtime",
        "Swap disabled",
        "Ports 6443, 10250, 10251, 10252 available",
        "Root access required"
      ],
      "steps": [
        "Install kubeadm, kubelet, kubectl",
        "Configure system parameters",
        "Initialize cluster with kubeadm",
        "Install CNI network plugin",
        "Install additional components"
      ]
    },
    "location": "'$output_path'"
  }
}'
            ;;
        "multi-node-cluster")
            template_content='{
  "template": {
    "name": "Multi Node Cluster Configuration",
    "version": "1.0.0",
    "description": "多节点Kubernetes集群配置模板",
    "metadata": {
      "generated_at": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
      "target_platform": "linux",
      "kubernetes_version": "1.27.0",
      "cluster_type": "multi-node"
    },
    "cluster": {
      "name": "multi-node-prod",
      "node_count": "3+ nodes",
      "roles": {
        "master": {
          "count": 1,
          "cpu": "4 cores",
          "memory": "8GB",
          "storage": "100GB"
        },
        "worker": {
          "count": "2+",
          "cpu": "8 cores",
          "memory": "16GB",
          "storage": "200GB"
        }
      }
    },
    "components": {
      "cni": "calico",
      "ingress": "nginx",
      "storage": "rook-ceph",
      "monitoring": "prometheus-operator",
      "logging": "efk",
      "service-mesh": "istio"
    },
    "networking": {
      "pod_cidr": "10.244.0.0/16",
      "service_cidr": "10.96.0.0/12",
      "load_balancer": "required"
    },
    "deployment": {
      "master_node": {
        "steps": [
          "Initialize control plane with kubeadm init --control-plane-endpoint",
          "Install CNI plugin",
          "Configure load balancer"
        ]
      },
      "worker_nodes": {
        "steps": [
          "Join worker nodes with kubeadm join",
          "Verify node connectivity",
          "Install monitoring agents"
        ]
      },
      "high_availability": {
        "etcd": "3+ nodes",
        "api_server": "load balanced",
        "certificates": "shared storage"
      }
    },
    "location": "'$output_path'"
  }
}'
            ;;
        "development-environment")
            template_content='{
  "template": {
    "name": "Development Environment Configuration",
    "version": "1.0.0",
    "description": "开发环境Kubernetes配置模板",
    "metadata": {
      "generated_at": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
      "target_platform": "linux",
      "use_case": "development"
    },
    "environment": {
      "type": "minikube",
      "cpu": "2 cores",
      "memory": "4GB",
      "disk": "20GB",
      "driver": "docker"
    },
    "installed_components": {
      "ingress": true,
      "dashboard": true,
      "metrics_server": true,
      "storage_class": true
    },
    "local_tools": {
      "kustomize": true,
      "skaffold": false,
      "draft": false
    },
    "quick_start": {
      "steps": [
        "minikube start --cpus=2 --memory=4096",
        "minikube addons enable ingress",
        "kubectl apply -f manifests/"
      ],
      "access": {
        "dashboard": "minikube dashboard",
        "ingress": "minikube ip",
        "registry": "minikube registry"
      }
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
        log_success "Kubernetes配置模板创建成功: $output_path"
        return 0
    else
        log_error "Kubernetes配置模板创建失败: $output_path"
        return 1
    fi
}

# 生成Kubernetes部署报告
generate_k8s_report() {
    local report_file="${1:-$K8S_LOG_DIR/k8s_report_$(date +%Y%m%d_%H%M%S).json}"

    create_dir "$(dirname "$report_file")"

    # 检测集群状态
    local cluster_connected="false"
    local node_count=0
    local pod_count=0

    if command -v kubectl >/dev/null 2>&1 && kubectl cluster-info >/dev/null 2>&1; then
        cluster_connected="true"
        node_count=$(kubectl get nodes --no-headers 2>/dev/null | wc -l || echo "0")
        pod_count=$(kubectl get pods --all-namespaces --no-headers 2>/dev/null | wc -l || echo "0")
    fi

    # 检测已安装的工具
    local installed_tools_count=0
    for tool in "${!K8S_TOOLS[@]}"; do
        if command -v "$tool" >/dev/null 2>&1; then
            ((installed_tools_count++))
        fi
    done

    local report_content=$(cat << EOF
{
  "report": {
    "generated_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
    "kubernetes_deployment": {
      "system_info": {
        "distribution": "${DETECTED_DISTRO:-unknown}",
        "architecture": "${DETECTED_ARCH:-unknown}",
        "kernel": "${KERNEL_VERSION:-unknown}",
        "cpu_cores": $CPU_CORES,
        "memory_gb": $MEMORY_GB,
        "root_access": "${HAS_ROOT_ACCESS:-unknown}"
      },
      "detected_tools": {
        "cluster_connected": $cluster_connected,
        "installed_tools": $installed_tools_count,
        "node_count": $node_count,
        "pod_count": $pod_count,
        "detected_tools": "${DETECTED_KUBE_TOOLS:-unknown}",
        "cluster_status": "${CLUSTER_CONNECTION_STATUS:-unknown}"
      },
      "supported_versions": $(printf '%s\n' "${SUPPORTED_K8S_VERSIONS[@]}" | jq -R . | jq -s .),
      "cluster_types": {
        "single_node": $(if [[ -f "$K8S_CONFIG_DIR/kubeadm-config-single-node.yaml" ]]; then echo "true"; else echo "false"; fi),
        "multi_node": "false",
        "high_availability": "false",
        "edge_computing": "false",
        "hybrid_cloud": "false"
      },
      "components": $(printf '%s\n' "${K8S_COMPONENTS[@]}" | jq -R . | jq -s .)
    },
    "statistics": {
      "log_files": $(find "$K8S_LOG_DIR" -name "*.log" 2>/dev/null | wc -l),
      "config_templates": $(find "$K8S_CONFIG_DIR" -name "*.json" 2>/dev/null | wc -l),
      "cluster_configs": $(find "$K8S_CONFIG_DIR" -name "*.yaml" 2>/dev/null | wc -l)
    },
    "locations": {
      "deployment_dir": "$K8S_DEPLOYMENT_DIR",
      "config_dir": "$K8S_CONFIG_DIR",
      "cluster_dir": "$K8S_CLUSTER_DIR",
      "log_dir": "$K8S_LOG_DIR"
    }
  }
}
EOF
)

    echo "$report_content" > "$report_file"
    log_success "Kubernetes部署报告生成成功: $report_file"

    # 格式化输出
    if command -v jq >/dev/null 2>&1; then
        echo "$report_content" | jq .
    else
        echo "$report_content"
    fi

    return 0
}

# 主函数 - 显示Kubernetes部署系统信息
main() {
    echo "Kubernetes部署系统初始化完成"
    echo "功能包括:"
    echo "  - Kubernetes工具链安装与管理"
    echo "  - 单节点和多节点集群部署"
    echo "  - CNI网络插件配置"
    echo "  - 存储类配置"
    echo "  - 监控和日志栈部署"
    echo "  - 仪表板和管理工具"
    echo ""
    echo "支持的Kubernetes版本:"
    for version in "${SUPPORTED_K8S_VERSIONS[@]}"; do
        echo "  - $version"
    done
    echo ""
    echo "Kubernetes组件:"
    for component in "${!K8S_COMPONENTS[@]}"; do
        echo "  $component: ${K8S_COMPONENTS[$component]}"
    done
    echo ""
    echo "集群类型:"
    for cluster in "${!CLUSTER_TYPES[@]}"; do
        echo "  $cluster: ${CLUSTER_TYPES[$cluster]}"
    done
}

# 参数解析（主要用于测试和调试）
case "${1:-}" in
    --init)
        init_kubernetes_deployment
        exit $?
        ;;
    --detect)
        detect_kubernetes_environment
        exit $?
        ;;
    --install-tools)
        install_kubernetes_tools
        exit $?
        ;;
    --deploy-single)
        deploy_single_node_cluster "${2:-single-node}" "${3:-${SUPPORTED_K8S_VERSIONS[-1]}}"
        exit $?
        ;;
    --manage)
        require_param "${2:-}" "操作类型"
        manage_kubernetes_cluster "$2" "${3:-}"
        exit $?
        ;;
    --template)
        require_param "${2:-}" "模板类型"
        require_param "${3:-}" "输出路径"
        create_k8s_config_template "$2" "$3"
        exit $?
        ;;
    --report)
        generate_k8s_report "$2"
        exit $?
        ;;
    --help|-h)
        echo "用法: $0 [选项]"
        echo "选项:"
        echo "  --init                          初始化Kubernetes部署系统"
        echo "  --detect                        检测Kubernetes环境"
        echo "  --install-tools                 安装Kubernetes工具链"
        echo "  --deploy-single [NAME] [VERSION] 部署单节点集群"
        echo "  --manage ACTION [TARGET]        管理Kubernetes集群"
        echo "  --template TYPE PATH            创建配置模板"
        echo "  --report [FILE]                 生成Kubernetes报告"
        echo "  --help, -h                      显示帮助"
        exit 0
        ;;
    *)
        error_exit "未知参数: $1"
        ;;
esac

# 如果被 source，则不执行参数解析和主函数
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    init_kubernetes_deployment

    # 如果没有参数，显示默认信息
    if [[ $# -eq 0 ]]; then
        main
    fi
fi