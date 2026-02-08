#!/usr/bin/env bash
# ============================================================
# セキュリティ診断ツールキット — 共有設定
# 全スクリプトが source して使う共通の変数・関数
# ============================================================

# --- 環境変数（外部から上書き可能） ---
TARGET_URL="${TARGET_URL:-http://localhost:3000}"
PROJECT_ROOT="${PROJECT_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

# --- 結果出力先（タイムスタンプ付き） ---
TIMESTAMP="${TIMESTAMP:-$(date +%Y%m%d_%H%M%S)}"
RESULTS_DIR="${PROJECT_ROOT}/security-toolkit/results/${TIMESTAMP}"
mkdir -p "$RESULTS_DIR"

# --- カウンター ---
PASS_COUNT=0
FAIL_COUNT=0
WARN_COUNT=0
SKIP_COUNT=0

# --- カラー出力 ---
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

pass() {
  PASS_COUNT=$((PASS_COUNT + 1))
  echo -e "${GREEN}[PASS]${NC} $1"
}

fail() {
  FAIL_COUNT=$((FAIL_COUNT + 1))
  echo -e "${RED}[FAIL]${NC} $1"
}

warn() {
  WARN_COUNT=$((WARN_COUNT + 1))
  echo -e "${YELLOW}[WARN]${NC} $1"
}

info() {
  echo -e "${BLUE}[INFO]${NC} $1"
}

skip() {
  SKIP_COUNT=$((SKIP_COUNT + 1))
  echo -e "${CYAN}[SKIP]${NC} $1"
}

# --- マークダウンレポート生成 ---
write_header() {
  local file="$1"
  local title="$2"
  local tool="${3:-N/A}"
  cat > "$file" <<EOF
# ${title} 診断結果

| 項目 | 値 |
|------|-----|
| **実行日時** | $(date '+%Y-%m-%d %H:%M:%S') |
| **対象** | ${TARGET_URL} |
| **ツール** | ${tool} |

---

EOF
}

write_summary() {
  local file="$1"
  cat >> "$file" <<EOF

## サマリー

| 判定 | 件数 |
|------|------|
| PASS | ${PASS_COUNT} |
| FAIL | ${FAIL_COUNT} |
| WARN | ${WARN_COUNT} |
| SKIP | ${SKIP_COUNT} |

---

EOF
}

write_result() {
  local file="$1"
  local check_name="$2"
  local result="$3"   # PASS / FAIL / WARN / SKIP
  local detail="$4"

  local emoji=""
  case "$result" in
    PASS) emoji="✅" ;;
    FAIL) emoji="❌" ;;
    WARN) emoji="⚠️" ;;
    SKIP) emoji="⏭️" ;;
  esac

  cat >> "$file" <<EOF
### ${emoji} ${check_name} — **${result}**

${detail}

EOF
}

# --- ツール存在チェック ---
check_command() {
  local cmd="$1"
  local install_hint="$2"
  if ! command -v "$cmd" &>/dev/null; then
    warn "${cmd} が見つかりません"
    info "インストール方法: ${install_hint}"
    return 1
  fi
  return 0
}

# --- 完了メッセージ ---
print_summary() {
  echo ""
  echo "=============================="
  echo -e "  ${GREEN}PASS: ${PASS_COUNT}${NC}  ${RED}FAIL: ${FAIL_COUNT}${NC}  ${YELLOW}WARN: ${WARN_COUNT}${NC}  ${CYAN}SKIP: ${SKIP_COUNT}${NC}"
  echo "=============================="
  echo ""
}
