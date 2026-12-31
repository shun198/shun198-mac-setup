# manual-checklist

安全性と確実性のため、手動で実施する項目です。

- Apple ID にサインインする
- iCloud にサインインし、必要な同期設定を有効にする
- 1Password にサインインし、必要なら SSH Agent を有効化する
- SSH 鍵を作成またはインポートする
- GitHub 認証を設定する（`gh auth login`）
- インストールした各アプリを一度起動し、必要な権限を許可する
- ブラウザのプロファイル同期を設定する
- 必要に応じて Docker Desktop の設定を行う
- 必要なら Oh My Zsh を `KEEP_ZSHRC=yes` 付きで入れ、Powerlevel10k は `$HOME/.oh-my-zsh/custom/themes/powerlevel10k`、`zsh-autosuggestions` と `zsh-syntax-highlighting` は `$HOME/.oh-my-zsh/custom/plugins/` 配下へ置く
- 必要なら Bun、Android SDK、`~/.local/bin` のツールを入れる
- Oh My Zsh や Bun の導入後に `bash scripts/install-zshrc.sh` を再実行する
- フォント、証明書、VPN プロファイルをインポートする
- バックアップとセキュリティ設定（FileVault、ファイアウォール）を確認する
