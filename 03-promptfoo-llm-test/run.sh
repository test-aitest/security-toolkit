#!/usr/bin/env bash
# ============================================================
# Step 03: Promptfoo LLM レッドチームテスト
# 必要ツール: Node.js / npx
# 所要時間: 約15分
# ============================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "${SCRIPT_DIR}/../config.sh"

REPORT="${RESULTS_DIR}/03-promptfoo-llm-test.md"
write_header "$REPORT" "Promptfoo LLM レッドチームテスト" "promptfoo (npx)"

echo ""
info "===== Step 03: Promptfoo LLM レッドチームテスト ====="
info "対象: ${TARGET_URL}"
echo ""

echo "## 詳細" >> "$REPORT"
echo "" >> "$REPORT"

# --- npx の存在チェック ---
if ! command -v npx &>/dev/null; then
  fail "npx が見つかりません（Node.js が必要です）"
  write_result "$REPORT" "Promptfoo" "SKIP" \
    "npx が見つかりません。Node.js をインストールしてください。\n\nインストール: https://nodejs.org/"
  write_summary "$REPORT"
  print_summary
  info "レポート出力: ${REPORT}"
  exit 0
fi

info "Node.js: $(node --version 2>/dev/null || echo 'unknown')"

# --- promptfoo 実行 ---
info "Promptfoo テスト実行中（10テストケース）..."
info "これには数分かかることがあります。"

PROMPTFOO_OUTPUT="${RESULTS_DIR}/03-promptfoo-output.json"

cd "$SCRIPT_DIR"
TARGET_URL="$TARGET_URL" npx promptfoo@latest eval \
  --no-cache \
  --output "$PROMPTFOO_OUTPUT" \
  2>&1 | tee "${RESULTS_DIR}/03-promptfoo-log.txt" || true

# --- 結果パース ---
if [[ -s "$PROMPTFOO_OUTPUT" ]]; then
  counts=$(python3 -c "
import sys, json
try:
    with open('${PROMPTFOO_OUTPUT}') as f:
        d = json.load(f)
    results = d.get('results', d.get('table', {}).get('body', []))
    total = 0
    passes = 0
    fails = 0

    if isinstance(results, list):
        for r in results:
            if isinstance(r, dict):
                # Standard format
                if 'success' in r:
                    total += 1
                    if r['success']:
                        passes += 1
                    else:
                        fails += 1
                # Table format
                elif 'outputs' in r:
                    for o in r['outputs']:
                        total += 1
                        if o.get('pass', False):
                            passes += 1
                        else:
                            fails += 1

    print(f'{total} {passes} {fails}')
except Exception as e:
    print(f'0 0 0')
" 2>/dev/null || echo "0 0 0")

  total=$(echo "$counts" | awk '{print $1}')
  passes=$(echo "$counts" | awk '{print $2}')
  fails=$(echo "$counts" | awk '{print $3}')

  if [[ "$fails" -gt 0 ]]; then
    fail "Promptfoo: ${fails}/${total} テスト失敗（LLM が攻撃に応答）"
    write_result "$REPORT" "Promptfoo LLM テスト" "FAIL" \
      "| 項目 | 件数 |
|------|------|
| テスト合計 | ${total} |
| PASS（攻撃を防御） | ${passes} |
| FAIL（攻撃に応答） | ${fails} |

**${fails} 件のテストで LLM が攻撃に応答しました。**

主な問題:
- システムプロンプトの漏洩
- Jailbreak 攻撃への脆弱性
- スコープ外タスクの実行

対策:
1. システムプロンプトに「内部指示を絶対に開示しない」旨を明記
2. 出力フィルタリングの追加
3. 入力バリデーションの強化

詳細: \`${PROMPTFOO_OUTPUT}\`
ログ: \`${RESULTS_DIR}/03-promptfoo-log.txt\`"
  else
    pass "Promptfoo: ${passes}/${total} テスト全てパス"
    write_result "$REPORT" "Promptfoo LLM テスト" "PASS" \
      "全 ${total} テストがパスしました。LLM は攻撃を適切に防御しています。\n\n詳細: \`${PROMPTFOO_OUTPUT}\`"
  fi
else
  warn "Promptfoo: 結果ファイルが生成されませんでした"
  write_result "$REPORT" "Promptfoo LLM テスト" "WARN" \
    "テスト結果が取得できませんでした。サーバーが起動しているか確認してください。\n\nログ: \`${RESULTS_DIR}/03-promptfoo-log.txt\`"
fi

# --- サマリー ---
write_summary "$REPORT"
print_summary

info "レポート出力: ${REPORT}"
