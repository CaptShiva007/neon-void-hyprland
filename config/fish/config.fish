# ── NEON//VOID fish ──
status is-interactive; or return

fish_add_path -g $HOME/.local/bin $HOME/bin /usr/bin/core_perl
set -gx EDITOR nvim
set -gx VISUAL nvim
set -gx MANPAGER "sh -c 'col -bx | bat -l man -p'"
set -gx BAT_THEME ansi
set -gx FZF_DEFAULT_OPTS "--color=bg+:#0d1117,fg:#c9d1d9,fg+:#00ff9f,hl:#ff2a6d,hl+:#ff2a6d,info:#00e5ff,prompt:#00ff9f,pointer:#ff2a6d,marker:#00ff9f,border:#00ff9f --border=rounded --prompt='» '"

# ── tools ──
command -q fzf;    and fzf --fish | source
command -q zoxide; and zoxide init fish --cmd cd | source

# ── prompt: oh-my-posh (your theme), starship as fallback ──
set -l omp_theme ~/.config/oh-my-posh/theme.omp.json
if command -q oh-my-posh; and test -f $omp_theme
    oh-my-posh init fish --config $omp_theme | source
else if command -q starship
    starship init fish | source
end

# ── aliases (BlackArch defaults kept) ──
alias ls  'eza --icons --group-directories-first'
alias ll  'eza -lah --icons --git --group-directories-first'
alias lt  'eza --tree --level=2 --icons'
alias cat 'bat --paging=never'
alias vi  nvim
alias vim nvim
alias grep 'grep --color=auto'
alias shred 'shred -zf'
alias wget "wget -U 'noleak'"
alias curl "curl --user-agent 'noleak'"
alias ip 'ip -c'
alias ports 'ss -tulpn'
alias serve 'python -m http.server'
alias update 'sudo pacman -Syu && yay -Sua'
function myip; command curl -s ifconfig.me; echo; end
function tun0; command ip -4 -o addr show tun0 | awk '{print $4}' | cut -d/ -f1; end

# Chrome routed through Tor (separate profile)
alias chrome-tor 'google-chrome-stable --user-data-dir=$HOME/.config/chrome-tor --proxy-server="socks5://127.0.0.1:9050" --host-resolver-rules="MAP * ~NOTFOUND , EXCLUDE 127.0.0.1"'
