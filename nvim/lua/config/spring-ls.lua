-- Spring Boot Language Server 可选接入。
-- Mason registry 没有该包：官方仅通过 Spring Tools VSIX 分发 jar，
-- 且非 VS Code 客户端的集成仍属实验性。设置 SPRING_LS_JAR 指向
-- spring-boot-language-server jar 后才会启用；未设置时保持 jdtls 单 LSP。

local SERVER_NAME = "spring_ls"
local JAR_ENV = "SPRING_LS_JAR"
local JAVA_COMMAND = "java"
local JAR_ARGUMENT = "-jar"
local FILETYPES = { "java", "yaml", "properties" }
local ROOT_MARKERS = {
  "settings.gradle.kts",
  "settings.gradle",
  "build.gradle.kts",
  "build.gradle",
  "pom.xml",
}

local jar_path = vim.env[JAR_ENV]
if not jar_path or jar_path == "" or vim.fn.filereadable(jar_path) ~= 1 then
  return
end

vim.lsp.config(SERVER_NAME, {
  cmd = { JAVA_COMMAND, JAR_ARGUMENT, jar_path },
  filetypes = FILETYPES,
  root_markers = ROOT_MARKERS,
})
vim.lsp.enable(SERVER_NAME)
