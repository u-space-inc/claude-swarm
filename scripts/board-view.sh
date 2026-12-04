#!/usr/bin/env bash
# swarm のボードと作業ツリーの変更を、数秒ごとに表示する。読むだけで、何も書き込まない。
# 使い方: bash board-view.sh [ボードのディレクトリ] [--once]
#   ボードを省略すると、カレントディレクトリの .swarm/*/board のうち名前順で最後のものを使う。
#   --once を付けると 1 回だけ表示して終わる。
#   更新の間隔は環境変数 SWARM_VIEW_INTERVAL（秒、既定 2）で変えられる。

board=""
once=0
for arg in "$@"; do
  case "$arg" in
    --once) once=1 ;;
    -h|--help) sed -n '2,6p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) board="$arg" ;;
  esac
done
interval="${SWARM_VIEW_INTERVAL:-2}"

render() {
  local b="$board" d
  if [ -z "$b" ]; then
    for d in .swarm/*/board; do
      [ -d "$d" ] && b="$d"
    done
  fi

  printf '■ swarm の進み具合  %s\n' "$(date +%H:%M:%S)"
  if [ -z "$b" ] || [ ! -d "$b" ]; then
    printf 'ボード: （まだない）\n'
    return
  fi
  printf 'ボード: %s\n\n' "$b"

  local files=() f count start
  for f in "$b"/*.md; do
    [ -f "$f" ] && files+=("${f##*/}")
  done
  count=${#files[@]}
  start=0
  printf '投稿 %s 件（時刻  送り手 → 宛先  見出し）\n' "$count"
  if [ "$count" -gt 25 ]; then
    start=$((count - 25))
    printf '  （新しい 25 件だけ表示）\n'
  fi
  for f in "${files[@]:$start}"; do
    local p="$b/$f" t from to h
    t="${f%%-*}"
    if [ "${#t}" -eq 6 ]; then
      t="${t:0:2}:${t:2:2}:${t:4:2}"
    fi
    from=$(grep -m1 '^from:' "$p" | sed 's/^from:[[:space:]]*//')
    to=$(grep -m1 '^to:' "$p" | sed 's/^to:[[:space:]]*//')
    h=$(grep -m1 '^#' "$p" | sed 's/^#*[[:space:]]*//')
    printf '  %s  %-16s → %-24s %s\n' "$t" "$from" "$to" "$h"
  done

  local root changes
  root=$(git -C "$b" rev-parse --show-toplevel 2>/dev/null)
  printf '\n作業ツリーの変更（.swarm/ を除く）\n'
  if [ -z "$root" ]; then
    printf '  （git リポジトリではない）\n'
    return
  fi
  changes=$(git -C "$root" status --short --untracked-files=all -- . ':(exclude).swarm' 2>/dev/null)
  if [ -z "$changes" ]; then
    printf '  （変更なし）\n'
    return
  fi
  printf '%s\n' "$changes" | while IFS= read -r line; do
    local st path label lines
    st="${line:0:2}"
    path="${line:3}"
    case "$st" in
      '??') label='新規' ;;
      *D*) label='削除' ;;
      *R*) label='名前変更' ;;
      *A*) label='追加' ;;
      *M*) label='変更' ;;
      *) label="$st" ;;
    esac
    lines=""
    if [ -f "$root/$path" ]; then
      lines="$(wc -l < "$root/$path" | tr -d ' ') 行"
    fi
    printf '  %-8s %-40s %s\n' "$label" "$path" "$lines"
  done
}

if [ "$once" -eq 1 ]; then
  render
  exit 0
fi

while true; do
  out=$(render)
  printf '\033[H\033[2J%s\n' "$out"
  sleep "$interval"
done
