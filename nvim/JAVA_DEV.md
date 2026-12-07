# Neovim Java / Spring Boot 开发环境说明

本文记录 `~/.config/nvim` 中 Java / Spring Boot 开发环境的组成、快捷键、工作流与排错。
适用：macOS、Neovim 0.12.x、LazyVim 8、JDK 21（mise 管理的 liberica-21）。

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
        CONFORM[conform.nvim + google-java-format]
        JADAPTER[nvim-dap + java-debug-adapter + java-test]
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
    SPRINGLS -. 需 SPRING_LS_JAR .-> JDTLS
```

核心事实：

- **Java LSP**：`jdtls` 由 `nvim-jdtls` 管理，`nvim-lspconfig` 中 `setup.jdtls` 返回 `true` 阻止重复启动。
- **补全**：只有 `blink.cmp`；Spring 配置与 Gradle Version Catalog 补全由 `java-helper` 注册。
- **调试**：`<leader>dc` 只解析当前文件的 main 类（不做全量扫描），`java-debug-adapter` 提供 DAP，支持方法体 HotSwap。
- **测试**：统一走 `jdtls` + `java-test`（`<leader>tt/tr/tT`），不使用 neotest-java。
- **格式化**：`conform.nvim` + `google-java-format`（`--aosp --max-line-length=120`）。

## 2. 版本与工具链

| 组件 | 版本 / 路径 | 说明 |
| --- | --- | --- |
| Neovim | 0.12.x | 使用 `vim.lsp.config` |
| JDK | liberica-21（mise） | `JAVA_HOME` 由 `mise activate zsh` 导出，指向 mise installs；非交互 shell 不会加载 |
| jdtls | 1.61.0 | `~/.local/share/nvim/mason/bin/jdtls` 软链；1.63 备份为 `jdtls.mason-1.63.bak` |
| Lombok | `$MASON/share/jdtls/lombok.jar` | LazyVim Java extra 以 `-javaagent` 注入 |
| java-debug-adapter | Mason | DAP 与 HotSwap |
| java-test | Mason | `<leader>tt/tr/tT` 测试 |
| google-java-format | Mason | 格式化 |
| gradle-language-server | Mason | `gradle_ls`，用 `gradle-server` 脚本启动（修复无 Main-Class） |
| Spring Boot LS | 可选 | Mason 无此包，需 `SPRING_LS_JAR` 显式启用 |

> jdtls 固定 1.61.0 是因为 1.62+ 打包的 Eclipse 平台实际要求 Java 25。切到 JDK 25 后可恢复 1.63 软链。

## 3. 文件索引

| 文件 | 作用 |
| --- | --- |
| `init.lua` | 入口；加载 `config.jdt-lsp-fix`、LazyVim、可选 `config.spring-ls`、snippets |
| `lua/config/jdt-lsp-fix.lua` | 修复跳转 jar 内 `jdt://` class 时光标越界 |
| `lua/config/spring-ls.lua` | 可选 Spring Boot Language Server（`SPRING_LS_JAR` 启用） |
| `lua/config/options.lua` | `updatetime=1000`；把 `*.gradle.kts` 映射为 `gradle` filetype；为该自定义 filetype 补 `commentstring=// %s` |
| `lua/config/run.lua` | 单文件运行、bootRun debug、javap 等 |
| `lua/config/keymaps.lua` | Java 重构、DAP、bytecode 快捷键 |
| `lua/config/java.lua` | `<leader>dc` 的按需 main-class 解析 + 启动 |
| `lua/plugins/java/init.lua` | 聚合加载 `plugins/java/` 下各模块（必须逐个 require） |
| `lua/plugins/java/nvim-jdtls.lua` | jdtls settings：Gradle wrapper、源码下载、inlay hints、CodeLens、整理 import 等 |
| `lua/plugins/java/nvim-lspconfig.lua` | 阻止 jdtls 重复启动；`gradle_ls`（含修复后的 cmd） |
| `lua/plugins/java/nvim-dap.lua` | Java attach 5005 配置 |
| `lua/plugins/java/nvim-dap-view.lua` | DAP UI；`<leader>dC` 清空控制台 |
| `lua/plugins/java/nvim-treesitter.lua` | java/javadoc/comment parser |
| `lua/plugins/java/java-helper.lua` | java-helper.nvim 命令、快捷键、lazy 加载 |
| `lua/plugins/confirm.lua` | conform：java/xml/json/c/cpp 格式化器 |
| `lua/plugins/mason-tool-installer.lua` | DAP/格式化等工具安装清单 |

### java-helper.nvim（local plugin）

