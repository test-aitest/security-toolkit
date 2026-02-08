# セキュリティ診断ツールキット

Web アプリケーションのセキュリティを **6つのステップ** で診断するスクリプト集です。
セキュリティ非専門の開発者でも、コマンド一つで主要なチェックを実行できます。

## 前提条件

| ツール | 必須/任意 | 用途 | インストール |
|--------|----------|------|-------------|
| bash, curl | 必須 | 基本チェック | OS 標準 |
| Node.js / npx | 必須 | LLM テスト | https://nodejs.org/ |
| npm | 必須 | 依存関係チェック | Node.js に同梱 |
| python3 | 必須 | 結果パース | OS 標準 (macOS/Linux) |
| semgrep | 任意 | 静的解析 | `pip install semgrep` |
| trufflehog | 任意 | 秘密情報スキャン | `brew install trufflehog` |
| Docker | 任意 | ZAP スキャン / フォールバック | https://docs.docker.com/get-docker/ |
| osv-scanner | 任意 | 追加の依存関係チェック | `brew install osv-scanner` |
| trivy | 任意 | 追加の脆弱性/ミスコンフィグチェック | `brew install trivy` |

## クイックスタート

### 全ステップ一括実行

```bash
cd security-toolkit
./run-all.sh
```

### 対象 URL を変更する場合

```bash
TARGET_URL=http://localhost:3001 ./run-all.sh
```

### 個別実行

| # | ステップ | 所要時間 | コマンド |
|---|---------|---------|---------|
| 01 | curl 認証・アクセス制御 | ~5分 | `./01-curl-auth-check/run.sh` |
| 02 | Semgrep 静的解析 | ~10分 | `./02-semgrep-scan/run.sh` |
| 03 | Promptfoo LLM テスト | ~15分 | `./03-promptfoo-llm-test/run.sh` |
| 04 | 依存関係の脆弱性チェック | ~1分 | `./04-dependency-audit/run.sh` |
| 05 | TruffleHog 秘密情報スキャン | ~5分 | `./05-trufflehog-secrets/run.sh` |
| 06 | OWASP ZAP Web スキャン | ~10分 | `./06-zap-scan/run.sh` |

## 設定のカスタマイズ

`config.sh` の環境変数で動作を変更できます:

```bash
# 診断対象の URL（デフォルト: http://localhost:3000）
export TARGET_URL=http://your-server.com

# プロジェクトルート（デフォルト: security-toolkit の親ディレクトリ）
export PROJECT_ROOT=/path/to/project

# 結果ディレクトリのタイムスタンプ（固定したい場合）
export TIMESTAMP=20260208_120000
```

## 各ステップの概要

### 01: curl 認証・アクセス制御チェック
curl だけで API の認証有無、機密ファイルの公開、セキュリティヘッダー、レート制限をチェックします。追加ツール不要で最も手軽です。

### 02: Semgrep 静的解析
Semgrep でソースコードを自動スキャンし、SQL インジェクション、XSS、ハードコードされた秘密情報などのパターンを検出します。

### 03: Promptfoo LLM レッドチームテスト
Promptfoo で LLM に対する攻撃テスト（プロンプトインジェクション、Jailbreak、目的乗っ取り）を自動実行し、防御力を評価します。

### 04: 依存関係の脆弱性チェック
npm audit で使用ライブラリの既知の脆弱性を検出します。osv-scanner や trivy があれば追加チェックも実行します。

### 05: TruffleHog 秘密情報スキャン
TruffleHog で Git 履歴とファイルシステムから API キー、パスワード等の秘密情報の漏洩を検出します。

### 06: OWASP ZAP Web スキャン
OWASP ZAP (Docker) でクローリング + パッシブスキャンを実行し、Web アプリの脆弱性を検出します。

## 結果の見方

結果は `results/YYYYMMDD_HHMMSS/` ディレクトリに保存されます:

```
results/20260208_143000/
├── 01-curl-auth-check.md      # curl チェック結果
├── 02-semgrep-server.json     # Semgrep 結果 (JSON)
├── 02-semgrep-server.txt      # Semgrep 結果 (テキスト)
├── 02-semgrep-scan.md         # Semgrep レポート
├── 03-promptfoo-output.json   # Promptfoo 結果
├── 03-promptfoo-llm-test.md   # Promptfoo レポート
├── 04-server-audit.json       # npm audit 結果
├── 04-dependency-audit.md     # 依存関係レポート
├── 05-trufflehog-git.json     # TruffleHog 結果
├── 05-trufflehog-secrets.md   # TruffleHog レポート
├── 06-zap-report.html         # ZAP HTML レポート
├── 06-zap-report.json         # ZAP JSON レポート
└── 06-zap-scan.md             # ZAP レポート
```

各 `.md` ファイルには以下が含まれます:
- **サマリー**: PASS / FAIL / WARN / SKIP の件数
- **詳細**: 各チェック項目の結果、コマンド、判定、解説

## 参考資料

- [OWASP Top 10 (2025)](https://owasp.org/www-project-top-ten/)
- [OWASP Top 10 for LLM Applications (2025)](https://genai.owasp.org/)
- [OWASP ZAP](https://www.zaproxy.org/)
- [Semgrep](https://semgrep.dev/)
- [Promptfoo](https://www.promptfoo.dev/)
- [TruffleHog](https://github.com/trufflesecurity/trufflehog)
