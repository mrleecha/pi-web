# Add $HOME/.local/bin to PATH when it exists, without duplicating entries.
_pi_web_home="${HOME:-/home/node}"
_pi_web_local_bin="$_pi_web_home/.local/bin"

_pi_web_profile_adds_local_bin() {
    _pi_web_check_file="$1"
    [ -r "$_pi_web_check_file" ] || return 1
    if grep -Eq '^[[:space:]]*(export[[:space:]]+)?PATH=.*\.local/bin' "$_pi_web_check_file" 2>/dev/null; then
        return 0
    fi
    for _pi_web_ref in "$_pi_web_home/.profile" "$_pi_web_home/.bashrc"; do
        [ -r "$_pi_web_ref" ] || continue
        [ "$_pi_web_ref" = "$_pi_web_check_file" ] && continue
        _pi_web_ref_name="${_pi_web_ref##*/}"
        if grep -Eq "(^|[[:space:]])(\.|source)[[:space:]]+[\"']?[^[:space:]\"']*${_pi_web_ref_name}[\"']?([[:space:]]|$)" "$_pi_web_check_file" 2>/dev/null \
            && grep -Eq '^[[:space:]]*(export[[:space:]]+)?PATH=.*\.local/bin' "$_pi_web_ref" 2>/dev/null; then
            return 0
        fi
    done
    return 1
}

if [ -d "$_pi_web_local_bin" ]; then
    case ":${PATH:-}:" in
        *":$_pi_web_local_bin:"*)
            ;;
        *)
            _pi_web_add=1
            _pi_web_login=1
            if [ -n "${BASH_VERSION:-}" ]; then
                _pi_web_login=0
                if shopt -q login_shell 2>/dev/null; then
                    _pi_web_login=1
                fi
            fi
            if [ "$_pi_web_login" = 1 ]; then
                _pi_web_profile=""
                if [ -n "${BASH_VERSION:-}" ]; then
                    for _pi_web_candidate in "$_pi_web_home/.bash_profile" "$_pi_web_home/.bash_login" "$_pi_web_home/.profile"; do
                        if [ -r "$_pi_web_candidate" ]; then
                            _pi_web_profile="$_pi_web_candidate"
                            break
                        fi
                    done
                else
                    if [ -r "$_pi_web_home/.profile" ]; then
                        _pi_web_profile="$_pi_web_home/.profile"
                    fi
                fi
                if [ -n "$_pi_web_profile" ] && _pi_web_profile_adds_local_bin "$_pi_web_profile"; then
                    _pi_web_add=0
                fi
            fi
            if [ "$_pi_web_add" = 1 ]; then
                if [ -n "${PATH:-}" ]; then
                    PATH="$_pi_web_local_bin:$PATH"
                else
                    PATH="$_pi_web_local_bin"
                fi
                export PATH
            fi
            ;;
    esac
fi

unset -f _pi_web_profile_adds_local_bin 2>/dev/null || true
unset _pi_web_home _pi_web_local_bin _pi_web_check_file _pi_web_profile _pi_web_ref _pi_web_ref_name _pi_web_add _pi_web_login _pi_web_candidate 2>/dev/null || true
