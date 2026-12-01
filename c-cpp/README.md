# C / C++ 开发环境配置

> 适用平台：macOS (Apple Silicon) / Arch Linux / Windows
> 编辑器：Neovim (LazyVim) + clangd
> 最后更新：2026-12-01

## 1. 工具链总览

```mermaid
flowchart TB
    subgraph SRC["源码层"]
        A["*.c / *.cpp / *.h / *.hpp"]
    end

    subgraph EDIT["编辑层 (Neovim/LazyVim)"]
        B["clangd (LSP)"]
        C["clang-format (格式化)"]
        D["clang-tidy (静态检查)"]
        E["codelldb (调试 DAP)"]
    end

    subgraph BUILD["构建层"]
        F["cmake + ninja"]
        G["make"]
    end

    subgraph COMPILE["编译层"]
        H["clang / clang++"]
        I["lldb"]
    end

    A --> B
    A --> C
    A --> D
    B --> F
    F --> H
    G --> H
    H --> I
    E --> I
```

各组件职责与安装来源：

| 组件 | 作用 | macOS 来源 | Arch 来源 | 备注 |
| --- | --- | --- | --- | --- |
| `clang` / `clang++` | 编译器 | Xcode CLT 自带 | `clang` 包 | Apple clang 21，无需额外安装 |
| `clangd` | LSP 语言服务 | Xcode CLT 自带 | `clang` 包 | 提供补全/跳转/诊断 |
| `lldb` | 命令行调试器 | Xcode CLT 自带 | `lldb` 包 | macOS 原生调试器 |
| `make` | 传统构建 | Xcode CLT 自带 | `make` 包 | 系统自带 GNU Make 3.81 |
| `cmake` | 跨平台构建生成 | `brew` | `cmake` 包 | 推荐的主力构建工具 |
| `ninja` | 高性能构建后端 | `brew` | `ninja` 包 | 比 make 快，cmake 推荐生成器 |
| `clang-format` | 代码格式化 | `brew` | `clang` 包 | 统一代码风格 |
| `clang-tidy` | 静态分析 | mason | `clang-tidy` 包 | Homebrew 无独立 formula |
| `pkg-config` | 库依赖探测 | `brew` | `pkgconf` 包 | 第三方库编译必需 |
| `codelldb` | nvim 调试适配器 | mason | mason | DAP 调试用 |

## 2. 安装步骤

### 2.1 macOS (Apple Silicon)

Xcode Command Line Tools 通常已随 Homebrew 安装，若未安装先执行：

```bash
xcode-select --install
```

通过 Homebrew 安装缺失的构建工具：

```bash
brew install cmake ninja pkg-config clang-format
```

> **注意**：`clang-tidy` 在 macOS 上由系统 clang 工具链提供，命令行不直接暴露；
> Neovim 侧通过 mason 单独安装（见 3.1）。如需在命令行使用，可执行 `brew install llvm`
> 并将 `$(brew --prefix llvm)/bin` 加入 `PATH`。

验证安装：

```bash
clang --version          # Apple clang version 21.0.0
clangd --version
cmake --version
ninja --version
clang-format --version
```

### 2.2 Arch Linux

```bash
sudo pacman -S clang cmake ninja pkgconf lldb make
```

Arch 的 `clang` 包同时提供 `clang-tidy` 和 `clang-format`，无需额外安装。
`gcc` 用户可额外装 `sudo pacman -S gcc`。

### 2.3 Windows

推荐两种方式，二选一：

- **MSYS2 + MinGW-w64**（类 Unix 体验，推荐）：
  ```bash
  pacman -S mingw-w64-x86_64-toolchain mingw-w64-x86_64-cmake mingw-w64-x86_64-ninja
  ```
- **Visual Studio Build Tools**：安装 "使用 C++ 的桌面开发" 工作负载，自带 MSVC + CMake。

## 3. 编辑器集成（Neovim / LazyVim）

本仓库已完成的改动，可直接通过软链生效（见主 `readme.md`）：

