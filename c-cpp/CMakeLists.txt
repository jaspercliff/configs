# 最小 CMake 项目模板
# 生成编译数据库供 clangd 使用：
#   cmake -S . -B build -G Ninja -DCMAKE_EXPORT_COMPILE_COMMANDS=ON

cmake_minimum_required(VERSION 3.20)

# 所有字符串常量集中定义，避免魔法值散落
set(PROJECT_NAME hello_cpp)
set(EXECUTABLE_NAME hello_cpp)
set(CMAKE_CXX_STANDARD 20)

project(${PROJECT_NAME} LANGUAGES CXX)

# 编译选项集中定义
set(COMPILE_OPTIONS
    -Wall
    -Wextra
    -Wpedantic
)

# 导出编译数据库（clangd 依赖此文件理解项目）
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

add_executable(${EXECUTABLE_NAME} main.cpp)

target_compile_options(${EXECUTABLE_NAME} PRIVATE ${COMPILE_OPTIONS})
target_compile_features(${EXECUTABLE_NAME} PRIVATE cxx_std_${CMAKE_CXX_STANDARD})
