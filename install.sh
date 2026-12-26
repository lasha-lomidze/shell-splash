#!/usr/bin/env sh
set -eu

START_MARKER="# >>> shell-splash >>>"
END_MARKER="# <<< shell-splash <<<"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CONFIG_JSON="$SCRIPT_DIR/config.json"
CACHE_DIR="$SCRIPT_DIR/.cache"
CACHE_TSV="$CACHE_DIR/config.tsv"
UNINSTALL=0
COMPILE_ONLY=0
TARGET_SHELL=""

usage() {
  cat <<EOF
Usage: $(basename "$0") [options]

Options:
  --uninstall       Remove shell-splash from your shell config
  --shell <name>    Target a specific shell: zsh, bash, or fish
  --compile-config  Compile config.json into .cache/config.tsv and exit
  -h, --help        Show this help message
EOF
}

compile_config() {
  if [ ! -f "$CONFIG_JSON" ]; then
    rm -f "$CACHE_TSV"
    return 0
  fi

  mkdir -p "$CACHE_DIR"
  tmp_cache="$(mktemp "$CACHE_DIR/config.XXXXXX")"
  trap 'rm -f "$tmp_cache"' EXIT

  if command -v python3 >/dev/null 2>&1; then
    if ! python3 - "$CONFIG_JSON" > "$tmp_cache" <<'PY'
import json, sys

with open(sys.argv[1], "r", encoding="utf-8") as f:
    data = json.load(f)

if not isinstance(data, dict):
    sys.exit("config.json must be a JSON object")

def clean_colors(val):
    if not isinstance(val, list):
        return []
    out = []
    for c in val:
        if isinstance(c, str):
            c = c.strip().lower().replace("-", "_").replace(" ", "_")
            if c and "," not in c and "\t" not in c and "\n" not in c:
                out.append(c)
    return out

min_width = data.get("min_width", 75)
if not isinstance(min_width, int) or isinstance(min_width, bool) or min_width < 0:
    min_width = 75

default_colors = clean_colors(data.get("default_colors", []))
print(f"min_width\t{min_width}")
print(f"default_colors\t{','.join(default_colors)}")

art = data.get("art", {})
if isinstance(art, dict):
    for name, cfg in art.items():
        if not isinstance(name, str) or name.startswith("_") or "\t" in name or "\n" in name:
            continue
        if not isinstance(cfg, dict):
            continue
        enabled = 0 if cfg.get("enabled", True) is False else 1
        weight = cfg.get("weight", 1)
        if not isinstance(weight, int) or isinstance(weight, bool) or weight < 1:
            weight = 1
        if "colors" in cfg:
            cols = clean_colors(cfg["colors"])
            color_field = ",".join(cols) if cols else "none"
        else:
            color_field = ""
        print(f"art\t{name}\t{enabled}\t{weight}\t{color_field}")
PY
    then
      printf 'shell-splash: failed to parse %s\n' "$CONFIG_JSON" >&2
      rm -f "$tmp_cache"
      trap - EXIT
      return 1
    fi
  elif command -v jq >/dev/null 2>&1; then
    if ! jq -r '
      def clean_colors:
        if type == "array" then
          map(select(type == "string") | ascii_downcase | gsub("[- ]"; "_") | select(length > 0))
        else [] end;
      "min_width\t\((if (.min_width | type) == "number" and .min_width >= 0 then (.min_width | floor) else 75 end))",
      "default_colors\t\((.default_colors // [] | clean_colors | join(",")))",
      ((.art // {}) | to_entries[]?
        | select((.key | startswith("_") | not) and (.value | type) == "object")
        | "art\t\(.key)\t\((if .value.enabled == false then 0 else 1 end))\t\((if (.value.weight | type) == "number" and .value.weight >= 1 then (.value.weight | floor) else 1 end))\t\((if (.value | has("colors")) then (.value.colors | clean_colors | if length > 0 then join(",") else "none" end) else "" end))")
    ' "$CONFIG_JSON" > "$tmp_cache"; then
      printf 'shell-splash: failed to parse %s\n' "$CONFIG_JSON" >&2
      rm -f "$tmp_cache"
      trap - EXIT
      return 1
    fi
  else
    printf 'shell-splash: python3 or jq is required to read config.json\n' >&2
    rm -f "$tmp_cache"
    trap - EXIT
    return 1
  fi

  mv "$tmp_cache" "$CACHE_TSV"
  trap - EXIT
  return 0
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --uninstall)
      UNINSTALL=1
      shift
      ;;
    --compile-config)
      COMPILE_ONLY=1
      shift
      ;;
    --shell)
      if [ "$#" -lt 2 ]; then
        printf 'Error: --shell requires an argument (zsh, bash, or fish).\n' >&2
        exit 1
      fi
      TARGET_SHELL="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      printf 'Error: unknown option: %s\n' "$1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [ "$COMPILE_ONLY" -eq 1 ]; then
  compile_config
  exit $?
fi

