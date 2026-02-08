# 06: OWASP ZAP Web スキャン

## これは何をチェックするのか

OWASP ZAP（Zed Attack Proxy）を使って、Web アプリケーションを自動クローリングし、パッシブスキャンでセキュリティ脆弱性を検出します。
HTTP レスポンスヘッダーの不備、Cookie のセキュリティ設定、情報漏洩などを網羅的にチェックします。

## 必要なツール

- `Docker` — https://docs.docker.com/get-docker/

## 実行方法

```bash
# デフォルトの対象 URL で実行
./run.sh

# 対象 URL を変更する場合
TARGET_URL=http://your-server.com ./run.sh
```

## 結果の見方

アラートがリスクレベル別に分類されます:

| リスク | 意味 |
|--------|------|
| High | 高リスク — 即座に対応が必要 |
| Medium | 中リスク — 早めに対応 |
| Low | 低リスク — 計画的に対応 |
| Info | 情報 — 参考程度 |

HTML レポート（`06-zap-report.html`）をブラウザで開くと、視覚的に結果を確認できます。

## よくある検出項目と対策

| アラート名 | 対策 |
|-----------|------|
| Missing Anti-clickjacking Header | `X-Frame-Options: DENY` ヘッダーを追加 |
| Cookie without Secure Flag | Cookie に `Secure` フラグを設定 |
| CSP Header Not Set | Content-Security-Policy ヘッダーを追加 |
| Server Leaks Version Information | `Server` ヘッダーからバージョン情報を削除 |
| X-Content-Type-Options Missing | `X-Content-Type-Options: nosniff` を追加 |

## 参考資料

- [OWASP ZAP 公式](https://www.zaproxy.org/)
- [ZAP Docker ドキュメント](https://www.zaproxy.org/docs/docker/)
- [ZAP Automation Framework](https://www.zaproxy.org/docs/automate/)
