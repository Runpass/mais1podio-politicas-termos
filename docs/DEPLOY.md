# Publicação do site de políticas e termos (DEV e PROD)

Estado: **configuração no repositório, nada aplicado.** Nenhum bucket, CloudFront, role, branch ou
variável foi criado. É o mesmo desenho da esteira do app (Runpass/Mais1Podio,
`docs/deploy-github-actions.md`): OIDC, uma role e um GitHub Environment por conta, trava pelo ID da conta
e, na PROD, preparar separado de publicar.

| | DEV | PROD |
|---|---|---|
| Conta AWS | 263097734277 | 631846498750 (fora do AWS Organizations) |
| Região | sa-east-1 (CloudFront é global) | sa-east-1 |
| Gatilho | push na `dev`, depois de `check.yml` | disparo manual na `main` |
| O que faz | mostra o que muda e **publica** | só **mostra** o que mudaria |
| Publicar PROD | — | `deploy-prod-publicar.yml`, com o commit revisado |
| GitHub Environment | `dev` | `prod` |
| Role | `runpass-dev-politicas-gha-deploy` | `runpass-prod-politicas-gha-deploy` |

## Como funciona

- `infra/site.template.yaml`: bucket privado e versionado (`runpass-<amb>-politicas-<conta>`), lido só
  pelo CloudFront (Origin Access Control), com HTTPS obrigatório e cabeçalhos de segurança gerenciados.
  A saída `SiteUrl` é a base dos `--dart-define` do app: `RUNPASS_PRIVACY_URL=<SiteUrl>/privacidade.html` e
  `RUNPASS_TERMS_URL=<SiteUrl>/termos.html`.
- `scripts/check_site.py` (só biblioteca padrão) confere se o HTML está bem formado, se há título,
  `lang="pt-BR"` e `charset` utf-8, se os links internos existem e se nenhum link usa `http://`.
- `scripts/ci-deploy.sh`: antes de qualquer alteração, confere o ARN da role, a região e o ID da conta pelo
  STS. Lê o bucket e a distribuição nas saídas da stack e para, indicando este documento, se a stack não
  existir. Envia só os `*.html` da raiz (`s3 sync --delete`) e invalida o cache.
- A role só lê as saídas da stack, grava ou apaga objetos do bucket do site e invalida aquela
  distribuição. Ela não altera a stack.

## Limites do plano do GitHub

Este repositório é público, então os Environments com regra de branch e aprovação obrigatória funcionam
no plano Free. Mesmo assim, a role na AWS também exige o `sub` imutável
(`repo:Runpass@352226481/mais1podio-politicas-termos@1482545947:environment:<nome>`), o
`repository_id` 1482545947 e a branch (`refs/heads/dev` ou `refs/heads/main`).

Recomendado no GitHub (exige administrador; hoje sua permissão é só leitura):

- Environment `dev`: só a branch `dev`.
- Environment `prod`: só a branch `main` e **Required reviewers** (Thiago e Rafael).
- Proteger a `main`: PR com revisão, sem push direto.
- Criar a branch `dev` (hoje só existe `main`).

## Bootstrap: o que criar uma vez em cada conta (CRIA, por administrador)

Custo: um bucket S3 com 3 arquivos pequenos e uma distribuição CloudFront. Conferir os preços na página
da AWS e registrar a autorização antes de criar, como nos outros recursos.

1. Stack do site, por change set revisado:

   ```sh
   aws cloudformation create-change-set --stack-name runpass-<amb>-politicas --change-set-name inicial \
     --change-set-type CREATE --template-body file://infra/site.template.yaml \
     --parameters ParameterKey=Environment,ParameterValue=<amb>
   aws cloudformation describe-change-set --stack-name runpass-<amb>-politicas --change-set-name inicial
   # revisar a dois e então execute-change-set
   ```

2. Stack da role. O provedor OIDC é um por conta: se a stack de deploy do app já o criou, informe o ARN
   (`arn:aws:iam::<conta>:oidc-provider/token.actions.githubusercontent.com`):

   ```sh
   aws cloudformation create-change-set --stack-name runpass-<amb>-politicas-gha-deploy \
     --change-set-name inicial --change-set-type CREATE \
     --template-body file://infra/deploy-role.template.yaml --capabilities CAPABILITY_NAMED_IAM \
     --parameters ParameterKey=Environment,ParameterValue=<amb> \
       ParameterKey=SiteStack,ParameterValue=runpass-<amb>-politicas \
       ParameterKey=GitHubOrg,ParameterValue=Runpass ParameterKey=GitHubOrgId,ParameterValue=352226481 \
       ParameterKey=GitHubRepo,ParameterValue=mais1podio-politicas-termos \
       ParameterKey=GitHubRepoId,ParameterValue=1482545947 \
       ParameterKey=GitHubEnvironment,ParameterValue=<amb> \
       ParameterKey=GitHubBranch,ParameterValue=<dev na DEV, main na PROD> \
       ParameterKey=ExistingOidcProviderArn,ParameterValue=<ARN do provedor ou vazio>
   ```

## Variáveis dos GitHub Environments

| Environment | Variável | Valor |
|---|---|---|
| `dev` | `AWS_DEPLOY_ROLE_ARN` | `arn:aws:iam::263097734277:role/runpass-dev-politicas-gha-deploy` |
| `prod` | `AWS_DEPLOY_ROLE_ARN` | `arn:aws:iam::631846498750:role/runpass-prod-politicas-gha-deploy` |

Sem secrets e sem chaves AWS. A região e as contas ficam fixas no workflow e no script.

## Verificar localmente

```sh
python3 scripts/check_site.py
cfn-lint -r sa-east-1 -t infra/site.template.yaml infra/deploy-role.template.yaml
shellcheck scripts/ci-deploy.sh
```
