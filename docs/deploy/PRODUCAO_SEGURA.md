# Deploy seguro de produção

## Antes de habilitar
- Verificar runner online em Settings > Actions > Runners. Executar `sudo ./svc.sh status` em /home/deppi/actions-runner.
- Verificar que o Compose instalado em /home/deppi/deppi_novo corresponde ao projeto existente e que .env existe com credenciais válidas. O script não sobrescreve o .env.
- Confirmar mounts reais de uploads e PostgreSQL, espaço disponível para backup e backup externo dos PDFs; testar restauração em ambiente isolado.
- Revisar migrações de banco: rollback automático restaura somente a imagem, nunca reverte dados ou schema.
- Confirmar acesso GHCR ao namespace do repositório. A implantação usa o digest da imagem publicada no próprio run, não a tag main de outro namespace.
- Manter staging desabilitado até isolar seu runner e diretório; hoje compartilha o caminho de produção.
- Após CI verde e revisão, definir SELF_HOSTED_DEPLOY=true e executar CI/CD Pipeline > Run workflow na main.
- Validar https://deppi.maracanau.ifce.edu.br/anais/expediente no navegador (telefone e link tel:), API, PDFs existentes e health check. O smoke test HTTP não valida o conteúdo renderizado do Angular.
- Não executar docker compose down -v, prune de volumes ou limpeza destrutiva do checkout.

## Limites
A declaração de volumes no Compose não comprova os mounts do servidor. O script verifica isso antes de qualquer troca de container. O backup de banco é local e não substitui cópia externa de uploads. Não houve acesso ao runner real nem execução em produção durante a preparação deste PR. O Compose instalado permanece como fonte da configuração de infraestrutura; sua atualização exige revisão operacional separada.

## Incidente de 01/12/2026
- Endpoint de readiness correto: /health (JSON status=ok); /api/health retorna 404.
- Backend levou 183 segundos após início do Nginx no rollback observado. A espera local passa a 600 segundos por tentativa, inclusive rollback; job limitado a 40 minutos.
- Pré-check da versão atual antes da recriação; saúde local via porta 4000. Validação pública separada, sem rollback automático por falha exclusiva de proxy externo.
- Backup periódico estava parado (exit 127; causa e correção em "Backup diário do banco") e /metrics retornava 404. Investigar separadamente, sem alterar volumes nem reiniciar serviços durante este hotfix.
- Confirmar conteúdo dos Anais pelo navegador após deploy. HTTP 200 da SPA não comprova conteúdo renderizado.

## Backup diário do banco
O container `deppi-backup` roda `scripts/backup.sh` ao iniciar e depois a cada 24 horas (15 minutos, se falhar). Cada execução grava um `deppi-<data UTC>.dump` no volume `backups`, confere se o arquivo é legível e só então apaga os automáticos com mais de 30 dias (`BACKUP_RETENTION_DAYS`).

- **Conferir:** `docker compose ps backup` deve mostrar `healthy`; `unhealthy` significa nenhum backup nas últimas 26 horas. Detalhes em `docker logs --tail 20 deppi-backup`.
- **Backup na hora:** `docker exec deppi-backup sh /scripts/backup.sh`
- **Copiar para fora do container:** `docker cp deppi-backup:/backups/ARQUIVO.dump .` (contém dados de usuários).
- **Testar a restauração**, sem tocar no banco do site:
  ```
  docker exec deppi-postgres createdb -U deppi teste_restauracao
  docker exec deppi-backup cat /backups/ARQUIVO.dump | docker exec -i deppi-postgres pg_restore -U deppi -d teste_restauracao --exit-on-error
  docker exec deppi-postgres psql -U deppi -d teste_restauracao -c "SELECT count(*) FROM revista_artigos"
  docker exec deppi-postgres dropdb -U deppi teste_restauracao
  ```
- **Limites:** os dumps ficam no mesmo servidor e não incluem o volume `uploads` (PDFs e imagens). As duas coisas precisam de cópia externa. As variáveis `BACKUP_SCHEDULE` e `BACKUP_S3_*` do `.env.example` não são usadas.

O serviço ficou parado porque `scripts/backup.sh` estava no `.gitignore` e nunca foi versionado. Sem o arquivo, o Docker cria uma pasta no lugar dele e o container não inicia (código 127).

## Site fora do ar
O workflow `Monitor do site` testa o site a cada 15 minutos, de fora do servidor. Após três falhas seguidas, abre a issue "Site do DEPPI fora do ar" e a fecha quando o site volta. O GitHub pode atrasar execuções agendadas e as desativa após 60 dias sem atividade no repositório.

1. `docker ps -a --filter name=deppi-app` mostra se o container existe.
2. Se ele não existir, recrie-o: `cd /home/deppi/deppi_novo && docker compose up -d --no-deps --no-build app`. O próximo deploy também o recria, desde que o banco esteja no ar e o volume `uploads` exista.
3. Se existir e estiver parado, veja `docker logs --tail 80 deppi-app` antes de iniciá-lo. O deploy não religa um container parado, porque a parada pode ter sido intencional.

### Incidente de 17/12/2026
A máquina virtual desligou de forma brusca e corrompeu os metadados de containers do Docker, que deixou de carregá-los (`failed to load container` em `journalctl -u docker`). O site ficou fora até 28/12, porque o deploy exigia o app já existente e não havia aviso de queda.
