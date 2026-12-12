# ADR-0001: Site estático em S3 com CloudFront, sem backend

**Estado:** aceita. Data não registrada.

## Decisão
As políticas são páginas estáticas, servidas por CloudFront a partir de um bucket S3 privado.

## Por quê
Não há dado do usuário nem lógica no site. Um backend seria custo e superfície de ataque sem ganho.

## Consequências
Alterar o texto exige novo deploy do site. Não há como personalizar por usuário.
