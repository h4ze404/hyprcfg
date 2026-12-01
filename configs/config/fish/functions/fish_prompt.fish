# ─── Prompt в стиле Tokyo Night ─────────────────────────────────────────────
function fish_prompt
    set -l last_status $status

    set -l c_reset (set_color normal)
    set -l c_blue (set_color 7aa2f7)
    set -l c_cyan (set_color 7dcfff)
    set -l c_purple (set_color bb9af7)
    set -l c_gray (set_color 565f89)
    set -l c_red (set_color f7768e)
    set -l c_green (set_color 9ece6a)

    set -l host_name (uname -n)
    if set -q hostname
        set host_name $hostname
    end

    set -l user $c_blue$USER
    set -l host $c_purple$host_name
    set -l path $c_cyan(prompt_pwd)
    if test $last_status -ne 0
        set path $c_red(prompt_pwd)
    end

    set -l git_info ""
    if command -sq git
        set -l branch (git branch --show-current 2>/dev/null)
        if test -n "$branch"
            set git_info " $c_gray on $c_green"$branch
        end
    end

    echo $c_gray"┌─["$c_reset$user$c_gray"@"$host$c_gray"]─["$path$c_gray"]"$git_info$c_reset
    echo -n $c_gray"└─ "$c_reset
    if test $last_status -eq 0
        echo -n $c_blue"❯ "$c_reset
    else
        echo -n $c_red"❯ "$c_reset
    end
end
