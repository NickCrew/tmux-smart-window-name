#!/usr/bin/env bash
# tmux-smart-window-name: native automatic naming for agent and shell panes.

set -euo pipefail

CURRENT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

die() {
	printf 'tmux-smart-window-name: %s\n' "$*" >&2
	exit 1
}

tmux_option() {
	local value
	value="$(tmux show-option -gqv "$1" 2>/dev/null)"
	if [ -n "$value" ]; then printf '%s' "$value"; else printf '%s' "$2"; fi
}

validate_pattern() {
	local name="$1" value="$2"
	[ -n "$value" ] || die "$name cannot be empty"
	case "$value" in
	*','* | *'}'* | *$'\n'* | *$'\r'*)
		die "$name contains a character that cannot be embedded in a tmux format"
		;;
	esac
}

MAX_LENGTH="$(tmux_option '@smart-window-name-max-length' '48')"
PATH_FALLBACK="$(tmux_option '@smart-window-name-agent-path-fallback' 'on')"
CUSTOM_FORMAT="$(tmux_option '@smart-window-name-format' '')"
AGENT_COMMAND_PATTERN="$(tmux_option '@smart-window-name-agent-command-pattern' \
	'^(node|codex|claude|claude-code|[0-9]+[.][0-9]+[.][0-9]+)$')"
GENERIC_TITLE_PATTERN="$(tmux_option '@smart-window-name-generic-title-pattern' \
	'^(node|codex|claude([ -]code)?|v?[0-9]+[.][0-9]+[.][0-9]+)$')"

[[ "$MAX_LENGTH" =~ ^[1-9][0-9]{0,2}$ ]] ||
	die '@smart-window-name-max-length must be an integer from 1 through 200'
[ "$((10#$MAX_LENGTH))" -le 200 ] ||
	die '@smart-window-name-max-length must be an integer from 1 through 200'
case "$PATH_FALLBACK" in
on | off) ;;
*) die '@smart-window-name-agent-path-fallback must be on or off' ;;
esac
validate_pattern '@smart-window-name-agent-command-pattern' "$AGENT_COMMAND_PATTERN"
validate_pattern '@smart-window-name-generic-title-pattern' "$GENERIC_TITLE_PATTERN"

CLEAN_TITLE='#{s/#{l:^[^[:alnum:]]+}//:pane_title}'
TITLE_UNUSABLE="#{||:#{==:$CLEAN_TITLE,},#{||:#{==:$CLEAN_TITLE,#{host_short}},#{m/ri:$GENERIC_TITLE_PATTERN,$CLEAN_TITLE}}}"
if [ "$PATH_FALLBACK" = "on" ]; then
	FALLBACK="#{?#{m/ri:$AGENT_COMMAND_PATTERN,#{pane_current_command}},#{b:pane_current_path},#{pane_current_command}}"
else
	FALLBACK='#{pane_current_command}'
fi

if [ -n "$CUSTOM_FORMAT" ]; then
	SOURCE_FORMAT="$CUSTOM_FORMAT"
else
	SOURCE_FORMAT="#{?$TITLE_UNUSABLE,$FALLBACK,$CLEAN_TITLE}"
fi
WINDOW_NAME_FORMAT="#{=$MAX_LENGTH:$SOURCE_FORMAT}"

tmux set-option -g @smart_window_name "$WINDOW_NAME_FORMAT"
tmux set-option -g @smart_window_name_explain_command "$CURRENT_DIR/scripts/explain"
tmux set-option -gw automatic-rename on
tmux set-option -gw automatic-rename-format '#{E:@smart_window_name}'