路径：`~/code/lua/java-helper.nvim`，由 `lua/plugins/java/java-helper.lua` 加载；Spring 配置补全、`libs.*` Version Catalog 补全、Mapper↔XML 跳转、SQL 日志解析等。

## 4. 快捷键

### Java 语义与导航

| 按键 | 功能 |
| --- | --- |
| `<S-F6>` / `<leader>cR` | 重命名类 / 包并同步引用 |
| `<F6>` / `<leader>cM` | 移动类到包，改 package 与引用 |
| `<leader>cxv` / `<leader>cxc` | 抽取变量 / 常量（jdtls，LazyVim extra） |
| `<leader>cxm` | 可视模式抽取方法（jdtls，LazyVim extra） |
| `<leader>cgs` / `<leader>cgS` | 跳转父类实现 / 测试主体 |
| `<leader>co` | 整理 import |
| `<leader>jt` | 源文件 ↔ 测试类（java-helper） |
| `<leader>jm` | Java Mapper ↔ XML 双向跳转 |
| `<leader>jh` | 悬浮显示当前方法 Mapper SQL |
| `<leader>jb` | 字节码（`JdtBytecode`） |
| `<leader>jv` | `javap -v -p` |
| `<leader>7` | Aerial 代码结构 |

### 调试与 HotSwap

| 按键 | 功能 |
| --- | --- |
| `<leader>dc` | 启动调试；Java 文件解析当前 main 类并启动 |
| `<leader>da` | attach 本地 5005（JDWP） |
| `<leader>dr` | 输入 Gradle task（默认 `:模块:bootRun`）以 `--debug-jvm` 启动 |
| `<leader>dH` | 手动触发 `JdtUpdateHotcode` |
| `<leader>dt` | 终止调试 |
| `<leader>5` | DAP View 开关 |
| `<leader>db/o/i/x` | 断点 / step over / step into / step out |
| `<leader>dC` | 清空 DAP 控制台 |

### 测试

| 按键 | 功能 |
| --- | --- |
| `<leader>tt` | 运行当前测试类 |
| `<leader>tr` | 运行光标最近测试方法 |
| `<leader>tT` | 选择测试运行 |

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
| `<leader>cf` / `<leader>cF` | 格式化当前 buffer / 选区 / 注入语言 |
| `<leader>uf` | 切换自动格式化 |

## 5. 常用工作流

### 5.1 调试当前类

1. 打开含 `main` 方法的 Java 文件。
2. `<leader>dc`。
3. `config/java.lua` 按当前文件的 `package` 声明拼出全限定类名，**精确匹配** jdtls 返回的 main 类；不遍历整个 workspace，也不按文件名猜。
4. DAP UI 用 `<leader>5` 打开。
5. 只有「当前 main 类与 cglib 有关」且 classpath 里确有 cglib jar 时，才给 launch 配置附加 `--add-opens=java.base/java.lang=ALL-UNNAMED`；同一 Gradle 子项目里的其它 demo 不会被误加。

> **首次会慢**：jdtls 冷启动要导入 98 个 Gradle 子项目、索引 1344 个源文件，`<leader>dc` 的 `resolveMainClass` 必须等导入完成才响应；超过 2 秒会弹出「jdtls 仍在导入项目」提示，不是按键失灵。提示“未找到 main 类”时**先等导入完成**（看 `:LspInfo`），不要立刻 `:JdtWipeDataAndRestart` —— 清掉 1.1G workspace 缓存会让下次又变成「第一次」。

> **同名 main 类**：`cs/design-patterns` 里有 3 个 `MainDemo`（`dynamic/cglib`、`dynamic/jdk`、`staticDemo`）。早期按文件名 `%.MainDemo$` 匹配会永远选中同一个，再叠加 `dap.run` 对同名 session 的 `restart`，表现就是「跑完 cglib 后跑其它 demo 还是 cglib 那个」。现已改为 FQN 精确匹配（歧义时直接提示、不乱选），且 launch 配置的 `name` 带 FQN，不会与旧 session 重名。

> **Gradle 的 `jvmArgs` 不会作用到 `<leader>dc`**：调试会话是 java-debug-adapter 按 `vscode.java.resolveClasspath` 的结果**直接拉起 JVM**，完全不走 Gradle 的 `JavaExec` task 图。所以 `build.gradle.kts` 里的 `tasks.withType<JavaExec> { jvmArgs(...) }` 只对 `./gradlew runXxx` 生效；IDE 直启只能由 DAP launch 配置的 `vmArgs` 控制（或 VS Code 侧的 `java.debug.settings.vmArgs`）。

### 5.2 HotSwap（标准 JVM）

1. `<leader>dr`，输入 `:<模块>:bootRun`。
2. 应用以 `--debug-jvm` 在 5005 挂起。
3. `<leader>da` attach。
4. 改方法体并保存，`java-debug-adapter` 自动 `redefineClasses`；未生效用 `<leader>dH`。

