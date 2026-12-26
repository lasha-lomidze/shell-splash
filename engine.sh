#!/usr/bin/env bash

if [[ $- != *i* ]] || [ ! -t 1 ]; then
  return 0 2>/dev/null || exit 0
fi

if [ -n "${ZSH_VERSION:-}" ]; then
  # Use eval so Bash never tries to parse Zsh-specific parameter expansion.
  eval '_shell_splash_src="${(%):-%x}"'
else
  _shell_splash_src="${BASH_SOURCE[0]:-$0}"
fi

_shell_splash_dir="$(cd "$(dirname "$_shell_splash_src")" 2>/dev/null && pwd)"
_shell_splash_art_dir="$_shell_splash_dir/art"
_shell_splash_cfg="$_shell_splash_dir/config.json"
_shell_splash_cache="$_shell_splash_dir/.cache/config.tsv"

_shell_splash_min_width=75
_shell_splash_default_colors=""
_shell_splash_cfg_names=()
_shell_splash_cfg_enabled=()
_shell_splash_cfg_weights=()
_shell_splash_cfg_colors=()

if [ -f "$_shell_splash_cfg" ]; then
  if [ ! -f "$_shell_splash_cache" ] || [ "$_shell_splash_cfg" -nt "$_shell_splash_cache" ]; then
    sh "$_shell_splash_dir/install.sh" --compile-config 2>/dev/null || true
  fi
fi

if [ -f "$_shell_splash_cfg" ] && [ -r "$_shell_splash_cache" ]; then
  _shell_splash_tab="$(printf '\t')"
  while IFS="$_shell_splash_tab" read -r _shell_splash_kind _shell_splash_a _shell_splash_b _shell_splash_c _shell_splash_d || [ -n "$_shell_splash_kind" ]; do
    case "$_shell_splash_kind" in
      min_width)
        case "$_shell_splash_a" in
          ''|*[!0-9]*) ;;
          *) _shell_splash_min_width="$_shell_splash_a" ;;
        esac
        ;;
      default_colors)
        _shell_splash_default_colors="$_shell_splash_a"
        ;;
      art)
        _shell_splash_cfg_names+=("$_shell_splash_a")
        _shell_splash_cfg_enabled+=("$_shell_splash_b")
        _shell_splash_cfg_weights+=("$_shell_splash_c")
        _shell_splash_cfg_colors+=("$_shell_splash_d")
        ;;
    esac
  done < "$_shell_splash_cache"
fi

