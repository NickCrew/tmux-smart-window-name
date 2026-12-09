#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PLUGIN="$ROOT_DIR/smart-window-name.tmux"
EXPLAIN="$ROOT_DIR/scripts/explain"

fail() {
	printf 'FAIL: %s\n' "$*" >&2
	exit 1
}

assert_equal() {
	local expected="$1" actual="$2" label="$3"
	[ "$expected" = "$actual" ] ||
		fail "$label: expected '$expected', got '$actual'"
}

mkdir -p "$HOME/tmp"
CASE_DIR="$(mktemp -d "$HOME/tmp/tmux-smart-window-name-test.XXXXXX")"
SOCKET="$CASE_DIR/tmux.sock"
mkdir "$CASE_DIR/project-alpha" "$CASE_DIR/project-beta"

cleanup() {
	tmux -S "$SOCKET" kill-server >/dev/null 2>&1 || true
	rmdir "$CASE_DIR/project-alpha" "$CASE_DIR/project-beta" >/dev/null 2>&1 || true
	rmdir "$CASE_DIR" >/dev/null 2>&1 || true
}
trap cleanup EXIT

tx() {
	tmux -S "$SOCKET" "$@"
}

run_plugin() {
	TMUX="$SOCKET,0,0" "$PLUGIN"
}

render_name() {
	tx display-message -p -t "$1" '#{E:@smart_window_name}'
}

wait_for_name() {
	local target="$1" expected="$2" actual=""
	for _ in {1..60}; do
		actual="$(tx display-message -p -t "$target" '#{window_name}')"
		[ "$actual" = "$expected" ] && return 0
		sleep 0.05
	done
	fail "automatic name for $target: expected '$expected', got '$actual'"
}

tx -f /dev/null new-session -d -s scratch -c "$CASE_DIR/project-alpha" '/bin/sleep 300'
tx set-option -g status-interval 1
PANE_ONE="$(tx display-message -p '#{pane_id}')"
HOST_SHORT="$(tx display-message -p '#{host_short}')"
HOOKS_BEFORE="$(tx show-hooks -g)"
KEYS_BEFORE="$(tx list-keys)"
STATUS_LEFT_BEFORE="$(tx show-option -gv status-left)"
STATUS_RIGHT_BEFORE="$(tx show-option -gv status-right)"
WINDOW_STATUS_BEFORE="$(tx show-option -gwv window-status-format)"
WINDOW_STATUS_CURRENT_BEFORE="$(tx show-option -gwv window-status-current-format)"

run_plugin
run_plugin

assert_equal "on" "$(tx show-option -gwv automatic-rename)" "automatic rename enabled"
assert_equal '#{E:@smart_window_name}' \
	"$(tx show-option -gwv automatic-rename-format)" "automatic rename format"
assert_equal "$HOOKS_BEFORE" "$(tx show-hooks -g)" "global hooks unchanged"
assert_equal "$KEYS_BEFORE" "$(tx list-keys)" "key tables unchanged"
assert_equal "$STATUS_LEFT_BEFORE" "$(tx show-option -gv status-left)" "status-left unchanged"
assert_equal "$STATUS_RIGHT_BEFORE" "$(tx show-option -gv status-right)" "status-right unchanged"
assert_equal "$WINDOW_STATUS_BEFORE" "$(tx show-option -gwv window-status-format)" \
	"window status unchanged"
assert_equal "$WINDOW_STATUS_CURRENT_BEFORE" \
	"$(tx show-option -gwv window-status-current-format)" "current window status unchanged"
case "$(tx show-option -gqv @smart_window_name)" in
*'#('* ) fail "smart window format starts an external command" ;;
esac
case "$(tx show-option -gqv @smart_window_name)" in
*'claude-code'*) ;;
*) fail "default agent command pattern omits claude-code" ;;
esac

tx select-pane -t "$PANE_ONE" -T '東京東京東京東京東京東京東京東京東京東京東京東京東京東京東京'
assert_equal '東京東京東京東京東京東京東京東京東京東京東京東京' \
	"$(render_name "$PANE_ONE")" "default 48-cell maximum"
tx select-pane -t "$PANE_ONE" -T '⠇ meaningful task name'
assert_equal "meaningful task name" "$(render_name "$PANE_ONE")" "spinner stripped"
tx select-pane -t "$PANE_ONE" -T '---éclair'
assert_equal "éclair" "$(render_name "$PANE_ONE")" "Latin Unicode title preserved"
tx select-pane -t "$PANE_ONE" -T '---東京'
assert_equal "東京" "$(render_name "$PANE_ONE")" "CJK title preserved"
tx select-pane -t "$PANE_ONE" -T '✳🚀'
assert_equal "sleep" "$(render_name "$PANE_ONE")" "all-glyph title fallback"
tx select-pane -t "$PANE_ONE" -T 'node-api'
assert_equal "node-api" "$(render_name "$PANE_ONE")" "generic-title near miss preserved"
tx select-pane -t "$PANE_ONE" -T 'CODEX'
assert_equal "sleep" "$(render_name "$PANE_ONE")" "generic title matching is case insensitive"
tx select-pane -t "$PANE_ONE" -T 'Claude-Code'
assert_equal "sleep" "$(render_name "$PANE_ONE")" "hyphenated Claude title is generic"
tx select-pane -t "$PANE_ONE" -T 'release-1.2.3'
assert_equal "release-1.2.3" "$(render_name "$PANE_ONE")" "version near miss preserved"

