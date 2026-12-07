# Homebrew environment
if [[ -x /opt/homebrew/bin/brew ]]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
fi

# mason（nvim LSP/DAP 工具）加入 PATH：
# 避免 LazyVim 启动时检测不到 tree-sitter-cli 而触发 mason 重装，进而引发并发安装冲突
export PATH="$HOME/.local/share/nvim/mason/bin:$PATH"

# 1. completion（必须先）
autoload -Uz compinit
compinit
eval "$(sheldon source)"
eval "$(zoxide init zsh)"

export EDITOR=nvim
export VISUAL=nvim


########################################################## yazi config
#  use y instead of yazi to start,
# and press q to quit, you'll see the CWD changed. Sometimes, you don't want to change, press Q to quit
function y() {
	# 1. 创建一个临时文件，用来记录你最后所在的路径
	local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd

	# 2. 运行真正的 yazi 命令，并告诉它：当你关掉时，把最后的路径写到刚才那个临时文件里
	command yazi "$@" --cwd-file="$tmp"

	# 3. 读取这个临时文件里的路径内容
	IFS= read -r -d '' cwd < "$tmp"

	# 4. 逻辑判断：如果最后停下的路径和当前路径不一样，且是个合法目录，就执行 cd
	[ "$cwd" != "$PWD" ] && [ -d "$cwd" ] && builtin cd -- "$cwd"

	# 5. 最后把临时文件删掉，保持电脑整洁
	rm -f -- "$tmp"
}

########################################################## fzf
# 会让 fzf 接管 Ctrl + r，赋予你图形化搜索界面
source <(fzf --zsh)
########################################################## navi config 
# 将本地仓库路径加入 navi 搜索路径
export NAVI_PATH="$HOME/code/configs/cheats"

# 1. 加载 navi 的基础 widget
eval "$(navi widget zsh)"

# . 这里的 bindkey 也要留着，作为兜底
bindkey '^n' _navi_widget

########################################################## alias config 

# Zellij Aliases
alias zj='zellij'

alias lg='lazygit'
# alias ls='lazyssh'
alias ld='lazydocker'

# translate-shell
# 中文 -> 英文 (Chinese to English)
alias ce='trans -proxy http://127.0.0.1:7897 -b zh:en'
# 英文 -> 中文 (English to Chinese)
alias ec='trans -proxy http://127.0.0.1:7897 -b en:zh'
# 详细模式 (带音标、例句和字典解释)
alias ced='trans -proxy http://127.0.0.1:7897 zh:en'
alias ecd='trans -proxy http://127.0.0.1:7897 en:zh'

alias p='proxychains4 -q' # 想让什么命令走代理，直接 p

# arthas：jar 位于 ~/code/java/arthas（原 /opt/arthas-boot.jar 是 Linux 遗留路径，本机不存在）
export ARTHAS_HOME="$HOME/code/java/arthas"
alias as='java -jar "$ARTHAS_HOME/arthas-boot.jar"'

alias fake="fake -q --locale zh_CN"


ls() {
    eza --icons "$@"
}
lt() {
    local level="${1:-1}" # 如果没有传参数，就用(-1)默认值: 1
    shift #会把 所有参数向左移动一位，即 $2 变成 $1，依此类推
    eza --tree --icons --level "$level" "$@"
}
alias ll='eza -lh --icons --git'
alias la='eza -lah --icons --git'

n() {
  if [ -z "$1" ]; then
    nvim .
  else
    nvim "$1"
  fi
}

alias leet='nvim leetcode.nvim'
########################################################## bun config
# bun completions
[ -s "/Users/jasper/.bun/_bun" ] && source "/Users/jasper/.bun/_bun"

# bun
export BUN_INSTALL="$HOME/.bun"
export PATH="$BUN_INSTALL/bin:$PATH"

# Added by Antigravity
export PATH="/Users/jasper/.antigravity/antigravity/bin:$PATH"

eval "$(atuin init zsh)"

source ~/code/configs/atuin/init.zsh


# jenv 已移除（2026-11-19）：初始化脚本在 fork 资源紧张时会递归 fork 撑爆进程表
# Java 版本改用 mise 管理（见下方 mise activate）
# mise 
eval "$(mise activate zsh)"

# OpenClaw Completion
[ -f "/Users/jasper/.openclaw/completions/openclaw.zsh" ] && source "/Users/jasper/.openclaw/completions/openclaw.zsh"

# Added by Antigravity IDE
export PATH="/Users/jasper/.antigravity-ide/antigravity-ide/bin:$PATH"
# The following lines have been added by Docker Desktop to enable Docker CLI completions.
fpath=(/Users/jasper/.docker/completions $fpath)
autoload -Uz compinit
(( ${+_comps[docker]} )) || compinit
# End of Docker CLI completions

# nvm 
export NVM_DIR="$HOME/.nvm"
[ -s "/opt/homebrew/opt/nvm/nvm.sh" ] && \. "/opt/homebrew/opt/nvm/nvm.sh"  # This loads nvm
[ -s "/opt/homebrew/opt/nvm/etc/bash_completion.d/nvm" ] && \. "/opt/homebrew/opt/nvm/etc/bash_completion.d/nvm"  # This loads nvm bash_completion

# pnpm
export PNPM_HOME="/Users/jasper/Library/pnpm"
case ":$PATH:" in
  *":$PNPM_HOME:"*) ;;
  *) export PATH="$PNPM_HOME:$PATH" ;;
esac
# pnpm end

# PostgreSQL 默认连接配置
export PGHOST=localhost
export PGPORT=5432
export PGUSER=jasper
export PGDATABASE=java_lab


########################################################## starship
eval "$(starship init zsh)"

# >>> grok installer >>>
export PATH="$HOME/.grok/bin:$PATH"
fpath=(~/.grok/completions/zsh $fpath)
autoload -Uz compinit && compinit -C
# <<< grok installer <<<
export PATH="/Applications/Docker.app/Contents/Resources/bin:$PATH"


top() {
  TERM=xterm-256color command top "$@"
}

# browse
export PATH='/Users/jasper/.local/bin':"$PATH"
