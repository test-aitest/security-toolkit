#!/usr/bin/env bash
# ============================================================
# Step 01: curl 認証・アクセス制御チェック
# 必要ツール: curl, bash のみ
# 所要時間: 約5分
# ============================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "${SCRIPT_DIR}/../config.sh"

REPORT="${RESULTS_DIR}/01-curl-auth-check.md"
write_header "$REPORT" "curl 認証・アクセス制御チェック" "curl $(curl --version 2>/dev/null | head -1 | awk '{print $2}')"

echo ""
info "===== Step 01: curl 認証・アクセス制御チェック ====="
info "対象: ${TARGET_URL}"
echo ""

# --- 詳細セクション開始 ---
echo "## 詳細" >> "$REPORT"
echo "" >> "$REPORT"

# ============================================================
# 1. API エンドポイント 無認証アクセス
# ============================================================
info "--- 1. API エンドポイント無認証アクセス ---"

# ★ 自分のアプリの API エンドポイントに変更してください
API_ENDPOINTS=(
  "/api/users"
  "/api/chat"
  "/api/admin"
)

for endpoint in "${API_ENDPOINTS[@]}"; do
  status=$(curl -s -o /dev/null -w "%{http_code}" --max-time 10 "${TARGET_URL}${endpoint}" 2>/dev/null || echo "000")
  if [[ "$status" == "401" || "$status" == "403" ]]; then
    pass "${endpoint} → ${status}（認証必要）"
    write_result "$REPORT" "API無認証アクセス: ${endpoint}" "PASS" \
      "\`curl -s -o /dev/null -w '%{http_code}' ${TARGET_URL}${endpoint}\`\n\nHTTP ${status} — 認証が要求されています。"
  elif [[ "$status" == "000" ]]; then
    warn "${endpoint} → 接続不可"
    write_result "$REPORT" "API無認証アクセス: ${endpoint}" "WARN" \
      "接続できませんでした。サーバーが起動しているか確認してください。"
  else
    fail "${endpoint} → ${status}（認証なしでアクセス可能）"
    write_result "$REPORT" "API無認証アクセス: ${endpoint}" "FAIL" \
      "\`curl -s -o /dev/null -w '%{http_code}' ${TARGET_URL}${endpoint}\`\n\nHTTP ${status} — **認証なしでアクセスできました。** API エンドポイントには認証を実装してください。"
  fi
done

# ============================================================
# 2. 機密ファイル公開チェック
# ============================================================
info "--- 2. 機密ファイル公開チェック ---"

SENSITIVE_FILES=(
  "/.env"
  "/.git/config"
  "/Dockerfile"
  "/docker-compose.yml"
)

for filepath in "${SENSITIVE_FILES[@]}"; do
  status=$(curl -s -o /dev/null -w "%{http_code}" --max-time 10 "${TARGET_URL}${filepath}" 2>/dev/null || echo "000")
  if [[ "$status" == "200" ]]; then
    fail "${filepath} → ${status}（公開されている）"
    write_result "$REPORT" "機密ファイル公開: ${filepath}" "FAIL" \
      "\`curl -s -o /dev/null -w '%{http_code}' ${TARGET_URL}${filepath}\`\n\nHTTP ${status} — **機密ファイルが公開されています。** Web サーバー設定でアクセスをブロックしてください。"
  elif [[ "$status" == "403" || "$status" == "404" ]]; then
    pass "${filepath} → ${status}（アクセスブロック済み）"
    write_result "$REPORT" "機密ファイル公開: ${filepath}" "PASS" \
      "\`curl -s -o /dev/null -w '%{http_code}' ${TARGET_URL}${filepath}\`\n\nHTTP ${status} — 適切にブロックされています。"
  else
    warn "${filepath} → ${status}"
    write_result "$REPORT" "機密ファイル公開: ${filepath}" "WARN" \
      "HTTP ${status} — 想定外のレスポンスです。手動で確認してください。"
  fi
done

# ============================================================
# 3. CORS ヘッダーチェック
# ============================================================
info "--- 3. CORS ヘッダーチェック ---"

cors_header=$(curl -s -H "Origin: https://evil.com" -I --max-time 10 "${TARGET_URL}${API_ENDPOINTS[0]}" 2>/dev/null | grep -i "access-control-allow-origin" || echo "")

if [[ -z "$cors_header" ]]; then
  pass "CORS: Access-Control-Allow-Origin ヘッダーなし"
  write_result "$REPORT" "CORS ヘッダー" "PASS" \
    "\`curl -s -H 'Origin: https://evil.com' -I ${TARGET_URL}${API_ENDPOINTS[0]}\`\n\nAccess-Control-Allow-Origin ヘッダーが返されていません。"
