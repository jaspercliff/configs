# Neovim Java 开发环境说明

本文记录当前 `~/.config/nvim` 中 Java / Spring Boot 开发环境的组成、快捷键、工作流、设计决策和排错方式。
适用：macOS、Neovim 0.12.6、LazyVim 8、JDK 21（mise 管理）。

## 1. 总览

```mermaid
flowchart TB
    subgraph Runtime[运行时]
        MISE[mise / liberica-21]
        MASON[Mason 工具目录]
    end

    subgraph Editor[Neovim / LazyVim]
        JDTLS[nvim-jdtls + jdtls 1.61.0]
        GRADLELS[gradle_ls]
        SPRINGLS[spring_ls 可选]
        BLINK[blink.cmp]
        CONFORM[conform.nvim]
        JADAPTER[nvim-dap + java-debug-adapter]
        DAPVIEW[nvim-dap-view]
        HELPER[java-helper.nvim]
    end

    subgraph Project[项目侧]
        BUILD[build.gradle.kts / pom.xml]
        META[spring-configuration-metadata.json]
        XML[Mapper XML]
    end

    MISE --> JDTLS
    MISE --> JADAPTER
    MASON --> JDTLS
    MASON --> JADAPTER
    MASON --> GRADLELS
    MASON --> CONFORM

    BUILD --> JDTLS
    BUILD --> GRADLELS
    META --> HELPER --> BLINK
    XML --> HELPER
    JDTLS --> JADAPTER --> DAPVIEW
    JDTLS --> CONFORM
    SPRINGLS -. 需 SPRING_LS_JAR .-> JDTLS
```

核心事实：

- **Java LSP**：`jdtls` 由 `nvim-jdtls` 管理，避免与 `nvim-lspconfig` 双重启动。
- **补全**：只有 `blink.cmp`，没有 `nvim-cmp`；Spring 配置补全和 Gradle Version Catalog 补全都注册到 blink。
- **调试**：`jdtls` 生成 launch 配置，`java-debug-adapter` 提供 DAP，支持方法体 HotSwap。
- **测试**：统一走 `jdtls` + `java-test`，不再使用 neotest-java。
- **格式化**：`conform.nvim` + `google-java-format`，保存时自动格式化（LazyVim 默认 `vim.g.autoformat = true`）。

## 2. 版本与工具链

| 组件 | 版本 / 路径 | 说明 |
| --- | --- | --- |
| Neovim | 0.12.6 | 使用 `vim.lsp.config` / `vim.lsp.enable` |
| JDK | liberica-21（mise） | `mise ls java` 可确认；`JAVA_HOME` 通常为空，运行时从 `java` 反推 |
| jdtls | 1.61.0 | `~/.local/share/nvim/mason/bin/jdtls` 软链；1.63 备份为 `jdtls.mason-1.63.bak` |
| Lombok | `$MASON/share/jdtls/lombok.jar` | LazyVim Java extra 以 `-javaagent` 注入 |
| java-debug-adapter | Mason | DAP 与 HotSwap |
| java-test | Mason | `<leader>tt/tr/tT` 测试 |
| google-java-format | Mason | `--aosp --max-line-length=120` |
| lemminx | Mason | XML LSP，`noGrammar = "ignore"` |
| gradle-language-server | Mason | `gradle_ls`，Gradle / Kotlin DSL |
| Spring Boot LS | 可选 | Mason 无此包，需 `SPRING_LS_JAR` 显式启用 |

> jdtls 固定 1.61.0 是因为 1.62+ 打包的 Eclipse 平台实际要求 Java 25。若后续切到 JDK 25，可恢复 1.63 软链。

## 3. 文件索引

### Neovim 配置