### 5.3 Gradle Kotlin DSL

`build.gradle.kts` 被识别为 `gradle` filetype 并启动 `gradle_ls`（`settings.gradle.kts`/`build.gradle.kts` 等为 root marker）。`gradle_ls` 使用项目 wrapper。

### 5.4 Spring Boot 配置补全

`java-helper` 在 setup 时向 blink 注册 `java_helper_spring_config` provider，从依赖 jar 提取 `spring-configuration-metadata.json` 后即可补全 `spring.*` 属性。

## 6. 设计决策

1. **jdtls 单独管理**：`nvim-lspconfig` 的 `setup.jdtls` 返回 `true`，避免重复 LSP。
2. **子模块必须显式 require**：`plugins/java/init.lua` 逐个 require，lazy.nvim 不会递归导入子目录。
3. **`<leader>dc` 不扫全量 main class**：只解析当前文件，避免 buildship `classpathprovider` 报错刷屏。
4. **gradle_ls 固定用 `gradle-server` 脚本**：Mason 默认的 `java -jar` 指向无 Main-Class 的 jar，会秒退。
5. **Gradle 用项目 wrapper**：`java.import.gradle.wrapper.enabled = true`。
6. **Spring Boot LS 是 opt-in**：设 `SPRING_LS_JAR` 才注册 `spring_ls`，默认不启用。
7. **首次导入加速**：关闭三处 `downloadSources`（导入期下载源码的 `DownloadSourcesJob` 会阻塞 workspace 命令）、开启 `java.import.gradle.offline.enabled` 跳过 wrapper checksum / 远程依赖校验，并保留 `dap_main = false` 避免全量 main-class 扫描。代价：跳进依赖 jar 只看到反编译结果；新增依赖若报「offline 无法解析」，临时关掉 offline 或开代理；代理恢复后三处 `downloadSources` 可改回 `true`。

## 7. 排错

| 现象 | 处理 |
| --- | --- |
| 跳转 jar 内 class 报 `Invalid cursor line` | 由 `config/jdt-lsp-fix.lua` 修复 |
| `<leader>dc` 提示“找不到 main 类” | **先等** jdtls 完成 Gradle 导入（`:LspInfo`）；确认导入确实失败后才用 `:JdtWipeDataAndRestart`，别反复清缓存 |
| 第一次 `<leader>dc` 很久没反应 | jdtls 首次导入 98 个子项目 + 全量索引，日志 `Workspace initialized in 11254ms` 属正常；已关 `downloadSources`、开 gradle offline、加 2 秒等待提示。第二次起走热缓存会明显快 |
| `gradle_ls` 秒退（exit 1） | 确认 `gradle-server` 可执行：`~/.local/share/nvim/mason/packages/gradle-language-server/extension/lib/gradle-server` |
| jdtls 版本不对 | 检查 `~/.local/share/nvim/mason/bin/jdtls` 指向 jdtls-1.61.0 |
| Spring 配置补全不出现 | 在项目根打开；删除 `build/java-helper-spring-metadata.json` 强制重建 |
| DAP attach 5005 无响应 | 确认应用以 `--debug-jvm` 启动 |
| `<leader>dc` 跑的不是当前打开的类（一直跑上一次那个） | 同名 main 类已由 FQN 精确匹配解决；**重启 nvim** 加载新 Lua；仍不对先 `<leader>dt` 结束旧 session，再 `:JdtWipeDataAndRestart` |
| CGLIB 报 `InaccessibleObjectException: module java.base does not "opens java.lang"` | `<leader>dc` 按「main 类与 cglib 有关 + classpath 含 cglib jar」自动附加 `--add-opens=java.base/java.lang=ALL-UNNAMED`；Gradle 用 `./gradlew :cs:design-patterns:runCglibProxyDemo`；Cursor/命令行直跑需自己配 `vmArgs` |
| 在 `*.gradle.kts` 里按 `gc` 报 `Option 'commentstring' is empty.` | `options.lua` 为了挂 `gradle_ls` 把 `.gradle.kts` 映射为自定义 `gradle` filetype，它没有内置 ftplugin、也不在 `ts-comments` 语言表里，故 `commentstring` 为空。已由同文件的 `FileType` autocmd 补 `// %s`，**重启 nvim** 生效；不要改回 `kotlin`，否则 `gradle_ls` 不再挂载 |
| 依赖找不到 | `:JdtUpdateConfig` 或重启语言服务器 |

常用命令：`:Lazy`、`:Mason`、`:checkhealth lsp`、`:ConformInfo`、`<leader>cl`（LSP 配置面板）。

