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
| `nvim/lua/plugins/mason-tool-installer.lua` | 增加 `clang-format` / `clang-tidy`（clangd/codelldb 由 extra 管，不重复声明） |
| `nvim/lua/plugins/mason-dedup.lua` | 对 `ensure_installed` 去重，解决 rust/clangd extra 重复声明 codelldb |
| `nvim/lua/plugins/clangd-fix.lua` | 修复 clangd 不启动（mason 无 clangd 包导致 automatic_enable 失效） |
| `nvim/lua/plugins/nvim-treesitter.lua` | 增加 `c` / `cpp` 语法解析 |
| `nvim/lua/plugins/confirm.lua` | 为 `c` / `cpp` 配置 `clang-format` |
| `nvim/lua/config/run.lua` | 新增 `run_c()` / `run_cpp()` |
| `nvim/lua/config/keymaps.lua` | 新增 `<leader>rc` / `<leader>rC` 快捷键 |
| `.zshrc` | 将 mason bin 加入 PATH，避免 tree-sitter-cli 检测失败引发重装 |

### 3.1 启用 extra 后自动获得的能力

- **clangd LSP**：补全、跳转、诊断、inlay hints
- **头文件/源文件切换**：`<leader>ch`
- **clangd_extensions**：AST 查看、类型层级
- **codelldb DAP**：`<leader>d` 系列调试快捷键（F5 启动/继续）

mason 会在首次启动时自动安装 `clangd` / `clang-format` / `clang-tidy` / `codelldb`，
可用 `:Mason` 查看安装状态。若网络问题导致失败，执行 `:MasonUpdate` 重试。

### 3.2 输入函数自动插入头文件

**结论**：Apple clangd 21 做不到——实测写 `fork()` 时补全列表里没有 `fork`
（未 include `<unistd.h>`），code action 里也没有"插入头文件"，
加 `--header-insertion=iwyu` 和 `compile_flags.txt` 均无效。这是 Apple clangd 的限制。

**替代方案：CLion（JetBrains）原生支持**，详见第 10 章。

> 注：`fork` / `getpid` / `sleep` 等 POSIX 函数不在 C 标准库里，
> 必须 include `<unistd.h>` 且不能用纯 MSVC 编译（Windows 需 MSYS2/MinGW）。

### 3.3 compile_commands.json（关键）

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

## 8. 常见问题

### 8.0 写 C/C++ 没有任何补全/报错提示（clangd 不启动）

**现象**：打开 `.c` / `.cpp` 文件，`:LspInfo` 里没有 clangd，写代码无补全、无诊断。

**成因**：本机使用系统自带的 `/usr/bin/clangd`（Apple clang 21），mason 中没有
clangd 包。LazyVim 的 lsp 配置逻辑是：

```lua
local use_mason = sopts.mason ~= false and vim.tbl_contains(mason_all, server)
if not use_mason then
  vim.lsp.enable(server)
end
```

clangd 在 `mason_all` 里 → `use_mason = true` → LazyVim 不调用 `vim.lsp.enable`，
而是交给 `mason-lspconfig` 的 `automatic_enable`。后者检测不到 mason 里的 clangd 包，
就不会启用 server → LSP 永远不启动。

**修复**：本仓库 `nvim/lua/plugins/clangd-fix.lua` 显式设置 `mason = false`，
强制走 `vim.lsp.enable("clangd")` 路径，直接用系统 clangd。

**验证**：

```bash
# headless 检查 client 是否附加
nvim --headless /tmp/test.c -u ~/.config/nvim/init.lua \
  -c 'lua vim.defer_fn(function() print(#vim.lsp.get_clients({bufnr=0})) vim.cmd("qa!") end, 12000)'
# 输出 1 即成功

# 交互式：打开 .c 文件执行
:LspInfo
```

> 注：`:Mason` 界面里 clangd 显示"未安装"属正常——用的是系统 clangd，不影响使用。

### 8.1 `Package is already installing.`（mason 并发安装冲突）

**现象**：启动 Neovim 报 `Failed to run config for mason.nvim`，栈中可见
`mason-core/package/init.lua:124 install` 与 `lazyvim/plugins/lsp/init.lua:312 refresh`。

**成因**：该报错是 mason 在包"正在安装"时被再次调用 `install()`。常见两个触发源：

1. **重复声明**（配置层面）：LazyVim 有两套 mason 安装机制，同一包被声明两次会并发安装：
   - `mason-lspconfig.ensure_installed` —— clangd extra 自动把 `clangd` 加入此列表
   - `mason.nvim.ensure_installed` —— clangd extra 的 DAP 部分把 `codelldb` 加入此列表
   - `mason-tool-installer.nvim` —— 本仓库用于管理命令行工具（如 `clang-format` / `clang-tidy`）

   避坑：`clangd` / `codelldb` 由 clangd extra 自动安装，**不要**再写进
   `mason-tool-installer.lua`；后者只放 extra 不覆盖的工具。

