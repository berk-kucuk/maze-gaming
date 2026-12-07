# shellcheck shell=bash
# /usr/lib/maze-gaming/common.sh — shared by /usr/bin/maze-gaming (runs as the
# user) and /usr/lib/maze-gaming/maze-gaming-scx (runs as root).
#
# /etc/maze-gaming.conf is PARSED, never sourced: the root helper must not run
# whatever ends up in that file, so only plain KEY="value" lines are understood.

# shellcheck disable=SC2034  # used by the scripts that source this file
MAZE_GAMING_CONF=/etc/maze-gaming.conf
# shellcheck disable=SC2034
MAZE_GAMING_SCX_UNIT_DIR=/usr/lib/systemd/system
# shellcheck disable=SC2034
MAZE_GAMING_SCX_DBUS_SERVICE=/usr/share/dbus-1/system-services/org.scx.Loader.service

# conf_get KEY DEFAULT — the value of the last KEY=... line in the config file,
# with surrounding whitespace, a trailing "# comment" and one pair of matching
# quotes removed. DEFAULT when the key (or the file) is absent; an empty value
# stays empty ("turn this off").
conf_get() {
  local key=$1 def=$2 line val
  line=$(grep -E "^[[:space:]]*${key}[[:space:]]*=" "$MAZE_GAMING_CONF" 2>/dev/null | tail -n 1)
  if [ -z "$line" ]; then
    printf '%s' "$def"
    return 0
  fi
  val=${line#*=}
  val=${val%%#*}
  val="${val#"${val%%[![:space:]]*}"}"
  val="${val%"${val##*[![:space:]]}"}"
  case $val in
    \"*\") val=${val#\"}; val=${val%\"} ;;
    \'*\') val=${val#\'}; val=${val%\'} ;;
  esac
  printf '%s' "$val"
}

# The configured scheduler, or empty when it is turned off or not a valid
# sched_ext scheduler name. Prints a reason on stderr when it is rejected.
conf_scx_sched() {
  local s
  s=$(conf_get MAZE_GAMING_SCX_SCHED scx_lavd)
  [ -n "$s" ] || return 0
  if [[ $s =~ ^scx_[a-z0-9_]+$ ]]; then
    printf '%s' "$s"
  else
    echo "maze-gaming: ignoring MAZE_GAMING_SCX_SCHED='$s' in $MAZE_GAMING_CONF (expected scx_<name>)" >&2
  fi
}

# scx_loader's numeric mode for MAZE_GAMING_SCX_MODE (unknown -> gaming).
conf_scx_mode_num() {
  local m
  m=$(conf_get MAZE_GAMING_SCX_MODE gaming)
  case $m in
    auto) echo 0 ;; gaming) echo 1 ;; powersave) echo 2 ;;
    lowlatency) echo 3 ;; server) echo 4 ;;
    *) echo "maze-gaming: unknown MAZE_GAMING_SCX_MODE='$m', using gaming" >&2; echo 1 ;;
  esac
}

# A user name that is safe to use as a systemd instance name (and that the
# polkit rule can compare against subject.user verbatim).
valid_user_name() {
  [[ ${1-} =~ ^[A-Za-z0-9_][A-Za-z0-9_.-]{0,31}$ ]]
}
