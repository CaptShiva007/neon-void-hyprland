# ft — run a command with the clock synced to the AD DC (fixes KRB_AP_ERR_SKEW)
# Usage: ft <command> [args...]     e.g.  ft certipy auth -pfx tellis.pfx ...
function ft
    if test (count $argv) -eq 0
        echo "usage: ft <command> [args...]" >&2
        return 2
    end
    set -l t (ftime); or return 1
    faketime -f "@$t" $argv
end