| 文件 | 作用 |
| --- | --- |
| `init.lua` | 启动入口；加载 `config.jdt-lsp-fix`、LazyVim、可选 Spring LS |
| `lua/config/jdt-lsp-fix.lua` | 修复跳转 jar 内 `jdt://` class 时光标越界报错 |
| `lua/config/spring-ls.lua` | 可选 Spring Boot Language Server 接入 |
| `lua/config/options.lua` | `updatetime=1000`；把 `*.gradle.kts` 映射为 `gradle` filetype |
| `lua/config/run.lua` | 单文件运行、bootRun debug 交互选择、javap 等 |
| `lua/config/keymaps.lua` | Java 语义重构、DAP、bytecode 等快捷键 |
| `lua/plugins/java/init.lua` | **必须显式 require 子模块**：lazy.nvim 不会递归导入 `plugins/java/` 下的文件 |
| `lua/plugins/java/nvim-jdtls.lua` | jdtls settings：Gradle 自动刷新、源码下载、inlay hints、CodeLens、保存整理 import |
| `lua/plugins/java/nvim-lspconfig.lua` | 阻止 lspconfig 重复启动 jdtls；配置 `gradle_ls` |
| `lua/plugins/java/nvim-dap.lua` | 远程 attach 5005 配置 |
| `lua/plugins/jdtls-dap.lua` | 轻量 main-class 扫描、Gradle classpath 映射、同步编译、JAVA_HOME 推导 |
| `lua/plugins/java/nvim-dap-view.lua` | DAP UI；`<leader>dC` 清空控制台 |
| `lua/plugins/java/java-helper.lua` | `java-helper.nvim` 命令、快捷键与 lazy 加载 |
| `lua/plugins/confirm.lua` | conform：java/xml/json/c/cpp 格式化器 |
| `lua/plugins/mason-tool-installer.lua` | Maven/Gradle/XML/DAP 工具安装清单 |
| `lua/plugins/nvim-lsp.lua` | 全局 LSP 跳转键、lemminx、emmet、cssls 等 |

### java-helper.nvim（local plugin）

路径：`~/code/lua/java-helper.nvim`

| 文件 | 作用 |
| --- | --- |
| `lua/java-helper/spring_cmp.lua` | nvim-cmp 风格 source；同时导出前缀解析与去重工具 |
| `lua/java-helper/spring_cmp_blink.lua` | blink.cmp provider，复用上面的前缀与元数据 |
| `lua/java-helper/spring_config.lua` | 从 Maven/Gradle 依赖读取配置元数据；自动注册 blink / nvim-cmp 补全源；未知属性诊断 |
| `lua/java-helper/gradle_catalog_blink.lua` | `libs.*` Version Catalog 补全 |
| `lua/java-helper/actions/go_to_mapper.lua` | Mapper ↔ XML 跳转、hover；带 XML 路径 10 秒缓存 |
| `lua/java-helper/init.lua` | 命令注册、自动 hover、配置入口 |

## 4. 快捷键

### Java 语义与导航

| 按键 | 功能 |
| --- | --- |
| `<S-F6>` / `<leader>cR` | 重命名类 / 包并同步引用 |
| `<F6>` / `<leader>cM` | 移动类到包，改 package 与引用 |
| `<leader>cxv` / `<leader>cxc` | 抽取变量 / 常量（jdtls） |
| `<leader>cxm` | 可视模式抽取方法（jdtls） |
| `<leader>cgs` / `<leader>cgS` | 跳转父类实现 / 测试主体 |
| `<leader>co` | 整理 import |
| `<leader>jt` | 源文件 ↔ 测试类 |
| `<leader>jm` | Java Mapper ↔ XML 双向跳转 |
| `<leader>jh` | 悬浮显示当前方法的 Mapper SQL |
| `<leader>jb` | 字节码（JdtBytecode） |
| `<leader>jv` | `javap -v -p` |
| `<leader>7` | Aerial 代码结构 |

### 调试与 HotSwap

| 按键 | 功能 |
| --- | --- |
| `<leader>dc` | 启动调试；Java 文件会先为当前类生成 launch 配置 |
| `<leader>da` | attach 到本地 5005（JDWP） |
| `<leader>dr` | 输入 Gradle task（默认 `:模块:bootRun`）并以 `--debug-jvm` 启动 |
| `<leader>dH` | 手动触发 `JdtUpdateHotcode` |
| `<leader>dt` | 终止调试 |
| `<leader>5` | DAP View 开关 |
| `<leader>db/o/i/x` | 断点 / step over / step into / step out |
| `<leader>dC` | 在 dap-view-term buffer 中清空控制台（不与 `<leader>dc` 冲突） |

### 测试

| 按键 | 功能 |
| --- | --- |
| `<leader>tt` | 运行当前测试类 |
| `<leader>tr` | 运行光标最近测试方法 |
| `<leader>tT` | 选择测试运行 |

