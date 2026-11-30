# Backlog de segurança — próximos ciclos

Status: planejado, nenhuma vulnerabilidade corrigida neste registro.
Origem: 21 alertas Trivy fornecidos pelo solicitante para a branch main (2 alta, 13 média, 6 baixa). Confirmar estado atual e advisories antes de executar. Prioridades propostas: P0 alta, P1 média (inclui baixas da mesma dependência), P2 baixa.

## Tarefas

### SEC-NEXT-01 — P0: multer
Severidade: Alta. Status: pendente.
- [ ] [Alerta #77](https://github.com/c1c3ru/deppi_novo/security/code-scanning/77)
- [ ] Identificar versões afetadas e corrigidas, dependências diretas/transitivas e todos os caminhos na árvore.
- [ ] Aplicar atualização compatível; Validar upload, cancelamento de requisições e limpeza de arquivos temporários.
- [ ] Cumprir os critérios de aceite comuns.

### SEC-NEXT-02 — P0: body-parser
Severidade: Alta. Status: pendente.
- [ ] [Alerta #72](https://github.com/c1c3ru/deppi_novo/security/code-scanning/72)
- [ ] Identificar versões afetadas e corrigidas, dependências diretas/transitivas e todos os caminhos na árvore.
- [ ] Aplicar atualização compatível; Validar parsing e tratamento de erros de descompressão.
- [ ] Cumprir os critérios de aceite comuns.

### SEC-NEXT-03 — P1: minimatch e glob
Severidade: Média. Status: pendente.
- [ ] [Alerta #86](https://github.com/c1c3ru/deppi_novo/security/code-scanning/86)
- [ ] [Alerta #85](https://github.com/c1c3ru/deppi_novo/security/code-scanning/85)
- [ ] [Alerta #84](https://github.com/c1c3ru/deppi_novo/security/code-scanning/84)
- [ ] [Alerta #83](https://github.com/c1c3ru/deppi_novo/security/code-scanning/83)
- [ ] Identificar versões afetadas e corrigidas, dependências diretas/transitivas e todos os caminhos na árvore.
- [ ] Aplicar atualização compatível; Corrigir todas as ocorrências transitivas e validar build, lint e testes.
- [ ] Cumprir os critérios de aceite comuns.

### SEC-NEXT-04 — P1: qs
Severidade: Média. Status: pendente.
- [ ] [Alerta #82](https://github.com/c1c3ru/deppi_novo/security/code-scanning/82)
- [ ] Identificar versões afetadas e corrigidas, dependências diretas/transitivas e todos os caminhos na árvore.
- [ ] Aplicar atualização compatível; Validar serialização de arrays e tratamento de erros.
- [ ] Cumprir os critérios de aceite comuns.

### SEC-NEXT-05 — P1: Nodemailer
Severidade: Média. Status: pendente.
- [ ] [Alerta #80](https://github.com/c1c3ru/deppi_novo/security/code-scanning/80)
- [ ] [Alerta #79](https://github.com/c1c3ru/deppi_novo/security/code-scanning/79)
- [ ] [Alerta #78](https://github.com/c1c3ru/deppi_novo/security/code-scanning/78)
- [ ] Identificar versões afetadas e corrigidas, dependências diretas/transitivas e todos os caminhos na árvore.
- [ ] Aplicar atualização compatível; Validar endereçamento e destinatários em ambiente de teste.
- [ ] Cumprir os critérios de aceite comuns.

### SEC-NEXT-06 — P1: fast-uri
Severidade: Média / baixa. Status: pendente.
- [ ] [Alerta #74](https://github.com/c1c3ru/deppi_novo/security/code-scanning/74)
- [ ] [Alerta #73](https://github.com/c1c3ru/deppi_novo/security/code-scanning/73)
- [ ] [Alerta #76](https://github.com/c1c3ru/deppi_novo/security/code-scanning/76)
- [ ] [Alerta #75](https://github.com/c1c3ru/deppi_novo/security/code-scanning/75)
- [ ] Identificar versões afetadas e corrigidas, dependências diretas/transitivas e todos os caminhos na árvore.
- [ ] Aplicar atualização compatível; Validar normalização de URI, schemas e políticas de segurança.
- [ ] Cumprir os critérios de aceite comuns.

### SEC-NEXT-07 — P1: sanitize-html
Severidade: Média / baixa. Status: pendente.
- [ ] [Alerta #67](https://github.com/c1c3ru/deppi_novo/security/code-scanning/67)
- [ ] [Alerta #66](https://github.com/c1c3ru/deppi_novo/security/code-scanning/66)
- [ ] [Alerta #68](https://github.com/c1c3ru/deppi_novo/security/code-scanning/68)
- [ ] Identificar versões afetadas e corrigidas, dependências diretas/transitivas e todos os caminhos na árvore.
- [ ] Aplicar atualização compatível; Validar sanitização de meta, noscript e SVG.
- [ ] Cumprir os critérios de aceite comuns.

### SEC-NEXT-08 — P1: Quill
Severidade: Média. Status: pendente.
- [ ] [Alerta #3](https://github.com/c1c3ru/deppi_novo/security/code-scanning/3)
- [ ] Identificar versões afetadas e corrigidas, dependências diretas/transitivas e todos os caminhos na árvore.
- [ ] Aplicar atualização compatível; Verificar compatibilidade Angular/editor e exportação HTML segura.
- [ ] Cumprir os critérios de aceite comuns.

### SEC-NEXT-09 — P2: DOMPurify
Severidade: Baixa. Status: pendente.
- [ ] [Alerta #71](https://github.com/c1c3ru/deppi_novo/security/code-scanning/71)
- [ ] [Alerta #70](https://github.com/c1c3ru/deppi_novo/security/code-scanning/70)
- [ ] [Alerta #69](https://github.com/c1c3ru/deppi_novo/security/code-scanning/69)
- [ ] Identificar versões afetadas e corrigidas, dependências diretas/transitivas e todos os caminhos na árvore.
- [ ] Aplicar atualização compatível; Validar configurações e integração com o editor.
- [ ] Cumprir os critérios de aceite comuns.

## Critérios de aceite comuns
- [ ] Registrar advisory, versões anterior/corrigida e evidência de resolução para cada alerta.
- [ ] Usar npm ls/npm explain; atualizar manifestos quando necessário e regenerar lockfiles via npm; não usar npm audit fix --force indiscriminadamente.
- [ ] Executar npm ci, testes, lint, build e auditoria/Trivy para frontend e backend conforme escopo.
- [ ] Revisar regressões, manter PRs de segurança independentes do PR editorial #80 e verificar alertas na main após merge.
- [ ] Não suprimir alertas como substituto da correção; documentar bloqueios e mitigação caso não exista versão compatível.

## Ordem de execução
1. P0: multer e body-parser.
2. P1: demais dependências de severidade média, incluindo alertas baixos associados.
3. P2: DOMPurify.
4. Revisão final e reavaliação da CI/Trivy.

A criação de Issues individuais ficou bloqueada porque o recurso Issues está desabilitado no repositório (HTTP 410). Este arquivo é o backlog de referência; não implica alteração das dependências ou encerramento dos alertas.
