# ADR-0002: Na PROD, mostrar a mudança e publicar em workflow separado

**Estado:** aceita (08/12/2026). **Fonte:** `DEPLOY.md` e `.github/workflows/deploy-prod-publicar.yml`.

## Decisão
O workflow de PROD roda na `main` e só mostra o que mudaria. A publicação é outro workflow, disparado com o commit revisado.

## Consequências
Alguém precisa revisar antes de publicar. Quem tem push na `main` ainda consegue disparar a visualização, mas não publica sem o segundo passo. Ver [ADR-0006 do app](https://github.com/Runpass/Mais1Podio/blob/main/docs/adr/0006-github-free-trava-na-aws.md).
