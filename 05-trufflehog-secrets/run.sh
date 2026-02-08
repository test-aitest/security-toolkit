#!/usr/bin/env bash
# ============================================================
# Step 05: TruffleHog 秘密情報スキャン
# 必要ツール: trufflehog (brew install trufflehog) or Docker
# 所要時間: 約5分
# ============================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "${SCRIPT_DIR}/../config.sh"

REPORT="${RESULTS_DIR}/05-trufflehog-secrets.md"
write_header "$REPORT" "TruffleHog 秘密情報スキャン" "trufflehog"

echo ""
info "===== Step 05: TruffleHog 秘密情報スキャン ====="
info "プロジェクト: ${PROJECT_ROOT}"
echo ""

echo "## 詳細" >> "$REPORT"
echo "" >> "$REPORT"

# --- trufflehog の存在チェック ---
USE_DOCKER=false

if command -v trufflehog &>/dev/null; then
  TRUFFLEHOG_CMD="trufflehog"
  info "trufflehog を検出: $(trufflehog --version 2>/dev/null || echo 'unknown')"
elif command -v docker &>/dev/null; then
  USE_DOCKER=true
  info "trufflehog 未検出。Docker 経由で実行します。"
else
  fail "trufflehog が見つかりません"
  info "以下のいずれかでインストールしてください:"
  info "  brew install trufflehog"
  info "  Docker がインストールされていれば自動的に Docker 経由で実行します"
  write_result "$REPORT" "trufflehog" "SKIP" \
    "trufflehog がインストールされていません。\n\nインストール方法:\n- \`brew install trufflehog\`\n- Docker がインストールされていれば自動的に Docker 経由で実行されます"
  write_summary "$REPORT"
  print_summary
  info "レポート出力: ${REPORT}"
  exit 0
fi

# ============================================================
# 1. Git 履歴スキャン
# ============================================================
info "--- 1. Git 履歴スキャン ---"

GIT_JSON="${RESULTS_DIR}/05-trufflehog-git.json"

if $USE_DOCKER; then
  docker run --rm -v "${PROJECT_ROOT}:/src" trufflesecurity/trufflehog:latest \
    git file:///src --json --no-update 2>/dev/null > "$GIT_JSON" || true
else
  trufflehog git "file://${PROJECT_ROOT}" --json --no-update 2>/dev/null > "$GIT_JSON" || true
fi

if [[ -s "$GIT_JSON" ]]; then
  git_counts=$(python3 -c "
import sys, json
results = []
with open('${GIT_JSON}') as f:
    for line in f:
        line = line.strip()
        if line:
            try:
                results.append(json.loads(line))
            except:
                pass
detectors = {}
for r in results:
    det = r.get('DetectorName', r.get('SourceMetadata', {}).get('Data', {}).get('Git', {}).get('repository', 'unknown'))
    detectors[det] = detectors.get(det, 0) + 1
total = len(results)
det_str = ', '.join(f'{k}: {v}' for k, v in sorted(detectors.items()))
print(f'{total}|{det_str}')
" 2>/dev/null || echo "0|")

  git_total=$(echo "$git_counts" | cut -d'|' -f1)
  git_details=$(echo "$git_counts" | cut -d'|' -f2)

  if [[ "$git_total" -gt 0 ]]; then
    fail "Git 履歴: ${git_total} 件の秘密情報を検出"
    write_result "$REPORT" "Git 履歴スキャン" "FAIL" \
      "**${git_total} 件の秘密情報が Git 履歴から検出されました。**

検出内訳: ${git_details}

対策:
1. 検出された秘密情報をローテーション（新しい値に変更）してください
2. \`git filter-branch\` や \`BFG Repo Cleaner\` で履歴から削除してください
3. \`.gitignore\` に秘密情報を含むファイルを追加してください

詳細: \`${GIT_JSON}\`"
  else
    pass "Git 履歴: 秘密情報なし"
    write_result "$REPORT" "Git 履歴スキャン" "PASS" "Git 履歴から秘密情報は検出されませんでした。"
  fi
else
  pass "Git 履歴: 秘密情報なし"
  write_result "$REPORT" "Git 履歴スキャン" "PASS" "Git 履歴から秘密情報は検出されませんでした。"
fi

# ============================================================
# 2. ファイルシステムスキャン
# ============================================================
info "--- 2. ファイルシステムスキャン ---"

FS_JSON="${RESULTS_DIR}/05-trufflehog-filesystem.json"

if $USE_DOCKER; then
  docker run --rm -v "${PROJECT_ROOT}:/src" trufflesecurity/trufflehog:latest \
    filesystem /src --json --no-update \
    --exclude-paths=/src/node_modules 2>/dev/null > "$FS_JSON" || true
else
  # 除外パスファイルを一時作成
  EXCLUDE_FILE=$(mktemp)
  echo "node_modules" > "$EXCLUDE_FILE"
  echo ".git" >> "$EXCLUDE_FILE"
  trufflehog filesystem "${PROJECT_ROOT}" --json --no-update \
    --exclude-paths="$EXCLUDE_FILE" 2>/dev/null > "$FS_JSON" || true
  rm -f "$EXCLUDE_FILE"
fi

if [[ -s "$FS_JSON" ]]; then
  fs_counts=$(python3 -c "
import sys, json
results = []
with open('${FS_JSON}') as f:
    for line in f:
        line = line.strip()
        if line:
            try:
                results.append(json.loads(line))
            except:
                pass
detectors = {}
for r in results:
    det = r.get('DetectorName', 'unknown')
    detectors[det] = detectors.get(det, 0) + 1
total = len(results)
det_str = ', '.join(f'{k}: {v}' for k, v in sorted(detectors.items()))
print(f'{total}|{det_str}')
" 2>/dev/null || echo "0|")

  fs_total=$(echo "$fs_counts" | cut -d'|' -f1)
  fs_details=$(echo "$fs_counts" | cut -d'|' -f2)

  if [[ "$fs_total" -gt 0 ]]; then
    fail "ファイルシステム: ${fs_total} 件の秘密情報を検出"
    write_result "$REPORT" "ファイルシステムスキャン" "FAIL" \
      "**${fs_total} 件の秘密情報がファイルから検出されました。**

検出内訳: ${fs_details}

対策:
1. 秘密情報を環境変数または秘密管理サービス（AWS Secrets Manager 等）に移行してください
2. \`.env.example\` にはダミー値のみ記載してください
3. \`.gitignore\` に \`.env\` を追加してください

詳細: \`${FS_JSON}\`"
  else
    pass "ファイルシステム: 秘密情報なし"
    write_result "$REPORT" "ファイルシステムスキャン" "PASS" "ファイルから秘密情報は検出されませんでした。"
  fi
else
  pass "ファイルシステム: 秘密情報なし"
  write_result "$REPORT" "ファイルシステムスキャン" "PASS" "ファイルから秘密情報は検出されませんでした。"
fi

# --- サマリー ---
write_summary "$REPORT"
print_summary

info "レポート出力: ${REPORT}"