if [ -d "$_shell_splash_art_dir" ]; then
  _shell_splash_cols="${COLUMNS:-}"
  case "$_shell_splash_cols" in
    ''|*[!0-9]*) _shell_splash_cols="$(tput cols 2>/dev/null || echo 80)" ;;
  esac
  case "$_shell_splash_cols" in
    ''|*[!0-9]*) _shell_splash_cols=80 ;;
  esac

  if [ "$_shell_splash_cols" -ge "$_shell_splash_min_width" ]; then
    if [ -n "${ZSH_VERSION:-}" ]; then
      eval '_shell_splash_files=("$_shell_splash_art_dir"/*.txt(N))'
      _shell_splash_base=1
    else
      _shell_splash_files=("$_shell_splash_art_dir"/*.txt)
      if [ ! -e "${_shell_splash_files[0]}" ]; then
        _shell_splash_files=()
      fi
      _shell_splash_base=0
    fi

    _shell_splash_cand_files=()
    _shell_splash_cand_weights=()
    _shell_splash_cand_colors=()
    _shell_splash_total_weight=0
    _shell_splash_cfg_count="${#_shell_splash_cfg_names[@]}"

    for _shell_splash_f in "${_shell_splash_files[@]}"; do
      [ -r "$_shell_splash_f" ] || continue
      _shell_splash_name="${_shell_splash_f##*/}"
      _shell_splash_en=1
      _shell_splash_w=1
      _shell_splash_c=""

      _shell_splash_i="$_shell_splash_base"
      _shell_splash_end=$((_shell_splash_base + _shell_splash_cfg_count))
      while [ "$_shell_splash_i" -lt "$_shell_splash_end" ]; do
        if [ "${_shell_splash_cfg_names[$_shell_splash_i]}" = "$_shell_splash_name" ]; then
          _shell_splash_en="${_shell_splash_cfg_enabled[$_shell_splash_i]}"
          _shell_splash_w="${_shell_splash_cfg_weights[$_shell_splash_i]}"
          _shell_splash_c="${_shell_splash_cfg_colors[$_shell_splash_i]}"
          break
        fi
        _shell_splash_i=$((_shell_splash_i + 1))
      done

      [ "$_shell_splash_en" = "0" ] && continue
      case "$_shell_splash_w" in
        ''|*[!0-9]*|0) _shell_splash_w=1 ;;
      esac

      _shell_splash_cand_files+=("$_shell_splash_f")
      _shell_splash_cand_weights+=("$_shell_splash_w")
      _shell_splash_cand_colors+=("$_shell_splash_c")
      _shell_splash_total_weight=$((_shell_splash_total_weight + _shell_splash_w))
    done

    _shell_splash_file=""
    _shell_splash_palette=""
    if [ "$_shell_splash_total_weight" -gt 0 ]; then
      _shell_splash_roll=$((RANDOM % _shell_splash_total_weight))
      _shell_splash_cand_count="${#_shell_splash_cand_files[@]}"
      _shell_splash_i="$_shell_splash_base"
      _shell_splash_end=$((_shell_splash_base + _shell_splash_cand_count))
      while [ "$_shell_splash_i" -lt "$_shell_splash_end" ]; do
        _shell_splash_w="${_shell_splash_cand_weights[$_shell_splash_i]}"
        if [ "$_shell_splash_roll" -lt "$_shell_splash_w" ]; then
          _shell_splash_file="${_shell_splash_cand_files[$_shell_splash_i]}"
          _shell_splash_palette="${_shell_splash_cand_colors[$_shell_splash_i]}"
          break
        fi
        _shell_splash_roll=$((_shell_splash_roll - _shell_splash_w))
        _shell_splash_i=$((_shell_splash_i + 1))
      done
    fi

    if [ -n "$_shell_splash_file" ]; then
      _shell_splash_ansi=""
      if [ -z "${NO_COLOR:-}" ]; then
        if [ "$_shell_splash_palette" = "none" ]; then
          _shell_splash_palette=""
        elif [ -z "$_shell_splash_palette" ]; then
          _shell_splash_palette="$_shell_splash_default_colors"
        fi

        if [ -n "$_shell_splash_palette" ]; then
          _shell_splash_color_list=()
          _shell_splash_old_ifs="$IFS"
          IFS=','
          if [ -n "${ZSH_VERSION:-}" ]; then
            eval '_shell_splash_color_list=(${=_shell_splash_palette//,/ })'
          else
            read -r -a _shell_splash_color_list <<< "$_shell_splash_palette"
          fi
          IFS="$_shell_splash_old_ifs"

          _shell_splash_ccount="${#_shell_splash_color_list[@]}"
          if [ "$_shell_splash_ccount" -gt 0 ]; then
            _shell_splash_cidx=$((RANDOM % _shell_splash_ccount + _shell_splash_base))
            _shell_splash_cname="${_shell_splash_color_list[$_shell_splash_cidx]}"
            case "$_shell_splash_cname" in
              black)          _shell_splash_ansi="30" ;;
              red)            _shell_splash_ansi="31" ;;
              green)          _shell_splash_ansi="32" ;;
              yellow)         _shell_splash_ansi="33" ;;
              blue)           _shell_splash_ansi="34" ;;
              magenta)        _shell_splash_ansi="35" ;;
              cyan)           _shell_splash_ansi="36" ;;
              white)          _shell_splash_ansi="37" ;;
              bright_black|gray|grey) _shell_splash_ansi="90" ;;
              bright_red)     _shell_splash_ansi="91" ;;
              bright_green)   _shell_splash_ansi="92" ;;
              bright_yellow)  _shell_splash_ansi="93" ;;
              bright_blue)    _shell_splash_ansi="94" ;;
              bright_magenta) _shell_splash_ansi="95" ;;
              bright_cyan)    _shell_splash_ansi="96" ;;
              bright_white)   _shell_splash_ansi="97" ;;
            esac
          fi
        fi
      fi

      if [ -n "$_shell_splash_ansi" ]; then
        printf '\033[%sm' "$_shell_splash_ansi"
        cat "$_shell_splash_file"
        if [ -s "$_shell_splash_file" ] && [ -n "$(tail -c 1 "$_shell_splash_file")" ]; then
          printf '\033[0m\n'
        else
          printf '\033[0m'
        fi
      else
        cat "$_shell_splash_file"
        # Ensure the prompt starts on a fresh line if the file lacks a trailing newline.
        if [ -s "$_shell_splash_file" ] && [ -n "$(tail -c 1 "$_shell_splash_file")" ]; then
          printf '\n'
        fi
      fi
    fi
  fi
fi

unset _shell_splash_src _shell_splash_dir _shell_splash_art_dir \
      _shell_splash_cfg _shell_splash_cache _shell_splash_min_width \
      _shell_splash_default_colors _shell_splash_cfg_names \
      _shell_splash_cfg_enabled _shell_splash_cfg_weights \
      _shell_splash_cfg_colors _shell_splash_tab _shell_splash_kind \
      _shell_splash_a _shell_splash_b _shell_splash_c _shell_splash_d \
      _shell_splash_cols _shell_splash_files _shell_splash_base \
      _shell_splash_cand_files _shell_splash_cand_weights \
      _shell_splash_cand_colors _shell_splash_total_weight \
      _shell_splash_cfg_count _shell_splash_f _shell_splash_name \
      _shell_splash_en _shell_splash_w _shell_splash_i _shell_splash_end \
      _shell_splash_roll _shell_splash_cand_count _shell_splash_file \
      _shell_splash_palette _shell_splash_ansi _shell_splash_color_list \
      _shell_splash_old_ifs _shell_splash_ccount _shell_splash_cidx \
      _shell_splash_cname
