# fastfetch once per top-level kitty window (replaces fish's default greeting)
function fish_greeting
    if test "$TERM" = xterm-kitty; and not set -q NVIM; and test $SHLVL -le 2; and command -q fastfetch
        fastfetch
    end
end
