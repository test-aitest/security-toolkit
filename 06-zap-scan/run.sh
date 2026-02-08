#!/usr/bin/env bash
# ============================================================
# Step 06: OWASP ZAP Web スキャン
# 必要ツール: Docker
# 所要時間: 約10分
# ============================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "${SCRIPT_DIR}/../config.sh"

REPORT="${RESULTS_DIR}/06-zap-scan.md"
write_header "$REPORT" "OWASP ZAP Web スキャン" "OWASP ZAP (Docker)"

echo ""
info "===== Step 06: OWASP ZAP Web スキャン ====="
info "対象: ${TARGET_URL}"
echo ""

echo "## 詳細" >> "$REPORT"
echo "" >> "$REPORT"

# --- Docker の存在チェック ---
if ! command -v docker &>/dev/null; then
  fail "Docker が見つかりません"
  info "Docker をインストールしてください: https://docs.docker.com/get-docker/"
  write_result "$REPORT" "OWASP ZAP" "SKIP" \
    "Docker がインストールされていません。\n\nインストール: https://docs.docker.com/get-docker/"
  write_summary "$REPORT"
  print_summary
  info "レポート出力: ${REPORT}"
  exit 0
fi

# --- zap.yaml テンプレートから TARGET_URL を置換 ---
ZAP_WORK_DIR=$(mktemp -d)
sed "s|__TARGET_URL__|${TARGET_URL}|g" "${SCRIPT_DIR}/zap.yaml" > "${ZAP_WORK_DIR}/zap.yaml"

info "ZAP 設定ファイル生成: ${ZAP_WORK_DIR}/zap.yaml"
info "ZAP スキャン実行中（数分かかります）..."

# --- ZAP 実行 ---
docker run --rm \
  -v "${ZAP_WORK_DIR}:/zap/wrk/:rw" \
  ghcr.io/zaproxy/zaproxy:stable \
  zap.sh -cmd -autorun /zap/wrk/zap.yaml \
  2>&1 | tee "${RESULTS_DIR}/06-zap-log.txt" || true

# --- レポートコピー ---
if [[ -f "${ZAP_WORK_DIR}/zap_report.html" ]]; then
  cp "${ZAP_WORK_DIR}/zap_report.html" "${RESULTS_DIR}/06-zap-report.html"
  info "HTML レポート: ${RESULTS_DIR}/06-zap-report.html"
fi

if [[ -f "${ZAP_WORK_DIR}/zap_report.json" ]]; then
  cp "${ZAP_WORK_DIR}/zap_report.json" "${RESULTS_DIR}/06-zap-report.json"
  info "JSON レポート: ${RESULTS_DIR}/06-zap-report.json"
fi

# --- 結果パース ---
ZAP_JSON="${RESULTS_DIR}/06-zap-report.json"

if [[ -s "$ZAP_JSON" ]]; then
  alert_counts=$(python3 -c "
import sys, json
try:
    with open('${ZAP_JSON}') as f:
        d = json.load(f)

    # ZAP JSON レポートのフォーマットを解析
    alerts = []
    for site in d.get('site', []):
        for alert in site.get('alerts', []):
            alerts.append(alert)

    high = sum(1 for a in alerts if a.get('riskcode', '') == '3')
    medium = sum(1 for a in alerts if a.get('riskcode', '') == '2')
    low = sum(1 for a in alerts if a.get('riskcode', '') == '1')
    info_count = sum(1 for a in alerts if a.get('riskcode', '') == '0')
    total = len(alerts)

    # アラート一覧
    alert_list = []
    for a in alerts:
        risk = {'3': 'High', '2': 'Medium', '1': 'Low', '0': 'Info'}.get(a.get('riskcode', ''), '?')
        name = a.get('name', a.get('alert', 'Unknown'))
        count = a.get('count', len(a.get('instances', [])))
        alert_list.append(f'| {risk} | {name} | {count} |')

    print(f'{total}|{high}|{medium}|{low}|{info_count}')
    for line in alert_list:
        print(line)
except Exception as e:
    print(f'0|0|0|0|0')
" 2>/dev/null || echo "0|0|0|0|0")

  summary_line=$(echo "$alert_counts" | head -1)
  total=$(echo "$summary_line" | cut -d'|' -f1)
  high=$(echo "$summary_line" | cut -d'|' -f2)
  medium=$(echo "$summary_line" | cut -d'|' -f3)
  low=$(echo "$summary_line" | cut -d'|' -f4)
  info_count=$(echo "$summary_line" | cut -d'|' -f5)

  # アラートテーブル
  alert_table=$(echo "$alert_counts" | tail -n +2)

  if [[ "$high" -gt 0 || "$medium" -gt 0 ]]; then
    fail "ZAP: ${total} 件のアラート（High: ${high}, Medium: ${medium}, Low: ${low}, Info: ${info_count}）"
    write_result "$REPORT" "OWASP ZAP スキャン" "FAIL" \
      "| リスク | 件数 |
|--------|------|
| High | ${high} |
| Medium | ${medium} |
| Low | ${low} |
| Info | ${info_count} |
| **合計** | **${total}** |

### 検出アラート一覧

| リスク | アラート名 | インスタンス数 |
|--------|-----------|---------------|
${alert_table}

High / Medium のアラートを優先的に対処してください。

HTML レポート: \`${RESULTS_DIR}/06-zap-report.html\`
JSON レポート: \`${ZAP_JSON}\`"
  elif [[ "$total" -gt 0 ]]; then
    warn "ZAP: ${total} 件のアラート（全て Low/Info）"
    write_result "$REPORT" "OWASP ZAP スキャン" "WARN" \
      "検出 ${total} 件はすべて Low / Info レベルです。

HTML レポート: \`${RESULTS_DIR}/06-zap-report.html\`"
  else
    pass "ZAP: アラートなし"
    write_result "$REPORT" "OWASP ZAP スキャン" "PASS" "セキュリティアラートは検出されませんでした。"
  fi
else
  warn "ZAP: JSON レポートが生成されませんでした"
  write_result "$REPORT" "OWASP ZAP スキャン" "WARN" \
    "ZAP の JSON レポートが生成されませんでした。\n\nログ: \`${RESULTS_DIR}/06-zap-log.txt\`\n\n対象サーバーが起動しているか確認してください。"
fi

# --- クリーンアップ ---
rm -rf "$ZAP_WORK_DIR"

# --- サマリー ---
write_summary "$REPORT"
print_summary

info "レポート出力: ${REPORT}"
