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
- Backup periódico estava parado (exit 127) e /metrics retornava 404. Investigar separadamente, sem alterar volumes nem reiniciar serviços durante este hotfix.
- Confirmar conteúdo dos Anais pelo navegador após deploy. HTTP 200 da SPA não comprova conteúdo renderizado.
