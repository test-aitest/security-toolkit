#!/usr/bin/env bash
# ============================================================
# セキュリティ診断ツールキット — 全ステップ一括実行
# ============================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# タイムスタンプを固定して全ステップで同じ結果ディレクトリを使う
export TIMESTAMP="${TIMESTAMP:-$(date +%Y%m%d_%H%M%S)}"

echo ""
echo "=============================================="
echo "  セキュリティ診断ツールキット"
echo "=============================================="
echo ""
echo "対象: ${TARGET_URL:-http://localhost:3000}"
echo "結果: security-toolkit/results/${TIMESTAMP}/"
echo ""

STEPS=(
  "01-curl-auth-check"
  "02-semgrep-scan"
  "03-promptfoo-llm-test"
  "04-dependency-audit"
  "05-trufflehog-secrets"
  "06-zap-scan"
)

TOTAL=${#STEPS[@]}
CURRENT=0
SUCCEEDED=0
FAILED=0

for step in "${STEPS[@]}"; do
  CURRENT=$((CURRENT + 1))
  echo ""
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo "  [${CURRENT}/${TOTAL}] ${step}"
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

  if [[ -x "${SCRIPT_DIR}/${step}/run.sh" ]]; then
    if "${SCRIPT_DIR}/${step}/run.sh"; then
      SUCCEEDED=$((SUCCEEDED + 1))
    else
      FAILED=$((FAILED + 1))
      echo -e "\033[1;33m[WARN]\033[0m ${step} がエラーで終了しましたが、次のステップに進みます。"
    fi
  else
    echo -e "\033[1;33m[WARN]\033[0m ${step}/run.sh が見つからないかパーミッションがありません。スキップします。"
    FAILED=$((FAILED + 1))
  fi
done

# --- 結果ディレクトリの場所 ---
source "${SCRIPT_DIR}/config.sh"

echo ""
echo "=============================================="
echo "  全ステップ完了"
echo "=============================================="
echo ""
echo "  成功: ${SUCCEEDED}/${TOTAL}"
echo "  失敗: ${FAILED}/${TOTAL}"
echo ""
echo "  結果ディレクトリ: ${RESULTS_DIR}/"
echo ""

# 結果ファイル一覧
if [[ -d "$RESULTS_DIR" ]]; then
  echo "  生成されたレポート:"
  for f in "${RESULTS_DIR}"/*.md; do
    if [[ -f "$f" ]]; then
      echo "    - $(basename "$f")"
    fi
  done
fi

echo ""
