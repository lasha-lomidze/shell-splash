#!/usr/bin/env bash

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
ART_DIR="$SCRIPT_DIR/art"

if [[ $- == *i* ]] && [ -d "$ART_DIR" ]; then
  if [ "$(tput cols 2>/dev/null || echo 80)" -ge 75 ]; then
    if [ -n "$ZSH_VERSION" ]; then
      files=("$ART_DIR"/*.txt(N))
      (( ${#files[@]} > 0 )) && cat "${files[$((RANDOM % ${#files[@]} + 1))]}"
    else
      files=("$ART_DIR"/*.txt)
      [ -e "${files[0]}" ] && cat "${files[$((RANDOM % ${#files[@]}))]}"
    fi
  fi
fi
