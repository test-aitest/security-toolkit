# 05: TruffleHog 秘密情報スキャン

## これは何をチェックするのか

Git の履歴とファイルシステムをスキャンし、API キー、パスワード、アクセストークンなどの秘密情報が漏洩していないかを検出します。
過去にコミットして削除した秘密情報も Git 履歴に残っているため、それも検出対象です。

## 必要なツール

以下のいずれかが必要です:

- `trufflehog` — `brew install trufflehog`
- `Docker` — trufflehog がなければ Docker 経由で自動実行

## 実行方法

```bash
# 実行
./run.sh

# trufflehog をインストールする場合
brew install trufflehog
./run.sh
```

## 結果の見方

検出された秘密情報が種類別（detector）にカウントされます:

| Detector 例 | 意味 |
|-------------|------|
| AWS | AWS アクセスキー/シークレットキー |
| PrivateKey | 秘密鍵ファイル |
| GenericPassword | 一般的なパスワード文字列 |
| Slack | Slack トークン |

## よくある検出項目と対策

| 検出項目 | 対策 |
|---------|------|
| Git 履歴に API キー | キーをローテーション（新規発行）し、BFG Repo Cleaner で履歴から削除 |
| `.env` にハードコードされた秘密 | 環境変数または AWS Secrets Manager 等に移行 |
| 秘密鍵がリポジトリに含まれる | `.gitignore` に追加、鍵を再生成 |

## 参考資料

- [TruffleHog GitHub](https://github.com/trufflesecurity/trufflehog)
- [BFG Repo Cleaner](https://rtyley.github.io/bfg-repo-cleaner/)
- [GitGuardian (類似ツール)](https://www.gitguardian.com/)
