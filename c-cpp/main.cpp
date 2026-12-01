// C++ 编码风格示例
// 配合本目录的 .clang-format / .clang-tidy 使用
#include <iostream>
#include <string>
#include <string_view>

namespace {

// 所有字符串常量集中定义，禁止散落的魔法值
constexpr std::string_view GREETING = "Hello, C++";
constexpr std::string_view SEPARATOR = "====================";

// 数值常量同样集中定义
constexpr int EXIT_OK = 0;

void print_banner(std::string_view title) {
    std::cout << SEPARATOR << '\n';
    std::cout << title << '\n';
    std::cout << SEPARATOR << '\n';
}

}  // namespace

int main() {
    print_banner(GREETING);
    return EXIT_OK;
}
