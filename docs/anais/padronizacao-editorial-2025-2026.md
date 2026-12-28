# Padronização editorial dos Anais — 2025/2026

## Escopo
- Vol. 1 (2025): **I Mostra Científica** do IFCE Campus Maracanaú.
- Vol. 2 (2026): **II Mostra Científica** do IFCE Campus Maracanaú.
- Evento: **Semana da Integração Científica** (denominação solicitada para os Anais).
- Navegação: **Coleção de volumes** (rota /anais/edicoes preservada).
- Afiliações exibidas no corpo editorial: IFCE Campus Maracanaú, exceto Kalleu Fernando de Alencar Carvalho (UFC — doutorando), conforme indicação editorial. Validar individualmente com a comissão antes de publicação formal.

## Fonte dos contatos
Portal institucional do campus: https://portal.ifce.edu.br/campus/maracanau/contatos/
- Avenida Vice-Presidente José Alencar, s/n, Bairro Jereissati I, Maracanaú – CE, CEP 61939-140, Brasil.
- Telefone institucional do DEPPI: (85) 3512-8733.
- Site: https://portal.ifce.edu.br/campus/maracanau/
Observação: documentos institucionais mais antigos usam a denominação Avenida Parque Central. O endereço adotado é o do portal institucional atual.

## Conteúdo do banco — operação pendente (não presumir IDs)
O cabeçalho **Vol. {{ volume }} ({{ ano }})** e o título de cada edição são fornecidos pela API a partir de `revista_edicoes`. Corrigir **os registros existentes** pela tela autenticada de edição, sem recriar registros ou perder os trabalhos relacionados:
1. Localizar o volume 1 e verificar ano, status e vínculo com trabalhos. Alterar o ano para **2025** e o título para **I Mostra Científica do IFCE Campus Maracanaú**, preservando ID e status.
2. Localizar o volume 2 e padronizar ano **2026** e título **II Mostra Científica do IFCE Campus Maracanaú**, preservando ID e status.
3. Conferir que não exista outro registro em conflito com `(volume, ano)`; realizar backup e revisar o resultado após salvar.
4. Conferir todas as páginas e as sugestões de citação, que consomem o ano da edição salvo no banco.

## Editais por edição — operação pendente
A aplicação já implementa `revista_edicoes.edital_url`, rota/API, validação de links e upload do PDF, botão no catálogo e seção **Documentos da edição**. Não foram encontrados arquivos de edital específicos de 2025 e 2026 entre os arquivos de origem analisados. Para disponibilizá-los:
1. Obter os dois editais oficiais e validar sua autenticidade, versão e ano; não associar um edital de outra seleção.
2. Acessar **Coleção de volumes > Editar edição > Edital da edição**.
3. Colar o link oficial http(s) ou enviar o PDF correspondente; salvar sem alterar o status indevidamente.
4. Testar como visitante os links do volume 1/2025 e volume 2/2026, a abertura do PDF e os retornos HTTP.
5. Registrar fonte, responsável pela conferência e data da publicação.

## Critérios de aceite e não regressão
- Ano de 2025 consistente em todos os componentes que exibem a edição, **após corrigir o dado persistido**.
- Nomes I/II da Mostra visíveis sem depender do título cadastrado e títulos persistidos corrigidos pela equipe editorial.
- Navegação preserva as URLs antigas e as regras de acesso público/admin.
- Expediente apresenta endereço completo, telefone e URL clicáveis.
- Corpo editorial apresenta afiliação, inclusive exceção da UFC.
- Editais só são publicados após confirmação de links/PDFs oficiais.
- Executar `npm test -- --watch=false`, `npm run lint` e build Angular, além dos testes do backend, conforme scripts do projeto. Verificar CI antes de fazer merge.

## Observação
As mudanças na interface **não** constituem uma migração de banco de dados. Não executar uma alteração automática por volume sem conhecer os registros existentes.

## Próxima tarefa prioritária — EDIT-NEXT-01

**Status:** pendente, execução programada para o próximo ciclo editorial (sem data definida).

- [ ] Identificar o registro existente do Vol. 1 (2026) em `revista_edicoes` e confirmar que corresponde à I Mostra Científica de 2025.
- [ ] Verificar conflitos com Vol. 1 (2025), registrar estado anterior e efetuar backup.
- [ ] Atualizar o ano para 2025 e o título para I Mostra Científica do IFCE Campus Maracanaú, preservando ID, status e vínculos com artigos.
- [ ] Validar respostas da API, página inicial, coleção, detalhes da edição e citações dos artigos.
- [ ] Confirmar ausência de duplicidade e perda de dados; documentar evidências antes de encerrar a tarefa.

Não executar atualização indiscriminada por volume nem recriar a edição. Esta tarefa não implica alteração já realizada no banco de produção.

### Como executar (no servidor de produção)

O script `scripts/corrigir-vol1-2025.sh` faz a correção com as verificações acima. Ele não roda no deploy: precisa ser chamado por uma pessoa.

1. Consultar, sem gravar nada: `bash scripts/corrigir-vol1-2025.sh`. Conferir pelos trabalhos listados que o Vol. 1 é a I Mostra Científica e anotar o ID.
2. Corrigir: `bash scripts/corrigir-vol1-2025.sh --aplicar ID`. O script faz e confere o backup, altera só ano e título numa transação e desfaz tudo se qualquer outro dado mudar. Ele recusa edição que não seja o Vol. 1 e recusa volume 1 duplicado.
3. Conferir no navegador a página inicial, a coleção, a página da edição e o "Como citar" de um trabalho.
4. Anexar à issue #90 o arquivo de evidências. O backup (`.dump`) contém dados de usuários e **não** deve ser anexado.

Backup e evidências ficam em `~/deppi-deploy-backups`. Para voltar atrás, usar "Editar edição" com o ano e o título anteriores, registrados na linha "Antes" das evidências.

Teste do script, com um PostgreSQL acessível pelas variáveis `PG*`: `bash scripts/test-corrigir-vol1-2025.sh`.