tx select-pane -t "$PANE_ONE" -T "$HOST_SHORT"
assert_equal "sleep" "$(render_name "$PANE_ONE")" "ordinary command fallback"

tx set-option -g @smart-window-name-agent-command-pattern '^sleep$'
run_plugin
tx select-pane -t "$PANE_ONE" -T 'node'
assert_equal "project-alpha" "$(render_name "$PANE_ONE")" "generic agent title path fallback"
tx select-pane -t "$PANE_ONE" -T '2.1.263'
assert_equal "project-alpha" "$(render_name "$PANE_ONE")" "version title path fallback"
tx select-pane -t "$PANE_ONE" -T 'v1.2.3'
assert_equal "project-alpha" "$(render_name "$PANE_ONE")" "prefixed version title path fallback"
tx select-pane -t "$PANE_ONE" -T 'Claude Code'
assert_equal "project-alpha" "$(render_name "$PANE_ONE")" "Claude title path fallback"

tx set-option -g @smart-window-name-agent-path-fallback off
run_plugin
assert_equal "sleep" "$(render_name "$PANE_ONE")" "disabled path fallback"

tx set-option -g @smart-window-name-agent-path-fallback on
tx set-option -g @smart-window-name-max-length 8
run_plugin
tx select-pane -t "$PANE_ONE" -T '⠇ meaningful task name'
assert_equal "meaningf" "$(render_name "$PANE_ONE")" "configured maximum length"
tx set-option -g @smart-window-name-max-length 5
run_plugin
tx select-pane -t "$PANE_ONE" -T 'ab🚀cdefgh'
assert_equal "ab🚀c" "$(render_name "$PANE_ONE")" "display-width maximum length"

tx set-option -g @smart-window-name-max-length 24
tx set-option -g @smart-window-name-format '#{b:pane_current_path}'
run_plugin
assert_equal "project-alpha" "$(render_name "$PANE_ONE")" "full format override"

FORMAT_BEFORE="$(tx show-option -gqv @smart_window_name)"
tx set-option -g @smart-window-name-max-length 0
if run_plugin 2>/dev/null; then
	fail "invalid maximum length was accepted"
fi
assert_equal "$FORMAT_BEFORE" "$(tx show-option -gqv @smart_window_name)" \
	"invalid option did not mutate format"

tx set-option -g @smart-window-name-max-length 24
tx set-option -gu @smart-window-name-format
tx set-option -g @smart-window-name-agent-command-pattern 'bad,pattern'
if run_plugin 2>/dev/null; then
	fail "unsafe agent command pattern was accepted"
fi
assert_equal "$FORMAT_BEFORE" "$(tx show-option -gqv @smart_window_name)" \
	"invalid pattern did not mutate format"

tx set-option -g @smart-window-name-agent-command-pattern '^sleep$'
run_plugin
tx select-pane -t "$PANE_ONE" -T '⠇ automatic task'
tx set-option -w -t "$PANE_ONE" automatic-rename on
wait_for_name "$PANE_ONE" "automatic task"

tx rename-window -t "$PANE_ONE" manual
tx select-pane -t "$PANE_ONE" -T 'different task'
run_plugin
sleep 1.1
assert_equal "manual" "$(tx display-message -p -t "$PANE_ONE" '#{window_name}')" \
	"manual name preserved after plugin reload"
assert_equal "off" "$(tx show-option -wv -t "$PANE_ONE" automatic-rename)" \
	"manual rename disabled automatic naming"

PANE_TWO="$(tx split-window -d -P -F '#{pane_id}' -t "$PANE_ONE" \
	-c "$CASE_DIR/project-beta" '/bin/sleep 300')"
tx select-pane -t "$PANE_ONE" -T 'alpha task'
tx select-pane -t "$PANE_TWO" -T 'beta task'
tx set-option -w -t "$PANE_ONE" automatic-rename on
tx select-pane -t "$PANE_ONE"
wait_for_name "$PANE_ONE" "alpha task"
tx select-pane -t "$PANE_TWO"
wait_for_name "$PANE_TWO" "beta task"

EXPLAIN_OUTPUT="$(TMUX="$SOCKET,0,0" "$EXPLAIN" -t "$PANE_TWO")"
grep -Fq 'title: beta task' <<<"$EXPLAIN_OUTPUT" || fail "explain omitted pane title"
grep -Fq 'command: sleep' <<<"$EXPLAIN_OUTPUT" || fail "explain omitted pane command"
grep -Fq "path: $CASE_DIR/project-beta" <<<"$EXPLAIN_OUTPUT" ||
	fail "explain omitted pane path"
grep -Fq 'result: beta task' <<<"$EXPLAIN_OUTPUT" || fail "explain omitted selected name"
EXPLAIN_CURRENT="$(TMUX="$SOCKET,0,0" "$EXPLAIN")"
grep -Fq "pane: $PANE_TWO" <<<"$EXPLAIN_CURRENT" || fail "explain missed current pane"
grep -Fq 'automatic-rename: on' <<<"$EXPLAIN_CURRENT" ||
	fail "explain omitted inherited automatic-rename state"
if TMUX="$SOCKET,0,0" "$EXPLAIN" -t '%99999' >/dev/null 2>&1; then
	fail "explain accepted a missing target"
fi

printf 'PASS: smart window naming\n'
