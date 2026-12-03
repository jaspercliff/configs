-- 命令集中声明：避免只靠 ft 加载时，先打开 yaml/properties  buffer 找不到命令。
local JAVA_HELPER_COMMANDS = {
  "JavaCreateClass",
  "JavaInitProject",
  "JavaGoToTest",
  "JavaGoToMapper",
  "JavaMapperHover",
  "JavaSqlLogParse",
  "JavaPasteClass",
  "JavaJvmSpec",
  "JavaGenJavadoc",
  "JavaPropsYamlConvert",
  "JavaMavenToVersionCatalog",
  "JavaRemoteCode",
}

local CMD_PASTE_CLASS = "<cmd>JavaPasteClass<CR>"
local CMD_JVM_SPEC = "<cmd>JavaJvmSpec<CR>"
local CMD_GEN_JAVADOC = "<cmd>JavaGenJavadoc<CR>"
local CMD_PROPS_YAML = "<cmd>JavaPropsYamlConvert<CR>"
local CMD_MAVEN_TO_CATALOG = "<cmd>JavaMavenToVersionCatalog<CR>"
local CMD_REMOTE_CODE = "<cmd>JavaRemoteCode<CR>"

return {
  -- "jaspercliff/java-helper.nvim",
  dir = vim.fn.expand("~/code/lua/java-helper.nvim"),
  -- gradle/groovy 必须在这里声明：否则 build.gradle.kts（filetype=gradle）打开时
  -- java-helper 不会加载，gradle_catalog 里的 gd 拦截也就不会注册。
  ft = { "java", "xml", "kotlin", "gradle", "groovy" },
  cmd = JAVA_HELPER_COMMANDS,
  opts = {
    create_class_command = "JavaCreateClass",
    author = "jasper",
    since_format = "%Y-%m-%d",
    sub_package = "com.jasper",
    auto_hover_mapper = true, -- 自动悬停开启
  },
  keys = {
    {
      "<leader>jt",
      "<Cmd>JavaGoToTest<CR>",
      desc = "Java 跳转到测试类/源文件",
      ft = "java", -- 可选：限制只在打开 java 文件时快捷键生效
    },
    {
      "<leader>jm",
      "<Cmd>JavaGoToMapper<CR>",
      desc = "Java Mapper ↔ XML 双向跳转",
      ft = { "java", "xml" },
    },
    --  1s 自动浮窗 当sql太长时，可以按该快捷键快速进去弹窗进行滚动查看
    {
      "<leader>jh",
      "<Cmd>JavaMapperHover<CR>",
      desc = "Java Mapper hover",
      ft = { "java" },
    },
    --  1s 自动浮窗 当sql太长时，可以按该快捷键快速进去弹窗进行滚动查看
    {
      "<leader>jp",
      CMD_PASTE_CLASS,
      desc = "Java: 粘贴代码并建类",
    },
    {
      "<leader>js",
      CMD_JVM_SPEC,
      desc = "Go to JVM Spec",
    },
    {
      "<leader>jd",
      CMD_GEN_JAVADOC,
      desc = "generate java doc",
    },
    -- 可视模式选中日志行后执行，自动带入选区范围
    {
      "<leader>l",
      ":<C-u>'<,'>JavaSqlLogParse<CR>",
      mode = "v",
      desc = "合并选区 SQL 日志（Preparing/Parameters）",
    },
    {
      "<leader>jy",
      CMD_PROPS_YAML,
      desc = "YAML ↔ Props 互转",
    },
    {
      "<leader>jg",
      CMD_MAVEN_TO_CATALOG,
      desc = "Maven 转 Version Catalog",
    },
    {
      "<leader>jr",
      CMD_REMOTE_CODE,
      desc = "Java remote code",
    },
  },
}
