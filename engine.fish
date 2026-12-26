# shell-splash for Fish shell
if not status is-interactive; or not isatty stdout
    exit 0
end

set -l _shell_splash_dir (cd (status dirname); and pwd)
set -l _shell_splash_art_dir "$_shell_splash_dir/art"
set -l _shell_splash_cfg "$_shell_splash_dir/config.json"
set -l _shell_splash_cache "$_shell_splash_dir/.cache/config.tsv"

set -l _shell_splash_min_width 75
set -l _shell_splash_default_colors ""
set -l _shell_splash_cfg_names
set -l _shell_splash_cfg_enabled
set -l _shell_splash_cfg_weights
set -l _shell_splash_cfg_colors

if test -f "$_shell_splash_cfg"
    if not test -f "$_shell_splash_cache"; or test "$_shell_splash_cfg" -nt "$_shell_splash_cache"
        sh "$_shell_splash_dir/install.sh" --compile-config 2>/dev/null; or true
    end
end

if test -f "$_shell_splash_cfg"; and test -r "$_shell_splash_cache"
    while read -l _line
        set -l _parts (string split \t -- "$_line")
        switch "$_parts[1]"
            case min_width
                if string match -qr '^[0-9]+$' -- "$_parts[2]"
                    set _shell_splash_min_width "$_parts[2]"
                end
            case default_colors
                set _shell_splash_default_colors "$_parts[2]"
            case art
                set -a _shell_splash_cfg_names "$_parts[2]"
                set -a _shell_splash_cfg_enabled "$_parts[3]"
                set -a _shell_splash_cfg_weights "$_parts[4]"
                if test (count $_parts) -ge 5
                    set -a _shell_splash_cfg_colors "$_parts[5]"
                else
                    set -a _shell_splash_cfg_colors ""
                end
        end
    end < "$_shell_splash_cache"
end

if test -d "$_shell_splash_art_dir"
    set -l _shell_splash_cols "$COLUMNS"
    if not string match -qr '^[0-9]+$' -- "$_shell_splash_cols"
        set _shell_splash_cols (tput cols 2>/dev/null; or echo 80)
    end
    if not string match -qr '^[0-9]+$' -- "$_shell_splash_cols"
        set _shell_splash_cols 80
    end

    if test "$_shell_splash_cols" -ge "$_shell_splash_min_width"
        set -l _shell_splash_files "$_shell_splash_art_dir"/*.txt
        set -l _cand_files
        set -l _cand_weights
        set -l _cand_colors
        set -l _total_weight 0

        for _f in $_shell_splash_files
            test -r "$_f"; or continue
            set -l _name (path basename "$_f")
            set -l _en 1
            set -l _w 1
            set -l _c ""

            for _idx in (seq (count $_shell_splash_cfg_names))
                if test "$_shell_splash_cfg_names[$_idx]" = "$_name"
                    set _en "$_shell_splash_cfg_enabled[$_idx]"
                    set _w "$_shell_splash_cfg_weights[$_idx]"
                    set _c "$_shell_splash_cfg_colors[$_idx]"
                    break
                end
            end

            test "$_en" = "0"; and continue
            if not string match -qr '^[1-9][0-9]*$' -- "$_w"
                set _w 1
            end

            set -a _cand_files "$_f"
            set -a _cand_weights "$_w"
            set -a _cand_colors "$_c"
            set _total_weight (math $_total_weight + $_w)
        end

        set -l _selected ""
        set -l _palette ""
        if test "$_total_weight" -gt 0
            set -l _roll (random 0 (math $_total_weight - 1))
            for _idx in (seq (count $_cand_files))
                set -l _w "$_cand_weights[$_idx]"
                if test "$_roll" -lt "$_w"
                    set _selected "$_cand_files[$_idx]"
                    set _palette "$_cand_colors[$_idx]"
                    break
                end
                set _roll (math $_roll - $_w)
            end
        end

        if test -n "$_selected"
            set -l _ansi ""
            if test -z "$NO_COLOR"
                if test "$_palette" = "none"
                    set _palette ""
                else if test -z "$_palette"
                    set _palette "$_shell_splash_default_colors"
                end

                if test -n "$_palette"
                    set -l _clist (string split , -- "$_palette")
                    if test (count $_clist) -gt 0
                        set -l _cname (random choice $_clist)
                        switch "$_cname"
                            case black
                                set _ansi 30
                            case red
                                set _ansi 31
                            case green
                                set _ansi 32
                            case yellow
                                set _ansi 33
                            case blue
                                set _ansi 34
                            case magenta
                                set _ansi 35
                            case cyan
                                set _ansi 36
                            case white
                                set _ansi 37
                            case bright_black gray grey
                                set _ansi 90
                            case bright_red
                                set _ansi 91
                            case bright_green
                                set _ansi 92
                            case bright_yellow
                                set _ansi 93
                            case bright_blue
                                set _ansi 94
                            case bright_magenta
                                set _ansi 95
                            case bright_cyan
                                set _ansi 96
                            case bright_white
                                set _ansi 97
                        end
                    end
                end
            end

            if test -n "$_ansi"
                printf '\033[%sm' "$_ansi"
                cat "$_selected"
                if test -s "$_selected"; and test -n (tail -c 1 "$_selected")
                    printf '\033[0m\n'
                else
                    printf '\033[0m'
                end
            else
                cat "$_selected"
                if test -s "$_selected"; and test -n (tail -c 1 "$_selected")
                    printf '\n'
                end
            end
        end
    end
end
