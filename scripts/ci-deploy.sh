#!/usr/bin/env bash
# Publicacao do site de politicas e termos (.github/workflows/deploy.yml e deploy-prod-publicar.yml).
# So envia os *.html da raiz ao bucket da stack <prefixo>-<amb>-politicas e invalida o cache do CloudFront.
# Bucket, CloudFront e role sao bootstrap manual (docs/DEPLOY.md).
#
#   scripts/ci-deploy.sh papel <dev|prod> <arn>   confere o ARN da role antes de assumi-la
#   scripts/ci-deploy.sh conta <dev|prod>         confere conta e regiao; nao altera nada
#   scripts/ci-deploy.sh preparar <dev|prod>      mostra o que mudaria (s3 sync --dryrun); nao altera nada
#   scripts/ci-deploy.sh publicar <dev|prod>      envia os arquivos e invalida o cache
set -euo pipefail

REGIAO_ESPERADA=sa-east-1
ROOT=$(cd "$(dirname "$0")/.." && pwd)

falha() { echo "::error::$*" >&2; exit 1; }
resumo() { if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then echo "$*" >>"$GITHUB_STEP_SUMMARY"; fi; echo "$*"; }

conta_esperada() {
  case "$1" in
    dev) echo 263097734277 ;;
    prod) echo 631846498750 ;;
    *) falha "Ambiente desconhecido: '$1' (use dev ou prod)" ;;
  esac
}

conferir_papel() {
  local amb=$1 arn=${2:-} esperado
  esperado="arn:aws:iam::$(conta_esperada "$amb"):role/$(prefixo_de "$amb")-$amb-politicas-gha-deploy"
  [ -n "$arn" ] || falha "AWS_DEPLOY_ROLE_ARN vazio no Environment $amb"
  [ "$arn" = "$esperado" ] || falha "AWS_DEPLOY_ROLE_ARN do Environment $amb e '$arn', esperado $esperado"
  echo "Role conferida: $arn"
}

# Prefixo dos nomes: a DEV mantem runpass-*; a PROD usa mais1podio-* (decisao de 11/12/2026).
prefixo_de() {
  case "$1" in
    dev) echo runpass ;;
    prod) echo mais1podio ;;
    *) falha "Ambiente desconhecido: '$1' (use dev ou prod)" ;;
  esac
}
# Trava antes de qualquer alteracao: a credencial tem de ser da conta do ambiente escolhido.
conferir_conta() {
  local amb=$1 esperada atual
  esperada=$(conta_esperada "$amb")
  [ "${AWS_REGION:-}" = "$REGIAO_ESPERADA" ] ||
    falha "AWS_REGION='${AWS_REGION:-}', esperado $REGIAO_ESPERADA"
  atual=$(aws sts get-caller-identity --query Account --output text)
  [ "$atual" = "$esperada" ] ||
    falha "Conta AWS $atual nao e a do ambiente $amb ($esperada). Nada foi alterado."
  echo "Conta conferida: $amb = $atual ($AWS_REGION)"
}

saida() {
  aws cloudformation describe-stacks --stack-name "$(prefixo_de "$1")-$1-politicas" \
    --query "Stacks[0].Outputs[?OutputKey=='$2'].OutputValue" --output text 2>/dev/null
}

# Bootstrap: sem a stack do site, para e diz o que criar.
BUCKET='' DISTRIBUICAO='' URL=''
conferir_base() {
  BUCKET=$(saida "$1" BucketName) || true
  DISTRIBUICAO=$(saida "$1" DistributionId) || true
  URL=$(saida "$1" SiteUrl) || true
  [ -n "$BUCKET" ] && [ "$BUCKET" != None ] && [ -n "$DISTRIBUICAO" ] && [ "$DISTRIBUICAO" != None ] ||
    falha "Stack $(prefixo_de "$1")-$1-politicas nao existe ou sem saidas. A esteira nao cria o site; bootstrap em docs/DEPLOY.md"
}

sincronizar() { # sincronizar <extra...>
  aws s3 sync "$ROOT" "s3://$BUCKET" --exclude '*' --include '*.html' --exclude '.*/*' --delete \
    --content-type 'text/html; charset=utf-8' --cache-control 'public, max-age=300' "$@"
}

preparar() {
  local amb=$1 mudancas
  conferir_conta "$amb"
  conferir_base "$amb"
  mudancas=$(sincronizar --dryrun)
  resumo "### Site $amb ($URL), commit ${GITHUB_SHA:-local}"
  resumo '```'
  resumo "${mudancas:-sem mudancas}"
  resumo '```'
}

publicar() {
  local amb=$1 id
  conferir_conta "$amb"
  conferir_base "$amb"
  sincronizar --only-show-errors
  id=$(aws cloudfront create-invalidation --distribution-id "$DISTRIBUICAO" --paths '/*' \
    --query Invalidation.Id --output text)
  aws cloudfront wait invalidation-completed --distribution-id "$DISTRIBUICAO" --id "$id"
  resumo "Site $amb publicado: $URL (commit ${GITHUB_SHA:-local})"
}

case "${1:-}" in
  papel) conferir_papel "${2:?ambiente}" "${3:-}" ;;
  conta) conferir_conta "${2:?ambiente}" ;;
  preparar) preparar "${2:?ambiente}" ;;
  publicar) publicar "${2:?ambiente}" ;;
  *) falha "Uso: $0 papel|conta|preparar|publicar <dev|prod>" ;;
esac
