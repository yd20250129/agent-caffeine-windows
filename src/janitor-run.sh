#!/usr/bin/env bash
# janitor-run.sh — janitor.log をローテーションしてから agent-caffeine janitor を実行する
#
# タスクスケジューラ（agent-caffeine-janitor）が 1 分ごとに呼ぶ。
# janitor は毎回 1 行ログを書くので、ローテーションしないと janitor.log が
# 際限なく大きくなる（2026-11-27 時点で 5.4 MB・約 8.5 万行）。
#
# ローテーションを janitor 本体ではなくここで行う理由: janitor.log はタスクの
# リダイレクト（>>）が開いたままにしている。Windows では開いているファイルの
# 名前を変えられないことがあるので、リダイレクトで開く前に名前を変える。
#
# 上限と世代数は環境変数で変えられる:
#   AGENT_CAFFEINE_JANITOR_LOG_MAX   1 ファイルの上限バイト数（既定 1 MiB ≒ 1 万 5 千行 ≒ 10 日分）
#   AGENT_CAFFEINE_JANITOR_LOG_KEEP  残す古い世代の数（既定 3。janitor.log.1 〜 .3）
set -u

STATE_DIR="${AGENT_CAFFEINE_STATE:-$HOME/.local/state/agent-caffeine}"
LOG="$STATE_DIR/janitor.log"
MAX="${AGENT_CAFFEINE_JANITOR_LOG_MAX:-1048576}"
KEEP="${AGENT_CAFFEINE_JANITOR_LOG_KEEP:-3}"

mkdir -p "$STATE_DIR"

size=$(stat --format=%s "$LOG" 2>/dev/null || echo 0)
if [ "$size" -ge "$MAX" ]; then
  rm -f "$LOG.$KEEP"
  for ((i = KEEP - 1; i >= 1; i--)); do
    [ -e "$LOG.$i" ] && mv -f "$LOG.$i" "$LOG.$((i + 1))"
  done
  # 名前を変えられなかったとき（ほかのプロセスが開いている等）は、今回は諦めて次の回に任せる
  mv -f "$LOG" "$LOG.1" 2>/dev/null || true
fi

exec "$(dirname "$0")/agent-caffeine" janitor >>"$LOG" 2>&1
