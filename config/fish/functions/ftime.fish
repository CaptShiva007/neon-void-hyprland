# ftime — print the AD DC's current time (rootDSE currentTime over anonymous LDAP)
# Override DC with:  set -gx FT_DC 10.10.10.5
function ftime
    set -q FT_DC; or set -l FT_DC 192.168.37.1
    set -l dct (ldapsearch -x -o nettimeout=5 -H "ldap://$FT_DC" -s base -b '' currentTime 2>/dev/null \
        | awk '/^currentTime:/{print $2}')
    if test -z "$dct"
        echo "ft: could not read currentTime from $FT_DC (VPN up? MTU 1200?)" >&2
        return 1
    end
    # 20261124151427.0Z -> local "YYYY-MM-DD HH:MM:SS"
    set -l utc (string sub -s 1 -l 4 $dct)-(string sub -s 5 -l 2 $dct)-(string sub -s 7 -l 2 $dct)" "(string sub -s 9 -l 2 $dct):(string sub -s 11 -l 2 $dct):(string sub -s 13 -l 2 $dct)" UTC"
    date -d "@"(date -u -d "$utc" +%s) '+%F %T'
end
