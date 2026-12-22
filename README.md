# img2txt

このリポジトリは、画像ファイルをUnixターミナルで表示可能な色付きのアスキーアートに変換するWeb API（img2txt）のソースコードを含んでいます。
PHPとDockerを使用して構築されています。

## 本番環境との関係

本番の <https://img2txt.genzouw.com> は、このリポジトリのコードでは動いていません。インフラ定義（別リポジトリ）にある別の実装で配信しており、キャッシュの失効やエラー時の応答などの挙動が `html/index.php` と異なります。

このリポジトリのコードはローカル実行用です。`html/index.php` を変更しても、本番の挙動は変わりません。

## 特徴

- 画像ファイルをUnix端末に表示できる色付きのアスキーアート（テキスト）に変換します。
- `w` クエリパラメータを使用して、出力テキストの拡大率を1%から200%まで指定できます。
- `tl`, `tr`, `tt`, `tb` クエリパラメータを使用して、出力テキストの上下左右の文字を任意の数だけトリミングできます。
- `c` クエリパラメータを使用して、出力されるアスキーアートを構成する文字を指定できます（デフォルトは `0`）。

## 使い方

`curl` コマンドを使用して、Web APIを呼び出すことができます。

```bash
# 画像ファイルURLをアスキーアートに変換する場合
curl -sS 'http://localhost:10001?url=https://www.google.com/images/branding/googlelogo/2x/googlelogo_color_272x92dp.png'
```

## 開発環境のセットアップ

アプリケーションを実行するには、DockerとDocker Composeが必要です。

1. リポジトリをクローンします。
1. 以下のコマンドを実行してコンテナを起動します。

```bash
docker compose up -d
```

1. ブラウザで `http://localhost:10001` にアクセスするか、`curl`コマンド等でAPIエンドポイントを確認します。

## CI/CD と コード品質

このリポジトリでは、以下のツールを使用してコード品質を維持し、セキュリティを確保しています。

- **GitHub Actions**:
  - プルリクエストおよび `main` ブランチへのプッシュ時に、以下のチェックを自動的に実行します（一部は対象ファイルを変更した場合だけ実行します）。
    - **PHP Lint**: PHPコードの構文エラーをチェックします。
    - **Hadolint**: `Dockerfile` のベストプラクティスをチェックします。
    - **Trivy**: DockerイメージのOSおよびライブラリの脆弱性と、リポジトリのファイルをスキャンします。
    - **markdownlint**: Markdown ドキュメントの構文・スタイルを `markdownlint-cli2` でチェックします。
    - **Smoke test**: 失敗した変換がキャッシュに残らないことを、起動したコンテナで確認します。
    - **シークレット検知**: gitleaks、TruffleHog、pre-commit で認証情報の混入をチェックします。
    - **その他**: CodeQL（PHP は解析対象外）、OSV-Scanner、zizmor、actionlint、shellcheck、Renovate 設定の検証、コスト方針（free-policy）のチェックを実行します。

- **Renovate**:
  - `.github/renovate.json` の設定に従い、DockerベースイメージとGitHub Actionsの更新があれば、日本時間 9〜11 時台にプルリクエストを作成します。公開日時が取得できる更新は、公開から 3 日経つまでプルリクエストにしません。脆弱性の修正は、この待機期間と時間帯の制限を受けずに作成します。

- **CodeRabbit**:
  - AIを利用した自動コードレビューを行います。レビューコメントは日本語で提供されます。

## ディレクトリ構造

- `html/`: Webアプリケーションのソースコード（PHPファイルなど）が含まれています。
- `db/`: 変換結果のキャッシュを保存するディレクトリです（`html/index.php` が `db/<sha256>` に書き込みます）。
- `Dockerfile`: アプリケーションを実行するためのDockerイメージの構築手順を定義しています。
- `compose.yaml`: サービスとボリュームの設定を定義しています。
- `.github/workflows/ci.yml`: GitHub ActionsのCIワークフローを定義しています。
- `.github/renovate.json`: Renovateの設定ファイルです。
- `.coderabbit.yaml`: CodeRabbitの設定ファイルです。

## ライセンス

このプロジェクトは [MITライセンス](LICENSE) の下で公開されているオープンソースソフトウェアです。

## セキュリティ報告窓口

セキュリティ上の脆弱性や、意図しない認証情報・シークレットの漏洩を発見した場合は、**公開 Issue で報告せず**、リポジトリの管理者へ直接プライベートな手段（もしあれば）でご連絡いただくか、GitHub の [Private vulnerability reporting](https://docs.github.com/ja/code-security/security-advisories/guidance-on-reporting-and-writing-information-about-vulnerabilities/privately-reporting-a-security-vulnerability) を利用して報告してください。
シークレット漏洩を未然に防ぐための取り組みについては、[docs/security/leak-prevention.md](docs/security/leak-prevention.md) を参照してください。
