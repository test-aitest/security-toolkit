# 02: Semgrep 静的解析

## これは何をチェックするのか

ソースコードを自動的にスキャンし、セキュリティ上の問題パターンを検出します。
SQL インジェクション、XSS、ハードコードされた秘密情報など、よくある脆弱性をコードレベルで見つけます。アプリケーションを実行せずにチェックできるのが特徴です。

## 必要なツール

以下のいずれかが必要です:

- `semgrep` — `pip install semgrep` または `brew install semgrep`
- `Docker` — semgrep がなければ Docker 経由で自動実行

## 実行方法

```bash
# 実行
./run.sh

# semgrep を pip でインストールする場合
pip install semgrep
./run.sh
```

## 結果の見方

深刻度が3段階で表示されます:

| 深刻度 | 意味 |
|--------|------|
| ERROR | 高リスク — 早急に修正が必要 |
| WARNING | 中リスク — 確認・修正を推奨 |
| INFO | 低リスク — ベストプラクティスの提案 |

## よくある検出項目と対策

| 検出パターン | 対策 |
|-------------|------|
| ハードコードされたパスワード/API キー | 環境変数に移行 |
| SQL インジェクション | パラメータ化クエリを使用 |
| XSS (innerHTML の使用) | textContent を使用、または DOMPurify でサニタイズ |
| eval() の使用 | eval を避け、安全な代替手段を使用 |
| HTTP (非HTTPS) 通信 | HTTPS に統一 |

## 参考資料

- [Semgrep ドキュメント](https://semgrep.dev/docs/)
- [Semgrep ルール一覧](https://semgrep.dev/explore)
