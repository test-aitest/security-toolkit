# 04: 依存関係の脆弱性チェック

## これは何をチェックするのか

プロジェクトが使用している npm パッケージ（ライブラリ）に既知の脆弱性がないかをチェックします。
多くのセキュリティインシデントは、アプリ自体ではなく依存ライブラリの脆弱性を突かれて発生します。定期的なチェックが重要です。

## 必要なツール

- `npm` — Node.js に同梱（追加インストール不要）
- `python3` — 結果のパースに使用（OS 標準）

任意の追加ツール:
- `osv-scanner` — `brew install osv-scanner`
- `trivy` — `brew install trivy`

## 実行方法

```bash
./run.sh
```

## 結果の見方

脆弱性が深刻度別にカウントされます:

| 深刻度 | 意味 |
|--------|------|
| Critical | 緊急 — 即座に対応が必要 |
| High | 高 — 早急に対応が必要 |
| Moderate | 中 — 計画的に対応 |
| Low | 低 — 次回の更新時に対応 |

## よくある検出項目と対策

| 検出項目 | 対策 |
|---------|------|
| 既知の脆弱性あり | `npm audit fix` で自動修正を試みる |
| Breaking change が必要 | `npm audit fix --force` （破壊的変更あり、テスト必須） |
| 修正パッチなし | 代替パッケージへの移行を検討 |

## 参考資料

- [npm audit ドキュメント](https://docs.npmjs.com/cli/v10/commands/npm-audit)
- [OSV (Open Source Vulnerabilities)](https://osv.dev/)
- [Trivy](https://aquasecurity.github.io/trivy/)