> 这些是 LazyVim Java extra 注册的 `jdtls.dap` 测试键位，Java buffer 内生效。

### java-helper

| 按键 | 功能 |
| --- | --- |
| `<leader>jp` | 粘贴剪贴板代码并创建 Java 类 |
| `<leader>jy` | properties ↔ YAML 互转 |
| `<leader>jg` | Maven 依赖转 Gradle Version Catalog |
| `<leader>jr` | 复制当前类 `[code]` 远程引用 |
| `<leader>js` | 打开 JVM 规范文档 |
| `<leader>jd` | 为光标方法生成 JavaDoc |
| 可视模式 `<leader>l` | 合并 Preparing/Parameters 日志为可执行 SQL |

### 运行与格式化

| 按键 | 功能 |
| --- | --- |
| `<leader>rj` | 单文件 Java 运行（`java [注释中的 JVM 参数] 文件`） |
| `<leader>cf` | 手动格式化当前 buffer / 选区 |
| `<leader>cF` | 格式化注入语言（embedded） |
| `<leader>uf` | 切换自动格式化 |
| `<leader>ft` | TodoTelescope |

## 5. 常用工作流

### 5.1 Spring Boot 配置补全

1. 打开 `application.yml` / `application.properties`。
2. `java-helper` 在 `setup()` 时自动向 blink 注册 `java_helper_spring_config` provider。
3. 从项目依赖 jar 中提取 `spring-configuration-metadata.json`，缓存到 `build/` 或 `target/` 下的 `java-helper-spring-metadata.json`。
4. 输入前缀（例如 `spring.datasource.u`）即可获得属性补全；未知属性会触发诊断。

注意：补全源只有在元数据加载完成后可用（`spring_config.is_ready()`），首次打开会异步扫描 classpath。

### 5.2 调试当前类

1. 打开含 `main` 方法的 Java 文件。
2. `<leader>dc`。
3. `jdtls-dap.lua` 只解析当前类 classpath，不遍历整个 workspace；必要时先执行 `gradlew classes`，再把 jdtls 的 `bin` 输出替换为各模块 `build/classes/java/*` 产物。
4. DAP UI 用 `<leader>5` 打开。

设计目的：避免 `org.eclipse.buildship.core.classpathprovider` 报错刷屏，同时避免依赖 `bin` 输出缺类。

### 5.3 HotSwap（标准 JVM）

1. `<leader>dr`，输入 `:<模块>:bootRun`（默认值来自当前文件所在 Gradle 模块）。
2. 应用以 `--debug-jvm` 在 5005 挂起。
3. `<leader>da` attach。
4. 修改方法体并保存，`java-debug-adapter` 自动 `redefineClasses`；未生效时 `<leader>dH`。

限制：只能改方法体；新增字段、方法、类需要重启，或使用 JRebel / HotswapAgent。

### 5.4 Gradle Kotlin DSL

`build.gradle.kts` 会被识别为 `gradle` filetype，并启动 `gradle_ls`：

- root markers：`settings.gradle.kts`、`settings.gradle`、`build.gradle.kts`、`build.gradle`
- 不会误挂到普通 `.kt` 源码（它们仍是 `kotlin` filetype）

### 5.5 测试

统一使用 jdtls 测试体系：`<leader>tt` / `<leader>tr` / `<leader>tT`。不需要 neotest 面板。

## 6. 设计决策与已知约束

1. **jdtls 由 nvim-jdtls 单独管理**  
   `nvim-lspconfig` 里 `setup.jdtls = function() return true end`，防止重复 LSP。

2. **插件子模块必须显式 require**  
   lazy.nvim 的 `import = "plugins"` 只递归一层：会加载 `plugins/*.lua` 和带 `init.lua` 的一级目录，但不会自动加载 `plugins/java/nvim-jdtls.lua`。因此 `plugins/java/init.lua` 中的 `require` 是必需的；新增该目录下的 spec 文件也要在那里补一行。

3. **只保留 blink.cmp**  
   已删除 `plugins/java/nvim-cmp.lua`。Spring 与 Gradle catalog 的 nvim-cmp source 现在由 java-helper 在 blink 下自动注册；若将来装回 nvim-cmp，也会同时注册到 nvim-cmp。

