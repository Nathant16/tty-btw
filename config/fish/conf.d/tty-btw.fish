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

if status is-interactive
    # 16-colour syntax highlighting, safe for the kernel VT.
    set -g fish_color_normal brwhite
    set -g fish_color_command brgreen --bold
    set -g fish_color_keyword brcyan --bold
    set -g fish_color_quote bryellow
    set -g fish_color_redirection brcyan
    set -g fish_color_end brcyan
    set -g fish_color_error brred
    set -g fish_color_param brwhite
    set -g fish_color_option brcyan
    set -g fish_color_valid_path --underline
    set -g fish_color_comment brblack --italics
    set -g fish_color_operator bryellow
    set -g fish_color_escape brcyan
    set -g fish_color_autosuggestion brblack
    set -g fish_color_cancel brred
    set -g fish_color_selection brwhite --background=brblack
    set -g fish_color_search_match --background=brblack
    set -g fish_color_history_current --bold
    set -g fish_color_host brcyan
    set -g fish_color_host_remote bryellow
    set -g fish_color_user brblue
    set -g fish_color_cwd brcyan
    set -g fish_color_cwd_root brred
    set -g fish_color_status brred
    set -g fish_pager_color_progress brblue
    set -g fish_pager_color_prefix brblue --bold
    set -g fish_pager_color_completion brwhite
    set -g fish_pager_color_description brblack
    set -g fish_pager_color_selected_background --background=brblack

    function fish_prompt
        set -l last_status $status
        set -l c_frame (set_color brblack)
        set -l c_icon (set_color brgreen --bold)
        set -l c_user (set_color brblue --bold)
        set -l c_at (set_color brblack)
        set -l c_cwd (set_color brcyan --bold)
        set -l c_arrow (set_color brblue)
        if test $last_status -ne 0
            set c_arrow (set_color brred)
        end
        set -l c_reset (set_color normal)
        set -l shown_cwd (string replace -r "^$HOME" "~" "$PWD")

        # kmscon renders these Nerd Font glyphs.
        echo ""
        echo -s $c_frame "╭─" $c_icon "  " $c_user $USER $c_at " at " $c_cwd $shown_cwd $c_reset
        echo -n -s $c_frame "╰─" $c_arrow "▸ " $c_reset
    end
end

# kmscon is the console; after login, start the rice automatically.
# SSH and normal terminals keep the interactive shell.
if status is-interactive
    if test "$TERM" = "kmscon"; and not set -q TMUX; and not set -q TTY_BTW_NO_AUTOSTART
        if type -q tty-btw; and type -q tmux
            exec tty-btw
        end
    end
end
