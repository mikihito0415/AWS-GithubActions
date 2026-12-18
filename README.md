# AWS × GitHub Actions: ECS デプロイパイプライン検証

GitHub Actions を主役にした ECS on Fargate へのデプロイパイプラインの検証用リポジトリ。
CI と承認はすべて GitHub 上で行い、CD は OIDC で呼び出す CodeBuild と CodeDeploy が AWS 上で行う。

```
PR作成 → テスト → レビューしてマージ → イメージ作成(ECR: sha-<SHA>)
  → dev へ自動デプロイ(CodeBuild → CodeDeploy Blue/Green)
  → 結合確認(CloudShell から curl)。Discord に結合確認依頼
  → 作業者が結果報告 issue(証跡)を作成。Discord で承認者に承認依頼
  → 承認(GitHub Environments: release)
  → 同じイメージにリリースタグ release-YYYYMMDD-HHMM を追加。Discord に完了通知、証跡 issue を閉じる
```

## 構成

| パス | 内容 |
| --- | --- |
| `app/` | Python(FastAPI)の最小API。`/` がビルド時のコミットSHAを `version` として返す |
| `bootstrap/bootstrap.yaml` | 最初に1回だけ作る CloudFormation。OIDC プロバイダ、Terraform 用ロール、tfstate 用 S3 |
| `terraform/base` | 常設リソース: VPC、ECR、IAM、CodeBuild。費用はほぼかからない |
| `terraform/runtime` | 検証時だけ作るリソース: 内部ALB、ECS、CodeDeploy。終わったら destroy する |
| `.github/workflows/ci.yml` | PR のテスト(AWS には触れない) |
| `.github/workflows/infra.yml` | Terraform の plan / apply / destroy |
| `.github/workflows/deploy.yml` | イメージ作成から昇格までのパイプライン |
| `.github/workflows/integration-report.yml` | 結合確認の結果報告 issue が作られたら、承認者に Discord で通知 |
| `.github/ISSUE_TEMPLATE/integration-result.yml` | 結合確認の結果報告フォーム(証跡) |

## IAM ロール(すべて OIDC、アクセスキーなし)

| ロール | 使うジョブ | 信頼する `sub` |
| --- | --- | --- |
| `gha-terraform-plan` | infra / plan | `...:pull_request` |
| `gha-terraform-apply` | infra / apply・destroy | `...:environment:infra` |
| `gha-ecr-push` | deploy / build | `...:ref:refs/heads/main` |
| `gha-codebuild-start` | deploy / deploy-dev | `...:environment:dev` |
| `gha-ecr-promote` | deploy / promote | `...:environment:release` |

`sub` は 2026年7月15日以降に作ったリポジトリの新形式
`repo:OWNER@OWNER_ID/REPO@REPO_ID:...` で書いている。

## セットアップ

### 1. リポジトリの数値ID

OIDC の `sub` に使う。`terraform/base/terraform.tfvars` に設定済み。

| 項目 | 値 |
| --- | --- |
| GitHubOwner | `mikihito0415` |
| GitHubOwnerId | `87631101` |
| GitHubRepo | `AWS-GithubActions` |
| GitHubRepoId | `1502156670` |

### 2. AWS に土台を作る(1回だけ)

マネジメントコンソールの CloudFormation で `bootstrap/bootstrap.yaml` をアップロードしてスタックを作る。
パラメータは GitHubOwner / GitHubOwnerId / GitHubRepo / GitHubRepoId。
GitHub の OIDC プロバイダがアカウントに既にある場合は `CreateOidcProvider=false`。

出力の `TfStateBucketName` を控える。

### 3. GitHub の設定

**Variables**(Settings → Secrets and variables → Actions → Variables)

| 名前 | 値 |
| --- | --- |
| `AWS_ACCOUNT_ID` | AWS アカウントID |
| `AWS_REGION` | `ap-northeast-1` |
| `TF_STATE_BUCKET` | 手順2の `TfStateBucketName` |

**Environments**(Settings → Environments)

| 環境 | Required reviewers | Deployment branches |
| --- | --- | --- |
| `infra` | 自分 | `main` のみ |
| `dev` | なし | `main` のみ |
| `release` | 自分 | `main` のみ |

一人で検証するので「Prevent self-review」はオフにする。

**main のブランチ保護**(Settings → Rules → Rulesets)

- PR 必須、`ci` の各ジョブの成功を必須にする
- 一人で検証する場合、GitHub では自分の PR を自分で承認できないため、必要な承認数は 0 にする
  (複数人で運用するなら 1 以上にする)

### 3-2. Discord 通知(任意)

設定しない場合、通知だけがスキップされ、パイプラインはそのまま動く。

1. Discord で通知したいチャンネルの「チャンネルの編集」→「連携サービス」→「ウェブフック」→「新しいウェブフック」を作り、「ウェブフックURLをコピー」
2. GitHub の Settings → Secrets and variables → Actions → **Secrets** タブ →「New repository secret」で `DISCORD_WEBHOOK_URL` に貼り付ける(Variables ではなく Secrets に入れる。URL を知っていれば誰でも投稿できるため)
3. 承認者をメンションしたい場合は、**Variables** に `DISCORD_APPROVER_MENTION` を作る。値はユーザーなら `<@ユーザーID>`、ロールなら `<@&ロールID>`(Discord の開発者モードで ID をコピーできる)

### 4. base を作る

`terraform/` を含む変更を main にマージすると `infra` ワークフローが動き、`infra` 環境の承認後に base を apply する。
初回は Actions タブから `infra` を手動実行(stack=base, action=apply)してもよい。

### 5. 検証のたびに runtime を作る

Actions タブから `infra` を手動実行する(stack=runtime, action=apply)。
初回は仮イメージ(python の http.server)でサービスが起動する。

### 6. デプロイと結合確認

1. `app/` を変更する PR を作り、`ci` が通ったらマージする
2. `deploy` ワークフローが ECR への push と dev へのデプロイを行い、`release` の承認待ちで止まる
3. CloudShell の VPC 環境を作る(VPC: `sample-app`、サブネット: private、セキュリティグループ: `sample-app-cloudshell`)
4. Discord の結合確認依頼(またはジョブのサマリー)に出る `curl` を実行し、`version` がコミットSHAと一致することを確認する
5. 通知の「結果の報告(証跡)」リンクから報告 issue を作る。実行URLとコミットは入力済みなので、結果(OK/NG)、curl の出力、スクリーンショットを入れる
6. issue を作ると、承認者に Discord で証跡と承認画面の URL が届く
7. 承認者が証跡を確認し、GitHub で `release` を承認すると、同じイメージに `release-YYYYMMDD-HHMM` が付き、報告 issue にタグを書いて閉じる。NG の場合は Reject する

### 7. 片付け

Actions タブから `infra` を手動実行する(stack=runtime, action=destroy)。
ECR のイメージと base は残る。

## 注意

- runtime を destroy している間に `deploy` が動くと、dev へのデプロイで失敗する。runtime を作ってから再実行する
- 承認依頼の通知は、リポジトリの協力者(OWNER/MEMBER/COLLABORATOR)が作った報告 issue だけで送る。公開リポジトリで第三者が通知を送れないようにするため
- ECR はタグの上書き禁止(IMMUTABLE)。ライフサイクルポリシーはタグなしイメージの削除だけで、リリースタグ付きイメージは消さない
- AWS のドキュメントは現在、CodeDeploy ではなく ECS 標準の Blue/Green を推奨している。本リポジトリは検証の要件として CodeDeploy を使う
