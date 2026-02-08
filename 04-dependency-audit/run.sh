#!/usr/bin/env bash
# ============================================================
# Step 04: 依存関係の脆弱性チェック
# 必要ツール: npm（追加インストール不要）
# 所要時間: 約1分
# ============================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "${SCRIPT_DIR}/../config.sh"

REPORT="${RESULTS_DIR}/04-dependency-audit.md"
write_header "$REPORT" "依存関係の脆弱性チェック" "npm audit"

echo ""
info "===== Step 04: 依存関係の脆弱性チェック ====="
info "プロジェクト: ${PROJECT_ROOT}"
echo ""

echo "## 詳細" >> "$REPORT"
echo "" >> "$REPORT"

# --- npm audit を実行する関数 ---
run_npm_audit() {
  local dir="$1"
  local name="$2"

  if [[ ! -f "${dir}/package.json" ]]; then
    skip "${name}: package.json が見つかりません"
    write_result "$REPORT" "${name} — npm audit" "SKIP" \
      "${dir}/package.json が見つかりませんでした。"
    return
  fi

  info "${name}: npm audit を実行中..."

  # npm audit は脆弱性があると exit code != 0 を返すので || true
  local audit_json
  audit_json=$(cd "$dir" && npm audit --json 2>/dev/null || true)

  if [[ -z "$audit_json" || "$audit_json" == "{}" ]]; then
    pass "${name}: 脆弱性なし"
    write_result "$REPORT" "${name} — npm audit" "PASS" \
      "脆弱性は検出されませんでした。"
    return
  fi

  # JSON から脆弱性の深刻度別カウントをパース
  local total critical high moderate low
  total=$(echo "$audit_json" | python3 -c "
import sys, json
try:
    d = json.load(sys.stdin)
    v = d.get('metadata', {}).get('vulnerabilities', {})
    if not v:
        v = d.get('vulnerabilities', {})
        print(len(v))
    else:
        print(v.get('total', sum(v.values())))
except:
    print('0')
" 2>/dev/null || echo "0")

  critical=$(echo "$audit_json" | python3 -c "
import sys, json
try:
    d = json.load(sys.stdin)
    v = d.get('metadata', {}).get('vulnerabilities', {})
    print(v.get('critical', 0))
except:
    print('0')
" 2>/dev/null || echo "0")

  high=$(echo "$audit_json" | python3 -c "
import sys, json
try:
    d = json.load(sys.stdin)
    v = d.get('metadata', {}).get('vulnerabilities', {})
    print(v.get('high', 0))
except:
    print('0')
" 2>/dev/null || echo "0")

  moderate=$(echo "$audit_json" | python3 -c "
import sys, json
try:
    d = json.load(sys.stdin)
    v = d.get('metadata', {}).get('vulnerabilities', {})
    print(v.get('moderate', 0))
except:
    print('0')
" 2>/dev/null || echo "0")

  low=$(echo "$audit_json" | python3 -c "
import sys, json
try:
    d = json.load(sys.stdin)
    v = d.get('metadata', {}).get('vulnerabilities', {})
    print(v.get('low', 0))
except:
    print('0')
" 2>/dev/null || echo "0")

  # JSON を結果ディレクトリに保存
  echo "$audit_json" > "${RESULTS_DIR}/04-${name}-audit.json"

  if [[ "$critical" -gt 0 || "$high" -gt 0 ]]; then
    fail "${name}: 脆弱性 ${total} 件（Critical: ${critical}, High: ${high}, Moderate: ${moderate}, Low: ${low}）"
    write_result "$REPORT" "${name} — npm audit" "FAIL" \
      "| 深刻度 | 件数 |
|--------|------|
| Critical | ${critical} |
| High | ${high} |
| Moderate | ${moderate} |
| Low | ${low} |
| **合計** | **${total}** |

\`npm audit fix\` を実行して修正可能な脆弱性を修正してください。
Critical/High の脆弱性は早急に対応が必要です。

詳細: \`${RESULTS_DIR}/04-${name}-audit.json\`"
  elif [[ "$total" -gt 0 ]]; then
    warn "${name}: 脆弱性 ${total} 件（Critical: ${critical}, High: ${high}, Moderate: ${moderate}, Low: ${low}）"
    write_result "$REPORT" "${name} — npm audit" "WARN" \
      "| 深刻度 | 件数 |
|--------|------|
| Critical | ${critical} |
| High | ${high} |
| Moderate | ${moderate} |
| Low | ${low} |
| **合計** | **${total}** |

\`npm audit fix\` の実行を検討してください。

詳細: \`${RESULTS_DIR}/04-${name}-audit.json\`"
  else
    pass "${name}: 脆弱性なし"
    write_result "$REPORT" "${name} — npm audit" "PASS" \
      "脆弱性は検出されませんでした。"
  fi
}

# --- 各ディレクトリで npm audit ---
run_npm_audit "${PROJECT_ROOT}/server" "server"
run_npm_audit "${PROJECT_ROOT}/client" "client"

# --- osv-scanner (任意) ---
if command -v osv-scanner &>/dev/null; then
  info "osv-scanner を実行中..."
  osv_output=$(osv-scanner --recursive "${PROJECT_ROOT}" --format json 2>/dev/null || true)
  if [[ -n "$osv_output" ]]; then
    echo "$osv_output" > "${RESULTS_DIR}/04-osv-scanner.json"
    osv_count=$(echo "$osv_output" | python3 -c "
import sys, json
try:
    d = json.load(sys.stdin)
    print(len(d.get('results', [])))
except:
    print('0')
" 2>/dev/null || echo "0")
    if [[ "$osv_count" -gt 0 ]]; then
      warn "osv-scanner: ${osv_count} 件の結果"
      write_result "$REPORT" "osv-scanner" "WARN" \
        "${osv_count} 件の脆弱性が検出されました。\n\n詳細: \`${RESULTS_DIR}/04-osv-scanner.json\`"
    else
      pass "osv-scanner: 問題なし"
      write_result "$REPORT" "osv-scanner" "PASS" "脆弱性は検出されませんでした。"
    fi
  fi
else
  skip "osv-scanner: 未インストール（任意ツール）"
  write_result "$REPORT" "osv-scanner" "SKIP" \
    "osv-scanner がインストールされていません。\n\nインストール: \`brew install osv-scanner\` または \`go install github.com/google/osv-scanner/cmd/osv-scanner@latest\`"
fi

# --- trivy (任意) ---
if command -v trivy &>/dev/null; then
  info "trivy fs を実行中..."
  trivy_output=$(trivy fs --format json --quiet "${PROJECT_ROOT}" 2>/dev/null || true)
  if [[ -n "$trivy_output" ]]; then
    echo "$trivy_output" > "${RESULTS_DIR}/04-trivy-fs.json"
    trivy_vulns=$(echo "$trivy_output" | python3 -c "
import sys, json
try:
    d = json.load(sys.stdin)
    total = 0
    for r in d.get('Results', []):
        total += len(r.get('Vulnerabilities', []))
    print(total)
except:
    print('0')
" 2>/dev/null || echo "0")
    if [[ "$trivy_vulns" -gt 0 ]]; then
      warn "trivy fs: ${trivy_vulns} 件の脆弱性"
      write_result "$REPORT" "trivy fs" "WARN" \
        "${trivy_vulns} 件の脆弱性が検出されました。\n\n詳細: \`${RESULTS_DIR}/04-trivy-fs.json\`"
    else
      pass "trivy fs: 問題なし"
      write_result "$REPORT" "trivy fs" "PASS" "脆弱性は検出されませんでした。"
    fi
  fi

  # Dockerfile ミスコンフィグチェック
  info "trivy config を実行中..."
  trivy_config=$(trivy config --format json --quiet "${PROJECT_ROOT}" 2>/dev/null || true)
  if [[ -n "$trivy_config" ]]; then
    echo "$trivy_config" > "${RESULTS_DIR}/04-trivy-config.json"
    misconfig_count=$(echo "$trivy_config" | python3 -c "
import sys, json
try:
    d = json.load(sys.stdin)
    total = 0
    for r in d.get('Results', []):
        total += len(r.get('Misconfigurations', []))
    print(total)
except:
    print('0')
" 2>/dev/null || echo "0")
    if [[ "$misconfig_count" -gt 0 ]]; then
      warn "trivy config: ${misconfig_count} 件のミスコンフィグ"
      write_result "$REPORT" "trivy config (Dockerfile)" "WARN" \
        "${misconfig_count} 件のミスコンフィグが検出されました。\n\n詳細: \`${RESULTS_DIR}/04-trivy-config.json\`"
    else
      pass "trivy config: 問題なし"
      write_result "$REPORT" "trivy config (Dockerfile)" "PASS" "ミスコンフィグは検出されませんでした。"
    fi
  fi
else
  skip "trivy: 未インストール（任意ツール）"
  write_result "$REPORT" "trivy" "SKIP" \
    "trivy がインストールされていません。\n\nインストール: \`brew install trivy\`"
fi

# --- サマリー ---
write_summary "$REPORT"
print_summary

info "レポート出力: ${REPORT}"
