---
description: Install complete C/C++ development toolchain with automatic package manager adaptation (apt/dnf/zypper).
---

**项目**: Project Sentinel (桌面优先, 服务器就绪)

**目标**: 根据发行版自动安装完整的 C/C++ 开发工具链, 包括编译器、调试器、构建工具

**Usage**:
```
/ops.toolchain [--lang=c|cpp|both] [--with=make,cmake,gdb] [--verify] [--dry-run]
```

**参数**:
- `--lang`: 语言选择 (c/cpp/both, 默认 both)
- `--with`: 额外工具 (make/cmake/gdb/clang/lldb, 逗号分隔)
- `--verify`: 安装后验证工具链版本
- `--dry-run`: 干运行, 显示将要安装的包

**先决条件**: 管理员权限 (sudo/root)

**步骤**:

1. **系统检测**:
   - 识别包管理器 (apt/dnf/zypper)
   - 检测发行版类型 (Debian/Ubuntu/RHEL/SUSE)
   - 检查已安装的编译器

2. **包列表映射**:
   - **Debian/Ubuntu 系**:
     - build-essential (gcc, g++, make)
     - cmake, gdb, git
   - **RHEL/CentOS/Alma 系**:
     - "Development Tools" 组
     - cmake, gdb, git
   - **SUSE/openSUSE 系**:
     - patterns-devel-base-devel_basis
     - cmake, gdb, git

3. **工具链安装**:
   - 更新包索引
   - 安装核心编译器 (gcc/g++)
   - 安装调试器 (gdb)
   - 安装构建工具 (make/cmake)
   - 安装版本管理 (git)

4. **版本验证 (--verify)**:
   - 验证 gcc --version
   - 验证 g++ --version
   - 验证 make --version
   - 验证 cmake --version
   - 验证 gdb --version
   - 生成验证报告

5. **测试编译**:
   - 创建测试 C 程序
   - 创建测试 C++ 程序
   - 编译并运行测试程序
   - 验证编译器正常工作

**输出示例**:
```json
{
  "status": "success",
  "package_manager": "apt",
  "installed_packages": [
    "build-essential",
    "cmake",
    "gdb",
    "git"
  ],
  "tools_verified": {
    "gcc": "11.4.0",
    "g++": "11.4.0",
    "make": "4.3",
    "cmake": "3.22.1",
    "gdb": "12.1"
  },
  "test_compilation": "passed"
}
```

**质量要求**:
- 支持重复执行, 已安装则跳过
- 自动适配不同发行版的包名差异
- 关键步骤输出进度和状态
- 记录详细日志

**安全**:
- 使用官方软件源
- 验证包签名 (GPG)
- 最小权限原则

**产物**:
- 编译器: /usr/bin/gcc, /usr/bin/g++
- 构建工具: /usr/bin/make, /usr/bin/cmake
- 调试器: /usr/bin/gdb
- 包清单: configs/packages/cpp-toolchain-*.json
- 安装日志: logs/toolchain_install.log
- 验证报告: logs/toolchain_verification.json

**示例**:
```bash
# 安装完整 C/C++ 工具链
/ops.toolchain --lang=both --with=cmake,gdb --verify

# 仅安装 C 编译器和 make
/ops.toolchain --lang=c --with=make

# 干运行查看将要安装的包
/ops.toolchain --dry-run
```

**对应脚本**: scripts/cpp_toolchain.sh