2. **extra 重复声明同一包**（本次实际根因）：`rust` extra 与 `clangd` extra 都会把
   `codelldb` 追加进 `mason.nvim.ensure_installed`，最终列表出现两个 `codelldb`；
   lsp refresh 遍历时连续 `install()` 两次，必然冲突。

   避坑：本仓库新增 `nvim/lua/plugins/mason-dedup.lua`，在配置合并后对
   `ensure_installed` 去重，从根上消除重复安装。

3. **mason bin 不在 PATH**（时序层面）：LazyVim 启动 treesitter 时若
   `vim.fn.executable("tree-sitter")` 检测失败，会用 mason 装 `tree-sitter-cli`；
   安装成功事件触发 lsp config refresh，对仍在安装的包再次 `install()`，引发重入。

   避坑：在 shell 配置中把 mason bin 永久加入 PATH（本仓库 `.zshrc` 已配置）：

   ```bash
   export PATH="$HOME/.local/share/nvim/mason/bin:$PATH"
   ```

   这样 `tree-sitter` 从一开始就能被检测到，彻底绕开自动安装路径。

快速定位重复声明：

```bash
nvim --headless -c 'lua print(vim.inspect(LazyVim.opts("mason.nvim").ensure_installed))' -c 'qa!'
```

输出中若同一包名出现多次，即为该问题。

**清理残留**（报错后必做）：

```bash
MASON="$HOME/.local/share/nvim/mason"
# 检查残留锁与临时目录
ls -la "$MASON/staging"

# 移走残留（先备份再删，避免误伤正在进行的安装）
mkdir -p /tmp/mason-staging-backup
mv "$MASON/staging"/* /tmp/mason-staging-backup/ 2>/dev/null

# 若有孤儿下载进程，强制结束
pgrep -fl 'mason.*staging/(clangd|codelldb)'

# 若某个包反复重装：检查是否存在「空包目录 + 坏符号链接」
ls -ld "$MASON/packages/codelldb" "$MASON/bin/codelldb"
# 空目录 + 断链时手动清掉，让 mason 重新完整安装
rm -rf "$MASON/packages/codelldb"
rm -f "$MASON/bin/codelldb"
```

确认无正在运行的 nvim 后再清理，清理完成重启 Neovim 即可重新触发安装。

> 提醒：不要在 mason 安装未完成时用 headless nvim 快速退出，
> 中断会留下坏掉的包状态，反而引发后续反复重装。

## 9. 模板文件

| 文件 | 用途 |
| --- | --- |
| `.clang-format` | 代码格式化规则 |
| `.clang-tidy` | 静态分析规则 |
| `CMakeLists.txt` | 最小 CMake 项目模板 |
| `main.cpp` | 编码风格示例 |

## 10. CLion：自动插入 include 头文件

CLion 原生支持 auto-import，能实现"写 `fork()` 自动加 `#include <unistd.h>`"，
这是它相对 Apple clangd 的优势。

### 10.1 两种方式

**方式 A — Alt+Enter 手动导入**（默认开启）：

1. 写出未导入的符号，如 `fork();`
2. 光标放在符号上按 `Alt+Enter`（macOS 用 `Option+Enter`）
3. CLion 自动加上 `#include <unistd.h>`
4. 若有多个候选头文件，会弹出列表让你选

**方式 B — 补全时自动插入**（需开启）：

`Settings | Editor | General | Code Completion` →
导入项下拉框选 **Insert import on completion / Add include directive**，
之后从补全列表选中 `fork` 时会直接带上 `#include`，无需再按 Alt+Enter。

补充：`Ctrl+Alt+Space`（macOS `Ctrl+Option+Space`）可强制显示未导入符号的补全。

### 10.2 相关设置

| 设置项 | 位置 | 作用 |
| --- | --- | --- |
| Auto-import 弹窗开关 | `Settings | Languages & Frameworks | C/C++ | General` | 关闭后改为悬停 quick-fix 提示 |
| 补全时自动导入 | `Settings | Editor | General | Code Completion` | 选符号时自动加 include |
| 尖括号 vs 引号 | `Settings | Editor | Code Style | C++ | Syntax Style` | 生成 include 用 `<>` 还是 `""` |
| include 排序 | 同上 | 高亮违反排序规则的 include |

官方参考：<https://www.jetbrains.com/help/clion/creating-imports.html>
