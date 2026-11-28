# ─── Fish · Tokyo Night ─────────────────────────────────────────────────────

# Приветствие fish не нужно — его заменяет fastfetch
set -g fish_greeting ""

# Подсветка команд
set -g fish_color_normal c0caf5
set -g fish_color_command 7aa2f7
set -g fish_color_subcommand bb9af7
set -g fish_color_param c0caf5
set -g fish_color_comment 565f89
set -g fish_color_error f7768e
set -g fish_color_escape 9ece6a
set -g fish_color_operator 7dcfff
set -g fish_color_end e0af68
set -g fish_color_quote 9ece6a
set -g fish_color_redirection bb9af7
set -g fish_color_autosuggestion 545a7b
set -g fish_color_search_match --background=292e42
set -g fish_color_selection --background=33467c
set -g fish_color_history_current --bold

set -g fish_pager_color_prefix 7aa2f7 --bold --underline
set -g fish_pager_color_description 565f89
set -g fish_pager_color_progress 414868
set -g fish_pager_color_selected_background --background=33467c

# Полезные сокращения
abbr -a g 'git'
abbr -a gs 'git status'
abbr -a ga 'git add'
abbr -a gc 'git commit'
abbr -a gp 'git push'
abbr -a gl 'git log --oneline --graph --decorate'
abbr -a ll 'ls -lah'
abbr -a .. 'cd ..'
abbr -a ... 'cd ../..'

# ─── fastfetch при запуске интерактивного fish ──────────────────────────────
# FASTFETCH_SHOWN не даёт вывести его повторно во вложенных оболочках.
# Проверка tty отключает вывод, когда fish используется в pipe/скрипте.
if status is-interactive
    if isatty stdin; and isatty stdout; and not set -q FASTFETCH_SHOWN
        set -gx FASTFETCH_SHOWN 1
        fastfetch --config "$HOME/.config/fastfetch/config.jsonc"
    end
end

# ─── NVIDIA · лимит кеша шейдеров (8 GiB) ───────────────────────────────────
set -gx __GL_SHADER_DISK_CACHE 1
set -gx __GL_SHADER_DISK_CACHE_SIZE 8589934592
