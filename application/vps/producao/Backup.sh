#!/usr/bin/env bash
# shellcheck disable=SC2154
# Carregado por Operar.sh sob a mesma trava. Nunca importar ambiente como código.
destino_remoto() {
  [[ $1 =~ ^s3:https://[A-Za-z0-9.-]+(:[0-9]{1,5})?/[a-z0-9][a-z0-9.-]+(/[A-Za-z0-9._-]+)*$ ]] &&
    [[ $1 != *..* && $1 != *localhost* && $1 != *127.0.0.1* && $1 != *"$CARE_IPV4"* ]]
}
carregar_backup() {
  command -v restic >/dev/null || falhar 'Instale restic na VPS.'
  local pasta=${1:-$privado/restic}
  [[ -s $pasta/senha ]] || falhar 'Configure o repositório primeiro.'
  export RESTIC_REPOSITORY RESTIC_PASSWORD_FILE AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_DEFAULT_REGION
  RESTIC_REPOSITORY=$(cat "$pasta/repositorio")
  destino_remoto "$RESTIC_REPOSITORY" || falhar 'Use S3 externo com HTTPS.'
  RESTIC_PASSWORD_FILE=$pasta/senha
  AWS_ACCESS_KEY_ID=$(cat "$pasta/acesso")
  AWS_SECRET_ACCESS_KEY=$(cat "$pasta/segredo")
  AWS_DEFAULT_REGION=$(cat "$pasta/regiao")
  export AWS_REGION="$AWS_DEFAULT_REGION"
}
configurar_backup() (
  command -v restic >/dev/null || falhar 'Instale restic na VPS.'
  local pasta repo senha confirmar acao_repo regiao
  pasta=$(mktemp -d "$privado/.config.XXXXXXXX")
  trap 'rm -rf -- "$pasta"' EXIT
  read -r -p 'Repositório exclusivo s3:https://endpoint/bucket/pasta: ' repo
  destino_remoto "$repo" || falhar 'Confira o endpoint HTTPS e o bucket externo.'
  read -r -p 'Região S3 informada pelo provedor: ' regiao
  [[ $regiao =~ ^[a-zA-Z0-9-]{1,50}$ ]] || falhar 'Região inválida.'
  salvar "$pasta/repositorio" "$repo"
  salvar "$pasta/regiao" "$regiao"
  segredo 'ID de acesso S3: ' > "$pasta/acesso"
  segredo 'Segredo de acesso S3: ' > "$pasta/segredo"
  senha=$(segredo 'Senha independente do restic, já guardada fora da VPS (24+ caracteres): ')
  confirmar=$(segredo 'Confirme a senha do repositório: ')
  [[ $senha == "$confirmar" && ${#senha} -ge 24 ]] || falhar 'Senha curta ou confirmação incorreta.'
  salvar "$pasta/senha" "$senha"
  unset senha confirmar
  carregar_backup "$pasta"
  read -r -p 'Digite NOVO para inicializar um prefixo vazio, ou EXISTENTE para reconectar: ' acao_repo
  case "$acao_repo" in
    NOVO) restic init ;;
    EXISTENTE) restic snapshots --quiet >/dev/null ;;
    *) falhar 'Cancelado.' ;;
  esac
  if [[ -d $privado/restic ]]; then
    mv "$privado/restic" "$privado/restic-anterior-$(date +%s%N)"
  fi
  mv "$pasta" "$privado/restic"
  rm -f "$privado/ultimo-backup" "$privado/ultimo-teste"
  echo 'Configuração gravada. Execute Backup e TestarRestauracao.'
)
espaco() {
  local livre
  livre=$(df -Pk "$raiz" | awk 'NR==2{print $4}')
  (( livre >= 4*1024*1024 )) || falhar 'Menos de 4 GiB livres. Confira o armazenamento.'
}
backup() (
  carregar_backup
  espaco
  local pasta
  pasta=$(mktemp -d "$raiz/.copia.XXXXXXXX")
  trap 'rm -rf -- "$pasta"' EXIT
  cd "$pasta" || exit 1
  # 8.3 grava arquivos imutáveis antes do commit de cada referência.
  # Capturar primeiro o banco. Um envio simultâneo pode deixar um binário extra.
  compor exec -T banco pg_dump -U postgres -d carebygabi -Fc > banco.dump
  compor exec -T banco pg_restore -l < banco.dump >/dev/null
  mkdir anexos
  compor run --rm --no-deps -T --entrypoint tar backend -C /dados/anexos --exclude='*.tmp' -cf - . |
    tar --no-same-owner -xf - -C anexos
  [[ -z $(find anexos ! -type f ! -type d -print -quit) ]] || falhar 'Tipo inesperado na pasta de anexos.'
  printf '%s\n' "$VERSAO" > versao
  sha256sum banco.dump versao > SHA256SUMS
  restic --quiet backup --host carebygabi-prod --tag clinica84 .
  salvar "$privado/ultimo-backup" "$(date +%s)"
  echo 'Snapshot criptografado enviado. Nenhum histórico foi podado.'
)
testar_restauracao() (
  carregar_backup
  espaco
  local pasta pg='' banco_ok=false
  pasta=$(mktemp -d "$raiz/.ensaio.XXXXXXXX")
  trap 'if [[ -n $pg ]]; then docker rm -fv "$pg" >/dev/null || true; fi; rm -rf -- "$pasta"' EXIT
  restic --quiet restore latest --host carebygabi-prod --tag clinica84 --target "$pasta"
  cd "$pasta" || exit 1
  [[ -f banco.dump && -f versao && -d anexos && -f SHA256SUMS ]] || falhar 'Snapshot incompleto.'
  sha256sum -c SHA256SUMS
  # Sem portas, rede ou montagem dos volumes reais. Só socket Unix no contêiner descartável.
  pg=$(docker run --rm -d --network none --memory 640m --cpus 0.80 -e POSTGRES_HOST_AUTH_METHOD=trust postgres:17.12-bookworm -c listen_addresses=)
  for _ in {1..90}; do
    if docker exec "$pg" sh -ec 'test "$(cat /proc/1/comm)" = postgres && pg_isready -q -U postgres'; then banco_ok=true; break; fi
    sleep 1
  done
  [[ $banco_ok == true ]] || falhar 'Banco isolado indisponível.'
  docker exec "$pg" psql -X -U postgres -v ON_ERROR_STOP=1 -c 'CREATE ROLE care' >/dev/null
  docker exec "$pg" createdb -U postgres -O care ensaio
  docker exec -i "$pg" pg_restore -U postgres --role=care -d ensaio --no-owner --no-acl -e < banco.dump
  local -a consulta=(docker exec "$pg" psql -X -U postgres -d ensaio -Atq -v ON_ERROR_STOP=1)
  [[ $("${consulta[@]}" -c 'SELECT count(*) FROM usuarios WHERE ativo') == 1 ]] || falhar 'Conta ativa não confirmada no ensaio.'
  "${consulta[@]}" -c 'SELECT count(*) FROM pacientes' >/dev/null
  "${consulta[@]}" -c 'SELECT chave_armazenamento,checksum_sha256,tamanho_bytes FROM arquivos' > referencias
  local chave soma bytes lidos=0
  while IFS='|' read -r chave soma bytes; do
    [[ $chave =~ ^[a-f0-9-]{36}\.bin$ && $soma =~ ^[a-f0-9]{64}$ && $bytes =~ ^[0-9]+$ ]] || falhar 'Referência inválida no ensaio.'
    [[ -f anexos/$chave && ! -L anexos/$chave && $(stat -c %s "anexos/$chave") == "$bytes" ]] || falhar 'Anexo ausente ou incompleto.'
    printf '%s  %s\n' "$soma" "anexos/$chave" | sha256sum --status -c - || falhar 'Anexo divergente.'
    lidos=$((lidos+1))
  done < referencias
  salvar "$privado/ultimo-teste" "$(date +%s)"
  echo "Restauração em banco isolado concluída. Anexos conferidos: $lidos."
)
agendar() {
  recente ultimo-backup 86400
  recente ultimo-teste 86400
  for tarefa in Backup TestarRestauracao; do
    local hora=02:15:00
    [[ $tarefa == Backup ]] || hora='Sun *-*-* 04:45:00'
    local unidade=/etc/systemd/system/carebygabi-prod-$tarefa
    cat > "$unidade.service" <<UNIT
[Unit]
Description=CareByGabi producao $tarefa
After=docker.service network-online.target
Requires=docker.service
Wants=network-online.target
[Service]
Type=oneshot
UMask=0077
ExecStart=/bin/bash $raiz/Operar.sh $tarefa
TimeoutStartSec=3h
UNIT
    cat > "$unidade.timer" <<UNIT
[Unit]
Description=CareByGabi producao $tarefa
[Timer]
OnCalendar=$hora America/Sao_Paulo
Persistent=true
[Install]
WantedBy=timers.target
UNIT
    chmod 644 "$unidade.service" "$unidade.timer"
  done
  systemctl daemon-reload
  systemctl enable --now carebygabi-prod-Backup.timer carebygabi-prod-TestarRestauracao.timer
}
recente() {
  local marca=0 agora
  agora=$(date +%s)
  [[ ! -f $privado/$1 ]] || marca=$(cat "$privado/$1")
  if [[ ! $marca =~ ^[0-9]+$ ]] || (( marca < 1 || marca > agora || agora - marca > $2 )); then falhar "Ausente ou desatualizado: $1."; fi
  echo "$1 em $(date -u -d "@$marca" +%FT%TZ)"
}
prontidao() {
  carregar_backup
  recente ultimo-backup 100800
  recente ultimo-teste 691200
  for tarefa in Backup TestarRestauracao; do
    systemctl is-enabled --quiet "carebygabi-prod-$tarefa.timer" || falhar 'Ative Agendar.'
    systemctl is-active --quiet "carebygabi-prod-$tarefa.timer" || falhar 'Timer inativo.'
    if systemctl is-failed --quiet "carebygabi-prod-$tarefa.service"; then falhar "Falha de agenda: $tarefa"; fi
  done
  espaco
}