## 8. 维护清单

- 新增 `lua/plugins/java/*.lua` 后，在 `java/init.lua` 补 require。
- 切 JDK 25 后恢复 `jdtls.mason-1.63.bak` 软链，并同步 `java.jdt.ls.java.home` 与 mise 配置。
- 清理 jdtls 缓存：`~/.cache/nvim/jdtls/<project>/{config,workspace}`。
- 格式化配置集中在 `lua/plugins/confirm.lua`。
- Maven 用户配置在 `~/.m2/settings.xml`；改回默认模板可还原备份 `settings.xml.apache-template.bak`。

## 9. 系统层与 Cursor 配套

### 9.1 JDK 与构建工具

mise 全局固定 `liberica-21.0.11`（`~/.config/mise/config.toml`），`mise activate zsh` 导出 `JAVA_HOME`。
Maven 3.10.1 / Gradle 9.9.1 由 Homebrew 安装，交互式 shell 中都会使用这个 JDK 21：

```bash
mise ls java
zsh -ic 'echo $JAVA_HOME; mvn -v | grep "Java version"; gradle -v | grep "Launcher JVM"'
```

> 非交互 shell（IDE 任务、CI 脚本）不加载 `.zshrc`，此时 Maven/Gradle 会退回 Homebrew 的
> OpenJDK 27。需要固定版本时显式传 `JAVA_HOME`。

### 9.2 Maven 用户配置

`~/.m2/settings.xml` 已从 Apache 默认模板替换为可用配置，原模板备份为
`settings.xml.apache-template.bak`：

- `aliyun-public` 镜像只代理 `central`，项目里声明的私服 / spring 仓库仍直连，不会被劫持；
- `jdk-21` profile 按 `<jdk>21</jdk>` 激活，设置 `maven.compiler.release=21` 与 UTF-8 编码；
- `pluginGroups` 注册 `org.springframework.boot`，支持 `mvn spring-boot:run` 简写。

验证：`mvn -o help:effective-settings | grep aliyun`。

### 9.3 Cursor 侧

`~/Library/Application Support/Cursor/User/settings.json` 已固定 `java.jdt.ls.java.home`
与 `java.configuration.runtimes`（默认 JavaSE-21），并把补全 / CodeLens / 保存整理 import /
120 列对齐到 nvim 的 jdtls settings。系统默认 JDK 是 25，不显式指定的话 JDT LS 容易用错版本。

| 扩展 | 状态 |
| --- | --- |
| `vscjava.vscode-java-pack`（debug / test / maven / gradle / dependency） | 已装 |
| `jebbs.plantuml` | 已装（类图） |
| `redhat.vscode-xml` | 待装（Mapper XML / pom.xml） |
| `vscjava.vscode-spring-initializr`、`vscjava.vscode-spring-boot-dashboard` | 待装 |
| `bierner.markdown-mermaid` | 待装（mermaid 预览） |
| `humao.rest-client` | 待装（接口调试） |
| `SonarSource.sonarlint-vscode`、`EditorConfig.EditorConfig` | 待装 |
| `eamodio.gitlens`、`cweijan.vscode-database-client2` | 待装（可选） |

> 本次配置时扩展市场网络不可达（外网被隔离、本机 `7897` 代理未启动），只装上了
> `jebbs.plantuml`。开启代理后执行下面命令补齐；若某个 ID 提示找不到，用扩展面板搜名称安装。

```bash
for ext in \
  redhat.vscode-xml \
  vscjava.vscode-spring-initializr \
  vscjava.vscode-spring-boot-dashboard \
  bierner.markdown-mermaid \
  humao.rest-client \
  SonarSource.sonarlint-vscode \
  EditorConfig.EditorConfig \
  eamodio.gitlens \
  cweijan.vscode-database-client2; do
  cursor --install-extension "$ext" --force
done
```

> CGLIB demo 若在 Cursor 里直接 Run/Debug，同样需要 VM 参数（java-debug 也不读 Gradle 的 `jvmArgs`）：在项目 `.vscode/launch.json` 的 configuration 里加
> `"vmArgs": "--add-opens=java.base/java.lang=ALL-UNNAMED"`（只影响该项目，推荐）；
> 或在用户 `settings.json` 设 `"java.debug.settings.vmArgs"`（全局，慎用于生产项目）。
> 长期方案是换用 ByteBuddy 或 Spring 重打包的 `org.springframework.cglib`，它们不需要开放 `java.lang`。

### 9.4 arthas

`.zshrc` 的 `alias as` 原先指向 Linux 遗留路径 `/opt/arthas-boot.jar`（本机不存在），
已改为 `ARTHAS_HOME` + `~/code/java/arthas/arthas-boot.jar`。
