# ─── Часы справа ────────────────────────────────────────────────────────────
function fish_right_prompt
    set -l c_gray (set_color 565f89)
    set -l c_reset (set_color normal)
    echo -n $c_gray(date "+%H:%M:%S")$c_reset
end
