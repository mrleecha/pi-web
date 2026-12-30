# Add $HOME/.local/bin to PATH when it exists, without duplicating entries.
_pi_web_local_bin="${HOME:-/home/node}/.local/bin"
if [ -d "$_pi_web_local_bin" ]; then
    case ":${PATH:-}:" in
        *":$_pi_web_local_bin:"*)
            ;;
        *)
            if [ -n "${PATH:-}" ]; then
                PATH="$_pi_web_local_bin:$PATH"
            else
                PATH="$_pi_web_local_bin"
            fi
            export PATH
            ;;
    esac
fi
unset _pi_web_local_bin
