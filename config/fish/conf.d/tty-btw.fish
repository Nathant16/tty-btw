# tty-btw fish integration

set -l cfg_home $XDG_CONFIG_HOME
if test -z "$cfg_home"
    set cfg_home "$HOME/.config"
end
set -l state_home $XDG_STATE_HOME
if test -z "$state_home"
    set state_home "$HOME/.local/state"
end

set -gx TTY_BTW_CONFIG "$cfg_home/tty-btw"
set -gx TTY_BTW_STATE_DIR "$state_home/tty-btw"

if not contains -- "$HOME/.local/bin" $PATH
    set -gx PATH "$HOME/.local/bin" $PATH
end

set -gx EDITOR nvim
set -gx VISUAL nvim
set -gx MANPAGER "less -R"

if type -q zoxide
    zoxide init fish | source
end

abbr --add btw tty-btw
abbr --add ll "eza -lah --group-directories-first"
abbr --add la "eza -lah --group-directories-first"
abbr --add tree "eza --tree"

set -g fish_greeting ""
