# FluentFlyout Updater

[FluentFlyout](https://github.com/JasonWei512/FluentFlyout) を自動でダウンロード・証明書インストール・アップデートするツールです。

## 機能

- 最新版を公式サイトから自動ダウンロード
- `SystemFiles` フォルダ内の署名証明書をローカルコンピューターの信頼されたルート証明機関へ自動インストール
- MSIX バンドルを自動インストール
- アップデート前に FluentFlyout を自動停止し、完了後に自動再起動

## 使い方

### EXE を使う（推奨）

[Releases](../../releases/latest) から `FluentFlyout-Updater.exe` をダウンロードしてダブルクリックするだけです。

### スクリプトを直接使う

```powershell
# PowerShell で実行
powershell -ExecutionPolicy Bypass -File FluentFlyout-Updater.ps1

# サイレントモード（タスクスケジューラ等）
powershell -ExecutionPolicy Bypass -File FluentFlyout-Updater.ps1 -Silent
```

または `FluentFlyout-Updater.bat` をダブルクリックしてください。

## 動作要件

- Windows 10 / 11 (x64)
- Windows PowerShell 5.1（OS 標準搭載）
- インターネット接続

## EXE のビルド方法

`icon.png` を用意した上で `Build.ps1` を実行してください。  
初回のみ [ps2exe](https://github.com/MScholtes/PS2EXE) モジュールを PSGallery から自動インストールします。

```
Fluent-updater\
├── FluentFlyout-Updater.ps1
├── FluentFlyout-Updater.bat
├── Build.ps1
└── icon.png
```

```powershell
powershell -ExecutionPolicy Bypass -File Build.ps1
```

ビルド完了後、同フォルダに `FluentFlyout-Updater.exe` が生成されます。

## 処理の流れ

```
起動
 └─ 管理者権限チェック（不足時は自動昇格）
     └─ FluentFlyout が起動中なら停止
         └─ ZIP をダウンロード
             └─ 解凍
                 └─ 証明書をインストール（Trusted Root CA / LocalMachine）
                     └─ MSIX バンドルをインストール
                         └─ 一時ファイルを削除
                             └─ FluentFlyout を再起動（停止していた場合のみ）
```

## 注意事項

- 証明書のインストールには管理者権限が必要です（自動で昇格ダイアログを表示します）
- このツールは FluentFlyout の公式配布物を変更せずにインストールします

## License

MIT