| 文件 | 改动 |
| --- | --- |
| `nvim/lazyvim.json` | 启用 `lazyvim.plugins.extras.lang.clangd` |
| `nvim/lua/plugins/mason-tool-installer.lua` | 增加 `clangd` / `clang-format` / `clang-tidy` / `codelldb` |
| `nvim/lua/plugins/nvim-treesitter.lua` | 增加 `c` / `cpp` 语法解析 |
| `nvim/lua/plugins/confirm.lua` | 为 `c` / `cpp` 配置 `clang-format` |

### 3.1 启用 extra 后自动获得的能力

- **clangd LSP**：补全、跳转、诊断、inlay hints
- **头文件/源文件切换**：`<leader>ch`
- **clangd_extensions**：AST 查看、类型层级
- **codelldb DAP**：`<leader>d` 系列调试快捷键（F5 启动/继续）

mason 会在首次启动时自动安装 `clangd` / `clang-format` / `clang-tidy` / `codelldb`，
可用 `:Mason` 查看安装状态。若网络问题导致失败，执行 `:MasonUpdate` 重试。

### 3.2 compile_commands.json（关键）

clangd 要正确理解项目的 include 路径和宏定义，依赖编译数据库。CMake 方案自动生成：

```bash
cmake -S . -B build -DCMAKE_EXPORT_COMPILE_COMMANDS=ON -G Ninja
ln -s build/compile_commands.json compile_commands.json
```

非 CMake 项目可用 [Bear](https://github.com/rizsotto/Bear) 生成：

```bash
bear -- make
```

## 4. 编译与构建

### 4.1 单文件快速编译

```bash
clang++ -std=c++20 -Wall -Wextra -O2 main.cpp -o main
./main
```

### 4.2 CMake 项目（推荐）

使用本目录的 `CMakeLists.txt` 模板，生成构建目录并编译：

```bash
cmake -S . -B build -G Ninja
cmake --build build
./build/hello_cpp
```

### 4.3 Makefile 项目

```bash
make
make clean
```

## 5. 调试

### 5.1 命令行 lldb

```bash
clang++ -g -O0 main.cpp -o main
lldb ./main
```

常用 lldb 命令：

| 命令 | 作用 |
| --- | --- |
| `b main` | 在 main 打断点 |
| `run` / `r` | 运行 |
| `next` / `n` | 单步跳过 |
| `step` / `s` | 单步进入 |
| `frame variable` | 查看局部变量 |
| `continue` / `c` | 继续执行 |

### 5.2 Neovim DAP

clangd extra 已配置 codelldb，打开 C/C++ 文件后按 `F5` 即可启动调试，
首次会提示输入可执行文件路径。

## 6. 格式化与静态分析

### 6.1 格式化

本目录提供 `.clang-format` 模板（基于 Google 风格，4 空格缩进，120 列），
复制到项目根目录即可。Neovim 中执行 `:conform format` 或保存时自动格式化。

命令行：

```bash
clang-format -i main.cpp
clang-format --style=file --dry-run --Werror main.cpp   # CI 校验
```

### 6.2 静态分析

本目录提供 `.clang-tidy` 模板，启用常用检查集。命令行：

```bash
clang-tidy main.cpp -- -std=c++20
```

Neovim 中 clangd 启动参数已带 `--clang-tidy`，诊断会直接显示在代码行旁。

## 7. 常用检查清单

装完后逐项确认：

```bash
clang --version && clangd --version && cmake --version && ninja --version \
  && clang-format --version && pkg-config --version && lldb --version
```

Neovim 中打开一个 `.cpp` 文件，执行 `:LspInfo` 应看到 `clangd` 已附加。

## 8. 模板文件

| 文件 | 用途 |
| --- | --- |
| `.clang-format` | 代码格式化规则 |
| `.clang-tidy` | 静态分析规则 |
| `CMakeLists.txt` | 最小 CMake 项目模板 |
| `main.cpp` | 编码风格示例 |
