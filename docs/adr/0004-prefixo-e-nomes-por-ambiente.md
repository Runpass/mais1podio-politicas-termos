# ADR-0004: Prefixo `runpass` na DEV e `mais1podio` na PROD

**Estado:** aceita (11/12/2026). **Fonte:** PR de prefixo deste repositório e `docs/adr/0003` do app.

## Decisão
`site.template.yaml` e `deploy-role.template.yaml` recebem `Prefix`. Na DEV o padrão é `runpass`. Na PROD o bucket é `mais1podio-prod-politicas-<conta>` e a role é `mais1podio-prod-politicas-gha-deploy`.

## Consequências
Nenhum nome `runpass-prod-*` deve ser criado para as políticas.
