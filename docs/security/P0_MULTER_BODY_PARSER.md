# Correção P0: Multer e body-parser no backend

Escopo: issues #81 e #82. O levantamento institucional de 01/12/2026 listou os mesmos achados como alertas #166 e #161, respectivamente. O estado dos alertas no painel deve ser conferido após uma nova varredura.

| Dependência | Versão anterior | Versão corrigida | Referência |
| --- | --- | --- | --- |
| Multer (direta) | 2.4.0 | 2.5.0 | [CVE-2026-113872](https://github.com/expressjs/multer/security/advisories/GHSA-q7qp-rjg7-q26m) |
| body-parser (via Express 4) | 1.20.8 | 1.20.9 | [CVE-2026-111181](https://github.com/expressjs/body-parser/security/advisories/GHSA-27r3-jxmh-p828) |

## Decisão

Subir o mínimo do Multer na linha 2.x e manter o Express 4 com um override de body-parser restrito a esse pacote. Remover o override quando a linha 4 do Express garantir a versão corrigida sem ele. As dependências de desenvolvimento do frontend e o ambiente de produção não foram alterados.

## Critérios de aceite

1. Instalação limpa do backend e confirmação das versões na árvore resolvida.
2. Compilação TypeScript, suíte do backend e verificação dos fluxos normais de upload e parsing.
3. Nova varredura do Trivy no lockfile do backend antes de encerrar os alertas. Nenhuma alteração em produção faz parte desta branch.
