# Arquitetura do site de políticas

## Visão geral

```
Navegador ──HTTPS──> CloudFront (cabeçalhos de segurança gerenciados, HTTP/2 e HTTP/3)
                        │  Origin Access Control (SigV4)
                        ▼
                    S3 privado e versionado (só *.html da raiz)
```

- **Sem backend, sem banco e sem cookies.** O site é só HTML estático.
- **Bucket privado.** Só o CloudFront lê, por Origin Access Control. Acesso por HTTP é recusado.
- **Versões antigas** dos arquivos são apagadas após 90 dias.
- A URL base (`SiteUrl`, saída da stack) alimenta o app: `RUNPASS_PRIVACY_URL=<SiteUrl>/privacidade.html` e `RUNPASS_TERMS_URL=<SiteUrl>/termos.html`.

## Publicação

- `infra/site.template.yaml`: bucket, distribuição e política do bucket. Nomes com `Prefix` (padrão `runpass`; PROD usa `mais1podio`).
- `infra/deploy-role.template.yaml`: role do GitHub Actions. Só lê as saídas da stack, grava ou apaga objetos do bucket e invalida o cache.
- `scripts/ci-deploy.sh`: confere a conta, a região e o ARN da role antes de qualquer alteração. Envia os `*.html` da raiz com `s3 sync --delete` e invalida o cache.
- DEV publica sozinho na `dev`. PROD só mostra o que mudaria, na `main`; a publicação é um workflow separado, com o commit revisado.

## Verificação

`scripts/check_site.py` (só biblioteca padrão) confere se o HTML está bem formado, se tem título, `lang="pt-BR"` e `charset` UTF-8, se os links internos existem e se nenhum link usa `http://`.