4. **Spring Boot Language Server 是 opt-in**  
   Mason registry 没有 `spring-language-server` 包；官方只通过 Spring Tools VSIX 分发 jar，且非 VS Code 客户端集成仍是实验性的。设置：
   ```sh
   export SPRING_LS_JAR=/path/to/spring-boot-language-server.jar
   ```
   后才会注册 `spring_ls`。默认不启用，避免与 jdtls 冲突或启动失败。

5. **neotest-java 已移除**  
   它没有接入 keymap，且 LazyVim Java extra 已提供 jdtls 测试入口。保留两套体系只会造成配置漂移。

6. **JAVA_HOME 不再硬编码**  
   `jdtls-dap.lua` 先读 `JAVA_HOME`，否则从 `vim.fn.exepath("java")` 反推 JDK Home，兼容 mise 切换版本。

7. **bootRun task 不再写死**  
   `<leader>dr` 会提示输入 task，默认值按当前文件向上查找 Gradle 模块推导。

8. **Mapper hover 性能**  
   `CursorHold` 只在行号变化时触发；XML 文件路径缓存 10 秒，避免每次悬停都 `rg` 全项目。

## 7. 排错

| 现象 | 处理 |
| --- | --- |
| 跳转 jar 内 class 报 `Invalid cursor line` | 已由 `config/jdt-lsp-fix.lua` 修复；确认它在 `init.lua` 顶部被 require |
| classpath provider 报错刷屏 | `opts.dap_main = false` 与轻量 `setup_dap_main_class_configs` 已处理；调试走 `<leader>dc` |
| Spring 配置补全不出现 | 确认在 Maven/Gradle 项目根目录打开；看是否有「已加载 N 个 Spring Boot 配置属性」通知；删除 `build/java-helper-spring-metadata.json` 后重开可强制重建 |
| `gradle_ls` 不启动 | 确认文件是 `build.gradle.kts` / `*.gradle`，并运行 `Lazy load nvim-lspconfig` 后检查 `vim.lsp.config.gradle_ls` |
| XML 格式化失败 | 检查 `~/.local/share/nvim/xml-formatter/node_modules/@xml-tools/parser/lib/api.js` 是否存在；必要时在该目录 `npm i @xml-tools/parser` |
| DAP attach 5005 无响应 | 确认应用以 `--debug-jvm` 启动且端口未被占用 |
| jdtls 启动失败 | 检查 `~/.local/share/nvim/mason/bin/jdtls` 是否仍指向 `jdtls-1.61.0`；JDK 21 下不要直接用 1.63 |

常用检查命令：

```vim
:Lazy
:Mason
:checkhealth lsp
:ConformInfo
<leader>cl    " LSP 配置面板（Snacks picker）
```

## 8. 维护清单

- 新增 `lua/plugins/java/*.lua` 后，在 `lua/plugins/java/init.lua` 补 `require`。
- 升级 JDK 到 25 后，可恢复 `jdtls.mason-1.63.bak` 软链并重新验证 DAP。
- 清理 jdtls 缓存：`~/.cache/nvim/jdtls/<project>/{config,workspace}`。
- 清理 Spring 元数据缓存：项目 `build/` 或 `target/` 下的 `java-helper-spring-metadata.json`。
- 格式化配置集中在 `lua/plugins/confirm.lua`；不要直接设置 conform 的 `format_on_save`（LazyVim 会告警并移除）。

## 9. 本次修改记录

- 修复 Spring Boot 配置补全：新增 `spring_cmp_blink.lua`，`spring_config.lua` 自动注册 blink/nvim-cmp provider；删除失效的 `nvim-cmp.lua`。
- `gradle_ls` 接入：`*.gradle.kts` → `gradle` filetype，补齐 root markers 与 wrapper 设置。
- 新增可选 `config/spring-ls.lua`（`SPRING_LS_JAR`）。
- `java/init.lua` 显式引入 `nvim-jdtls.lua`；移除 `jdtls-dap.lua` 中重复的 `dap_main=false`。
- `java-helper` 快捷键改为规范 key spec：修复 `<leader>jp` 覆盖，新增 `<leader>jy/jg/jr`，命令全部纳入 lazy `cmd`。
- `<leader>dC` 替代 `<leader>dc` 作为 DAP 控制台清屏键。
- 移除硬编码 JDK 路径和硬编码 bootRun task。
- 移除 neotest-java；Mapper hover 加行号去重和文件路径缓存。