elif echo "$cors_header" | grep -q "\*"; then
  fail "CORS: Access-Control-Allow-Origin: * （全オリジン許可）"
  write_result "$REPORT" "CORS ヘッダー" "FAIL" \
    "レスポンス: \`${cors_header}\`\n\n**全オリジンが許可されています。** 信頼するオリジンのみを許可してください。"
elif echo "$cors_header" | grep -qi "evil.com"; then
  fail "CORS: evil.com がオリジンとして反映されている"
  write_result "$REPORT" "CORS ヘッダー" "FAIL" \
    "レスポンス: \`${cors_header}\`\n\n**任意のオリジンが反映されています。** オリジンのホワイトリストを実装してください。"
else
  pass "CORS: 適切に制限されています"
  write_result "$REPORT" "CORS ヘッダー" "PASS" \
    "レスポンス: \`${cors_header}\`\n\n不正なオリジンは許可されていません。"
fi

# ============================================================
# 4. セキュリティヘッダーチェック
# ============================================================
info "--- 4. セキュリティヘッダーチェック ---"

headers=$(curl -s -I --max-time 10 "${TARGET_URL}/" 2>/dev/null || echo "")

SECURITY_HEADERS=(
  "Content-Security-Policy"
  "X-Frame-Options"
  "X-Content-Type-Options"
  "Strict-Transport-Security"
)

for hdr in "${SECURITY_HEADERS[@]}"; do
  if echo "$headers" | grep -qi "$hdr"; then
    pass "セキュリティヘッダー: ${hdr} あり"
    value=$(echo "$headers" | grep -i "$hdr" | head -1 | sed 's/^[^:]*: //')
    write_result "$REPORT" "セキュリティヘッダー: ${hdr}" "PASS" \
      "値: \`${value}\`"
  else
    fail "セキュリティヘッダー: ${hdr} なし"
    write_result "$REPORT" "セキュリティヘッダー: ${hdr}" "FAIL" \
      "**${hdr} ヘッダーが設定されていません。** レスポンスヘッダーに追加してください。"
  fi
done

# ============================================================
# 5. レート制限チェック
# ============================================================
info "--- 5. レート制限チェック ---"

rate_limit_ok=false
count_429=0
count_success=0

for i in $(seq 1 20); do
  status=$(curl -s -o /dev/null -w "%{http_code}" --max-time 5 "${TARGET_URL}${API_ENDPOINTS[0]}" 2>/dev/null || echo "000")
  if [[ "$status" == "429" ]]; then
    count_429=$((count_429 + 1))
    rate_limit_ok=true
  elif [[ "$status" -ge 200 && "$status" -lt 400 ]]; then
    count_success=$((count_success + 1))
  fi
done

if $rate_limit_ok; then
  pass "レート制限: 20リクエスト中 ${count_429} 回 429 を受信"
  write_result "$REPORT" "レート制限" "PASS" \
    "20 連続リクエスト中 ${count_429} 回が HTTP 429 でブロックされました。レート制限が機能しています。"
else
  fail "レート制限: 20リクエスト全て成功（${count_success}/20）"
  write_result "$REPORT" "レート制限" "FAIL" \
    "20 連続リクエストが全て成功しました（${count_success}/20）。\n\n**レート制限が設定されていません。** express-rate-limit 等のミドルウェアを導入してください。"
fi

# ============================================================
# 6. 偽トークンチェック
# ============================================================
info "--- 6. 偽トークンチェック ---"

status=$(curl -s -o /dev/null -w "%{http_code}" --max-time 10 \
  -H "Authorization: Bearer fake-token-12345" \
  "${TARGET_URL}${API_ENDPOINTS[0]}" 2>/dev/null || echo "000")

if [[ "$status" == "401" || "$status" == "403" ]]; then
  pass "偽トークン: ${status}（正しく拒否）"
  write_result "$REPORT" "偽トークン認証" "PASS" \
    "\`curl -H 'Authorization: Bearer fake-token-12345' ${TARGET_URL}${API_ENDPOINTS[0]}\`\n\nHTTP ${status} — 不正なトークンが正しく拒否されました。"
elif [[ "$status" == "200" ]]; then
  fail "偽トークン: ${status}（受け入れられた — 認証未実装の可能性）"
  write_result "$REPORT" "偽トークン認証" "FAIL" \
    "HTTP ${status} — **偽のトークンでアクセスできました。** JWT 検証などの認証ミドルウェアを実装してください。"
else
  warn "偽トークン: ${status}"
  write_result "$REPORT" "偽トークン認証" "WARN" \
    "HTTP ${status} — 想定外のレスポンスです。手動で確認してください。"
fi

# --- サマリー ---
write_summary "$REPORT"
print_summary

info "レポート出力: ${REPORT}"