detect_shell() {
  if [ -n "$TARGET_SHELL" ]; then
    printf '%s\n' "$TARGET_SHELL"
    return
  fi

  case "${SHELL:-}" in
    *zsh)  printf 'zsh\n' ;;
    *bash) printf 'bash\n' ;;
    *fish) printf 'fish\n' ;;
    *)
      printf 'Error: could not detect a supported shell from $SHELL (%s).\n' "${SHELL:-unset}" >&2
      printf 'Re-run with --shell zsh, --shell bash, or --shell fish.\n' >&2
      exit 1
      ;;
  esac
}

get_rc_file() {
  shell_name="$1"
  case "$shell_name" in
    zsh)
      printf '%s/.zshrc\n' "${ZDOTDIR:-$HOME}"
      ;;
    bash)
      # macOS login shells (Terminal.app, iTerm2) read ~/.bash_profile instead of ~/.bashrc.
      if [ "$(uname -s 2>/dev/null || echo unknown)" = "Darwin" ]; then
        if [ -f "$HOME/.bash_profile" ]; then
          printf '%s/.bash_profile\n' "$HOME"
        elif [ -f "$HOME/.bashrc" ]; then
          printf '%s/.bashrc\n' "$HOME"
        else
          printf '%s/.bash_profile\n' "$HOME"
        fi
      else
        if [ -f "$HOME/.bashrc" ]; then
          printf '%s/.bashrc\n' "$HOME"
        elif [ -f "$HOME/.bash_profile" ]; then
          printf '%s/.bash_profile\n' "$HOME"
        else
          printf '%s/.bashrc\n' "$HOME"
        fi
      fi
      ;;
    fish)
      printf '%s/fish/config.fish\n' "${XDG_CONFIG_HOME:-$HOME/.config}"
      ;;
    *)
      printf 'Error: unsupported shell: %s (expected zsh, bash, or fish).\n' "$shell_name" >&2
      exit 1
      ;;
  esac
}

escape_for_double_quotes() {
  # Escape backslashes, double quotes, dollar signs, and backticks.
  printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g; s/\$/\\$/g; s/`/\\`/g'
}

strip_block() {
  file="$1"
  tmp_file="$2"
  awk -v start="$START_MARKER" -v end="$END_MARKER" '
    $0 == start { skip = 1; next }
    $0 == end   { skip = 0; next }
    !skip       { print }
  ' "$file" > "$tmp_file"
}

SHELL_NAME="$(detect_shell)"
RC_FILE="$(get_rc_file "$SHELL_NAME")"

if [ "$UNINSTALL" -eq 1 ]; then
  if [ ! -f "$RC_FILE" ]; then
    printf 'Nothing to uninstall: %s does not exist.\n' "$RC_FILE"
    exit 0
  fi

  if ! grep -Fq "$START_MARKER" "$RC_FILE"; then
    printf 'shell-splash block not found in %s.\n' "$RC_FILE"
    exit 0
  fi

  TMP_FILE="$(mktemp "${TMPDIR:-/tmp}/shell-splash.XXXXXX")"
  trap 'rm -f "$TMP_FILE"' EXIT
  strip_block "$RC_FILE" "$TMP_FILE"
  mv "$TMP_FILE" "$RC_FILE"
  trap - EXIT
  printf 'Removed shell-splash from %s\n' "$RC_FILE"
  exit 0
fi

# Verify the target engine script exists before modifying the rc file.
if [ "$SHELL_NAME" = "fish" ]; then
  ENGINE_PATH="$SCRIPT_DIR/engine.fish"
else
  ENGINE_PATH="$SCRIPT_DIR/engine.sh"
fi

if [ ! -f "$ENGINE_PATH" ]; then
  printf 'Error: could not find %s\n' "$ENGINE_PATH" >&2
  exit 1
fi

mkdir -p "$(dirname "$RC_FILE")"
[ -f "$RC_FILE" ] || : > "$RC_FILE"

ESCAPED_ENGINE="$(escape_for_double_quotes "$ENGINE_PATH")"

if [ "$SHELL_NAME" = "fish" ]; then
  SOURCE_LINE="test -f \"$ESCAPED_ENGINE\"; and source \"$ESCAPED_ENGINE\""
else
  SOURCE_LINE="[ -f \"$ESCAPED_ENGINE\" ] && source \"$ESCAPED_ENGINE\""
fi

TMP_FILE="$(mktemp "${TMPDIR:-/tmp}/shell-splash.XXXXXX")"
trap 'rm -f "$TMP_FILE"' EXIT

if grep -Fq "$START_MARKER" "$RC_FILE"; then
  strip_block "$RC_FILE" "$TMP_FILE"
  ACTION="Updated"
else
  cp "$RC_FILE" "$TMP_FILE"
  ACTION="Added"
fi

# Add a separating blank line if the file is non-empty.
if [ -s "$TMP_FILE" ]; then
  printf '\n' >> "$TMP_FILE"
fi

{
  printf '%s\n' "$START_MARKER"
  printf '%s\n' "$SOURCE_LINE"
  printf '%s\n' "$END_MARKER"
} >> "$TMP_FILE"

mv "$TMP_FILE" "$RC_FILE"
trap - EXIT

if [ -f "$CONFIG_JSON" ]; then
  compile_config || true
fi

printf '%s shell-splash in %s (%s)\n' "$ACTION" "$RC_FILE" "$SHELL_NAME"
printf 'Reload your shell with: source "%s"\n' "$RC_FILE"
