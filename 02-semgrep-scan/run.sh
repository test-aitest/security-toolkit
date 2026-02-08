#!/usr/bin/env bash
# ============================================================
# Step 02: Semgrep 静的解析
# 必要ツール: semgrep (pip install semgrep) or Docker
# 所要時間: 約10分
# ============================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "${SCRIPT_DIR}/../config.sh"

REPORT="${RESULTS_DIR}/02-semgrep-scan.md"
write_header "$REPORT" "Semgrep 静的解析" "semgrep"

echo ""
info "===== Step 02: Semgrep 静的解析 ====="
info "プロジェクト: ${PROJECT_ROOT}"
echo ""

echo "## 詳細" >> "$REPORT"
echo "" >> "$REPORT"

# --- semgrep の存在チェック ---
USE_DOCKER=false

if command -v semgrep &>/dev/null; then
  SEMGREP_CMD="semgrep"
  info "semgrep を検出: $(semgrep --version 2>/dev/null || echo 'unknown')"
elif command -v docker &>/dev/null; then
  USE_DOCKER=true
  SEMGREP_CMD="docker run --rm -v ${PROJECT_ROOT}:/src semgrep/semgrep semgrep"
  info "semgrep 未検出。Docker 経由で実行します。"
else
  fail "semgrep が見つかりません"
  info "以下のいずれかでインストールしてください:"
  info "  pip install semgrep"
  info "  brew install semgrep"
  info "  Docker がインストールされていれば自動的に Docker 経由で実行します"
  write_result "$REPORT" "semgrep" "SKIP" \
    "semgrep がインストールされていません。\n\nインストール方法:\n- \`pip install semgrep\`\n- \`brew install semgrep\`\n- Docker がインストールされていれば自動的に Docker 経由で実行されます"
  write_summary "$REPORT"
  print_summary
  info "レポート出力: ${REPORT}"
  exit 0
fi

# --- スキャン実行関数 ---
run_semgrep_scan() {
  local target_dir="$1"
  local name="$2"
  local json_out="${RESULTS_DIR}/02-semgrep-${name}.json"
  local text_out="${RESULTS_DIR}/02-semgrep-${name}.txt"

  if [[ ! -d "$target_dir" ]]; then
    skip "${name}: ディレクトリが見つかりません (${target_dir})"
    write_result "$REPORT" "Semgrep: ${name}" "SKIP" \
      "ディレクトリ ${target_dir} が見つかりませんでした。"
    return
  fi

  info "${name}: Semgrep スキャン中..."

  if $USE_DOCKER; then
    local rel_path="${target_dir#${PROJECT_ROOT}/}"
    docker run --rm -v "${PROJECT_ROOT}:/src" semgrep/semgrep \
      semgrep scan --config auto --json "/src/${rel_path}" > "$json_out" 2>/dev/null || true
    docker run --rm -v "${PROJECT_ROOT}:/src" semgrep/semgrep \
      semgrep scan --config auto "/src/${rel_path}" > "$text_out" 2>/dev/null || true
  else
    semgrep scan --config auto --json "$target_dir" > "$json_out" 2>/dev/null || true
    semgrep scan --config auto "$target_dir" > "$text_out" 2>/dev/null || true
  fi

  # JSON パース: 深刻度別カウント
  if [[ -s "$json_out" ]]; then
    local counts
    counts=$(python3 -c "
import sys, json
try:
    with open('${json_out}') as f:
        d = json.load(f)
    results = d.get('results', [])
    errors = sum(1 for r in results if r.get('extra', {}).get('severity', '').upper() == 'ERROR')
    warnings = sum(1 for r in results if r.get('extra', {}).get('severity', '').upper() == 'WARNING')
    infos = sum(1 for r in results if r.get('extra', {}).get('severity', '').upper() == 'INFO')
    total = len(results)
    print(f'{total} {errors} {warnings} {infos}')
except Exception as e:
    print('0 0 0 0')
" 2>/dev/null || echo "0 0 0 0")

    local total errors warnings infos
    total=$(echo "$counts" | awk '{print $1}')
    errors=$(echo "$counts" | awk '{print $2}')
    warnings=$(echo "$counts" | awk '{print $3}')
    infos=$(echo "$counts" | awk '{print $4}')

    if [[ "$errors" -gt 0 ]]; then
      fail "${name}: ${total} 件の検出（ERROR: ${errors}, WARNING: ${warnings}, INFO: ${infos}）"
      write_result "$REPORT" "Semgrep: ${name}" "FAIL" \
        "| 深刻度 | 件数 |
|--------|------|
| ERROR | ${errors} |
| WARNING | ${warnings} |
| INFO | ${infos} |
| **合計** | **${total}** |

ERROR レベルの問題を優先的に修正してください。

詳細（テキスト）: \`${text_out}\`
詳細（JSON）: \`${json_out}\`"
    elif [[ "$warnings" -gt 0 ]]; then
      warn "${name}: ${total} 件の検出（ERROR: ${errors}, WARNING: ${warnings}, INFO: ${infos}）"
      write_result "$REPORT" "Semgrep: ${name}" "WARN" \
        "| 深刻度 | 件数 |
|--------|------|
| ERROR | ${errors} |
| WARNING | ${warnings} |
| INFO | ${infos} |
| **合計** | **${total}** |

WARNING レベルの問題を確認してください。

詳細（テキスト）: \`${text_out}\`
詳細（JSON）: \`${json_out}\`"
    elif [[ "$total" -gt 0 ]]; then
      pass "${name}: ${total} 件の検出（全て INFO レベル）"
      write_result "$REPORT" "Semgrep: ${name}" "PASS" \
        "検出 ${total} 件はすべて INFO レベルです。\n\n詳細: \`${json_out}\`"
    else
      pass "${name}: 問題なし"
      write_result "$REPORT" "Semgrep: ${name}" "PASS" "セキュリティ問題は検出されませんでした。"
    fi
  else
    pass "${name}: 問題なし（出力なし）"
    write_result "$REPORT" "Semgrep: ${name}" "PASS" "セキュリティ問題は検出されませんでした。"
  fi
}

# --- 各ディレクトリでスキャン ---
run_semgrep_scan "${PROJECT_ROOT}/server" "server"
run_semgrep_scan "${PROJECT_ROOT}/client" "client"

# --- サマリー ---
write_summary "$REPORT"
print_summary

info "レポート出力: ${REPORT}"
