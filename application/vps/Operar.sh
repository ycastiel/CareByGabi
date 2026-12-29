#!/usr/bin/env bash
# Só para o projeto carebygabi-teste. Executado com sudo pelo publicador.
set -Eeuo pipefail
umask 077
export LC_ALL=C
unset COMPOSE_FILE COMPOSE_PROFILES COMPOSE_PROJECT_NAME COMPOSE_ENV_FILES DOCKER_HOST DOCKER_CONTEXT
raiz=/srv/aplicacoes/carebygabi-teste
privado=$raiz/privado
projeto=carebygabi-teste
acao=${1:-}
modo=${3:-oculto}
if [[ $modo == visivel ]]; then echo 'ATENCAO: dados digitados aparecem no terminal. Nao compartilhe a transcricao.'; fi
origem=$(cd "$(dirname "$0")" && pwd -P)
falhar() { printf 'Falha: %s\n' "$*" >&2; exit 1; }
etapa() { printf '\n>> %s\n' "$*"; }
trap 'echo "Falha na etapa $acao, linha $LINENO. Nenhum volume foi apagado." >&2' ERR
[[ $EUID == 0 ]] || falhar "Execute via sudo."
[[ ! -L $raiz ]] || falhar "O destino não pode ser link."
exec 9>/run/lock/carebygabi-teste.lock
flock -n 9 || falhar "Há outra operação em andamento."
if [[ $acao == Publicar ]]; then
  command -v openssl >/dev/null
  command -v curl >/dev/null
  docker compose version
  disponivel=$(awk '/^MemAvailable:/{print $2}' /proc/meminfo)
  livre=$(df -Pk /srv | awk 'NR==2{print $4}')
  echo "Memória disponível: $((disponivel / 1024)) MiB. Disco em /srv: $((livre / 1024)) MiB livres."
  (( disponivel >= 2304*1024 && livre >= 6*1024*1024 )) || falhar "Margem inicial insuficiente para esta configuração. Meça a carga antes de ajustar os limites."
  if [[ -d $raiz && ! -f $raiz/.gerenciado ]]; then
    falhar "Destino já existe e não pertence ao publicador."
  fi
  if [[ ! -e $raiz ]]; then
    [[ -z $(docker ps -aq --filter "label=com.docker.compose.project=$projeto") ]] || falhar 'Projeto já existente.'
    [[ -z $(docker volume ls -q --filter "name=^${projeto}_") ]] || falhar 'Volumes já existentes.'
    install -d -m 700 "$raiz"
    touch "$raiz/.gerenciado"
  fi
  install -d -m 700 "$privado" "$raiz/versoes" "$raiz/copias"
else
  [[ -f $raiz/.gerenciado ]] || falhar "Nenhuma instalação reconhecida."
fi

selecionar() {
  local id=$1
  [[ $id =~ ^[0-9a-f]{12,40}-[0-9]{14}$ && -f $raiz/versoes/$id/Compose.yaml ]] || falhar "Versão desconhecida."
  export VERSAO=$id PRIVADO=$privado
  export CARE_HOST
  CARE_HOST=$(cat "$privado/host")
  export CARE_PORT=443 CARE_ORIGEM="https://$CARE_HOST"
  if duck; then CARE_PORT=8443; CARE_ORIGEM="https://$CARE_HOST:8443"; fi
  dir=$raiz/versoes/$id
}
compor() {
  local arquivos=(-f "$dir/Compose.yaml")
  if duck; then
    [[ -f $dir/DuckDNS.yaml ]] || falhar 'Versão sem suporte ao DuckDNS.'
    arquivos+=(-f "$dir/DuckDNS.yaml")
  elif [[ -s $privado/tunel ]]; then arquivos+=(-f "$dir/Tunel.yaml"); fi
  docker compose --env-file /dev/null -p "$projeto" "${arquivos[@]}" "$@"
}
salvar() { printf '%s\n' "$2" > "$1.tmp"; mv -f "$1.tmp" "$1"; }
ler_host() {
  local h
  read -r -p 'Hostname de teste (Enter para carebygabi.duckdns.org): ' h
  h=${h:-carebygabi.duckdns.org}
  [[ ${#h} -le 253 && $h =~ ^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$ ]] || falhar "Hostname inválido."
  salvar "$privado/host" "$h"
}
segredo() {
  local valor
  if [[ $modo == visivel ]]; then
    IFS= read -r -p "[VISIVEL] $1" valor || return 1
  else
    IFS= read -rs -p "$1" valor || return 1
    printf '\n' >&2
  fi
  [[ -n $valor ]] || falhar 'Valor vazio.'
  printf 'Recebido (%s caracteres).\n' "${#valor}" >&2
  printf %s "$valor"
}
sql() { compor exec -T banco psql -X -v ON_ERROR_STOP=1 -U postgres -d carebygabi -Atq "$@"; }
banco() {
  compor up -d --wait --wait-timeout 150 banco
  if [[ ! -f $privado/role-ok ]]; then
    local senha
    senha=$(cat "$privado/api/DB_PASSWORD")
    [[ $senha =~ ^[a-f0-9]{64}$ ]] || falhar "Segredo de banco inválido."
    if [[ $(sql -c "SELECT count(*) FROM pg_roles WHERE rolname='care'") == 0 ]]; then
      sql -c 'CREATE ROLE care LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION'
    fi
    # psql sem TTY lê as duas confirmações da entrada padrão.
    printf '%s\n%s\n' "$senha" "$senha" | sql -c '\password care'
    sql -c 'ALTER DATABASE carebygabi OWNER TO care'
    touch "$privado/role-ok"
  fi
}
bootstrap() {
  [[ -f $privado/concluido ]] && return 0
  local email senha repetir
  email=$(segredo 'E-mail da conta da revisão: ')
  [[ $email =~ ^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,63}$ && ${#email} -le 320 ]] || falhar "E-mail inválido."
  senha=$(segredo 'Senha exclusiva aleatória (20 a 72 caracteres ASCII): ')
  repetir=$(segredo 'Repita a senha: ')
  # shellcheck disable=SC2016
  [[ $senha == "$repetir" && $senha =~ ^[[:graph:]]{20,72}$ && $senha != *'${'* ]] || falhar "Senhas divergem ou formato inválido."
  printf '%s' 'Profissional de teste' > "$privado/api/CAREBYGABI_BOOTSTRAP_NOME"
  printf '%s' "$email" > "$privado/api/CAREBYGABI_BOOTSTRAP_EMAIL"
  printf '%s' "$senha" > "$privado/api/CAREBYGABI_BOOTSTRAP_PASSWORD"
  chown 10001:10001 "$privado/api"/CAREBYGABI_BOOTSTRAP_*
  chmod 600 "$privado/api"/CAREBYGABI_BOOTSTRAP_*
}
validar() {
  etapa "Verificando web, API, acesso anônimo e permissões dos anexos"
  compor exec -T backend test -w /dados/anexos
  # shellcheck disable=SC2016
  compor exec -T web sh -ec '
    wget -qO- http://127.0.0.1:8080/ | grep -q "id=\"root\""
    wget -qO- http://127.0.0.1:8080/api/auth/csrf | grep -q "\"token\""
    erro=$(wget -S -O /dev/null http://127.0.0.1:8080/api/auth/me 2>&1 || :)
    echo "$erro" | grep -q " 401 "
  '
  compor ps
  echo "Verificações internas concluídas. Teste o acesso HTTPS separadamente."
}
duck() { [[ $CARE_HOST == carebygabi.duckdns.org ]]; }
preparar_entrada() {
  local troca token pasta=$privado/duck
  if [[ -s $pasta/token ]]; then
    read -r -p 'Enter conserva o token DuckDNS. TROCAR substitui somente o token: ' troca
    [[ -n $troca ]] || return 0
    [[ $troca == TROCAR ]] || falhar 'Cancelado.'
  fi
  token=$(segredo 'Token DuckDNS (sem espaços): ')
  [[ $token =~ ^[a-zA-Z0-9_-]{20,128}$ ]] || falhar 'Formato do token inválido.'
  install -d -m 700 "$pasta"
  salvar "$pasta/token" "$token"
  unset token
}
# Recuperação local à VPS, para a instalação com uma única profissional ativa.
recuperar() {
  local conta nova repetir hash id
  validar
  [[ $(sql -c 'SELECT count(*) FROM usuarios WHERE ativo') == 1 ]] || falhar 'Exige exatamente uma conta ativa.'
  conta=$(segredo 'Confirme o e-mail cadastrado na aplicação: ')
  [[ $conta =~ ^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,63}$ ]] || falhar 'E-mail inválido.'
  id=$(printf "SELECT id FROM usuarios WHERE ativo AND lower(email)=lower('%s');\n" "$conta" | sql)
  [[ $id =~ ^[0-9a-f-]{36}$ ]] || falhar 'Conta não encontrada.'
  nova=$(segredo 'Nova senha aleatória e exclusiva de 20 a 64 letras e números: ')
  repetir=$(segredo 'Confirme a nova senha: ')
  [[ $nova == "$repetir" && $nova =~ ^[a-zA-Z0-9]{20,64}$ ]] || falhar 'Confira os caracteres e a confirmação.'
  hash=$(printf '%s\n' "$nova" | compor exec -T web caddy hash-password --algorithm bcrypt --bcrypt-cost 12)
  unset nova repetir
  [[ $hash =~ ^\$2[aby]\$12\$[./A-Za-z0-9]{53}$ ]] || falhar 'Não foi possível gerar a senha.'
  fechar
  compor stop web backend
  sql <<SQL
BEGIN;
LOCK TABLE usuarios IN SHARE ROW EXCLUSIVE MODE;
DO \$redefinir\$
BEGIN
  IF (SELECT count(*) FROM usuarios WHERE ativo) <> 1 THEN RAISE EXCEPTION 'Contas alteradas'; END IF;
  UPDATE usuarios SET senha_hash='$hash', atualizado_em=NOW()
    WHERE id='$id' AND ativo AND lower(email)=lower('$conta');
  IF NOT FOUND THEN RAISE EXCEPTION 'Conta alterada'; END IF;
  INSERT INTO logs_auditoria(usuario_id,acao,entidade,entidade_id,sucesso)
    VALUES ('$id','SENHA_REDEFINIDA_ADMIN','USUARIO','$id',TRUE);
END;
\$redefinir\$;
COMMIT;
SQL
  unset hash
  echo 'Senha redefinida. Sessões encerradas. A entrada permanece fechada.'
  subir
  echo 'Após conferir a validação, execute Abrir.'
}
checar_entrada() {
  local rota codigo esperado teste
  teste=$(mktemp -d "$privado/sonda.XXXXXXXX")
  for rota in / /api/auth/csrf /api/auth/me /api/pacientes /api/auth/sessoes; do
    case "$rota" in
      /|/api/auth/csrf) esperado=200 ;;
      *) esperado=401 ;;
    esac
    if ! codigo=$(curl --noproxy '*' --silent --max-time 6 --resolve "$CARE_HOST:8443:154.64.32.250" -D "$teste/headers" -o "$teste/body" -w '%{http_code}' "https://$CARE_HOST:8443$rota"); then
      rm -rf -- "$teste"
      return 1
    fi
    if [[ $codigo != "$esperado" ]] || grep -qi '^www-authenticate:' "$teste/headers" ||
       { [[ $rota == / ]] && ! grep -q 'id="root"' "$teste/body"; } ||
       { [[ $rota == /api/auth/csrf ]] && ! grep -q '"token"' "$teste/body"; }; then
      echo "Resposta inesperada em $rota (HTTP $codigo)." >&2
      rm -rf -- "$teste"
      return 2
    fi
  done
  rm -rf -- "$teste"
}
abrir_duck() {
  local confirmado resultado ips
  validar
  ips=$(getent ahostsv4 "$CARE_HOST" | awk '{print $1}' | sort -u)
  [[ $ips == 154.64.32.250 ]] || falhar 'Confira o IPv4 no DuckDNS e aguarde o DNS.'
  echo "Somente dados fictícios. Abrir publica HTTPS em $CARE_HOST:8443 com login exclusivo pela aplicação."
  read -r -p 'Digite o hostname sem porta para confirmar: ' confirmado
  [[ $confirmado == "$CARE_HOST" ]] || falhar 'Cancelado.'
  fechar
  compor build entrada-https
  preparar_entrada
  etapa 'Conferindo execução do Caddy com as restrições do contêiner, antes de abrir a porta'
  compor run --rm -T --no-deps --entrypoint sh entrada-https -ec 'caddy list-modules | grep -Fx dns.providers.duckdns'
  # shellcheck disable=SC2016
  compor run --rm -T --no-deps --entrypoint sh entrada-https -ec '
    DUCKDNS_API_TOKEN=$(cat /credencial/token)
    export DUCKDNS_API_TOKEN
    caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile
  '
  etapa 'Aguardando emissão HTTPS e verificando login e bloqueio anônimo da API'
  trap 'fechar || true' EXIT
  compor up -d --no-deps --no-build --force-recreate entrada-https
  for _ in {1..100}; do
    if checar_entrada; then
      trap - EXIT
      echo "TLS confirmado. Login e CSRF disponíveis, API privada e sem desafio Basic. Teste de outra rede https://$CARE_HOST:8443/"
      return 0
    else
      resultado=$?
      [[ $resultado == 1 ]] || falhar 'Resposta inesperada sem credenciais. Fechando entrada.'
    fi
    sleep 4
  done
  falhar 'HTTPS não confirmado. Confira DNS, token e saída para DNS e ACME antes de repetir.'
}
fechar() {
  if duck; then compor stop entrada-https
  elif [[ -s $privado/tunel ]]; then compor stop tunel; fi
}
subir() {
  compor config --quiet
  banco
  compor up -d --no-build --wait --wait-timeout 210 backend web
  validar
}
copiar() {
  local copia
  copia=$raiz/copias/$(date -u +%Y%m%dT%H%M%S)-$VERSAO
  etapa 'Parando apenas a revisão e gerando cópia local antes da alteração'
  fechar
  compor stop web backend
  banco
  mkdir -m 700 "$copia"
  compor exec -T banco pg_dump -U postgres -Fc -d carebygabi > "$copia/banco.dump"
  compor exec -T banco pg_restore -l < "$copia/banco.dump" >/dev/null
  compor run --rm --no-deps -T --entrypoint tar backend -C /dados/anexos -czf - . > "$copia/anexos.tar.gz"
  tar -tzf "$copia/anexos.tar.gz" >/dev/null
  (cd "$copia" && sha256sum banco.dump anexos.tar.gz > SHA256SUMS)
  printf 'Cópia local em %s. Não substitui backup externo.\n' "$copia"
}
if [[ -f $raiz/atual ]]; then selecionar "$(cat "$raiz/atual")"; fi
if [[ $acao != Publicar && ! -f $raiz/atual ]]; then falhar 'Publique a primeira versão.'; fi

case "$acao" in
  Publicar)
    nova=${2:-}
    [[ $nova =~ ^[0-9a-f]{12,40}-[0-9]{14}$ ]] || falhar 'Identificador de versão inválido.'
    destino=$raiz/versoes/$nova
    [[ ! -e $destino ]] || falhar 'Versão já recebida.'
    [[ -z $(find "$origem" -type l -print -quit) ]] || falhar 'Link inesperado na transferência.'
    [[ -f $origem/api/app.jar && -f $origem/site/index.html ]] || falhar 'Artefatos ausentes.'
    (cd "$origem" && sha256sum --check --quiet SHA256SUMS)
    etapa 'Recebendo somente artefatos, manifesto e configuração do CareByGabi'
    mkdir "$destino"
    cp -R "$origem"/{site,api,Compose.yaml,Tunel.yaml,DuckDNS.yaml,Entrada.Caddyfile,Caddyfile,Operar.sh,Esquema.txt} "$destino/"
    mkdir "$destino/borda"
    cp "$origem/Dockerfile.DuckDNS" "$destino/borda/"
    chmod 644 "$destino/Entrada.Caddyfile"
    chmod -R a+rX "$destino/site"
    chmod 644 "$destino/Caddyfile" "$destino/api/app.jar"
    if [[ ! -s $privado/host ]]; then ler_host; fi
    if [[ ! -d $privado/api ]]; then install -d -m 700 -o 10001 -g 10001 "$privado/api"; fi
    if [[ ! -s $privado/admin || ! -s $privado/api/DB_PASSWORD ]]; then
      [[ ! -f $raiz/atual && ! -f $privado/role-ok ]] || falhar "Segredos ausentes. Recupere-os antes de prosseguir."
      if [[ ! -s $privado/admin ]]; then openssl rand -hex 32 | tr -d '\n' > "$privado/admin"; fi
      if [[ ! -s $privado/api/DB_PASSWORD ]]; then openssl rand -hex 32 | tr -d '\n' > "$privado/api/DB_PASSWORD"; fi
      chown 999:999 "$privado/admin"
      chown 10001:10001 "$privado/api/DB_PASSWORD"
      chmod 600 "$privado/admin" "$privado/api/DB_PASSWORD"
    fi
    anterior=${VERSAO:-}
    selecionar "$nova"
    etapa 'Validando Compose e preparando imagem Java'
    compor config --quiet
    compor build backend
    if [[ -z $anterior ]]; then
      bootstrap
    else
      selecionar "$anterior"
      if [[ ! -f $privado/concluido ]]; then
        if ! duck || [[ ! -s $privado/api/CAREBYGABI_BOOTSTRAP_EMAIL ]]; then falhar 'Confira a instalação inicial.'; fi
        [[ $(sql -c 'SELECT count(*) FROM usuarios WHERE ativo') == 1 ]] || falhar 'Confira a conta inicial.'
        cmp -s "$dir/Esquema.txt" "$destino/Esquema.txt" || falhar 'Confira as migrations antes de atualizar.'
        echo 'Atualização de acesso antes do primeiro login. Concluir continua pendente.'
      fi
      copiar
      salvar "$raiz/anterior" "$anterior"
      selecionar "$nova"
    fi
    install -m 700 "$destino/Operar.sh" "$raiz/Operar.sh"
    salvar "$raiz/atual" "$nova"
    subir
    echo 'Revisão interna pronta. A entrada permanece parada até Abrir.'
    ;;
  RecuperarSenha) recuperar ;;
  Validar) validar ;;
  Parar) fechar; compor stop web backend banco ;;
  Iniciar) subir ;;
  Fechar) fechar ;;
  Host)
    fechar
    ler_host
    selecionar "$VERSAO"
    subir
    ;;
  Abrir)
    if duck; then abrir_duck; exit 0; fi
    [[ $CARE_HOST != *.invalid ]] || falhar 'Defina um hostname real com Host.'
    validar
    echo "Confirme o Access para https://$CARE_HOST inteiro, incluindo /api, com lista de e-mails e Protect with Access."
    read -r -p "Digite o hostname protegido para autorizar o túnel: " confirmado
    [[ $confirmado == "$CARE_HOST" ]] || falhar 'Cancelado.'
    # Sem a barreira configurada, o conector ainda nem deve sair da VPS.
    for caminho in / /api/auth/csrf; do
      url=$(curl -sS --proto '=https' --max-time 10 -o /dev/null -w '%{redirect_url}' "https://$CARE_HOST$caminho" || :)
      if [[ ! $url =~ ^https://[a-zA-Z0-9-]+\.cloudflareaccess\.com/ ]]; then
        fechar
        falhar 'Access não confirmado antes da abertura. Confira DNS, aplicação, rota e política.'
      fi
    done
    if [[ ! -s $privado/tunel ]]; then
      token=$(segredo 'Token do túnel exclusivo: ')
      [[ $token =~ ^[A-Za-z0-9=+/_.-]{50,8192}$ ]] || falhar 'Informe somente o token.'
      printf %s "$token" > "$privado/tunel"
      unset token
      chmod 600 "$privado/tunel"
      chown 65532:65532 "$privado/tunel"
    fi
    compor up -d --no-deps tunel
    etapa "Verificando se visitantes anônimos são enviados ao Access"
    for caminho in / /api/auth/csrf; do
      protegido=false
      for _ in {1..8}; do
        url=$(curl -sS --proto '=https' --max-time 7 -o /dev/null -w '%{redirect_url}' "https://$CARE_HOST$caminho" || :)
        if [[ $url =~ ^https://[a-zA-Z0-9-]+\.cloudflareaccess\.com/ ]]; then protegido=true; break; fi
        sleep 2
      done
      if [[ $protegido != true ]]; then fechar; falhar "Redirecionamento ao Access não confirmado. Túnel parado."; fi
    done
    [[ -n $(compor ps --status running -q tunel) ]] || falhar "Confira o conector."
    echo "Teste manualmente https://$CARE_HOST numa janela privada e valide o login."
    ;;
  Concluir)
    [[ $(sql -c "SELECT EXISTS (SELECT FROM logs_auditoria WHERE acao='LOGIN_SUCESSO' AND sucesso)") == t ]] || falhar 'Entre uma vez antes de concluir.'
    fechar
    rm -f "$privado/api/CAREBYGABI_BOOTSTRAP_NOME" "$privado/api/CAREBYGABI_BOOTSTRAP_EMAIL" "$privado/api/CAREBYGABI_BOOTSTRAP_PASSWORD"
    touch "$privado/concluido"
    compor up -d --no-build --force-recreate --wait --wait-timeout 210 backend web
    validar
    echo 'Bootstrap removido. Execute Abrir e teste novo login.'
    ;;
  Reverter)
    [[ -s $raiz/anterior ]] || falhar 'Não há versão anterior.'
    volta=$(cat "$raiz/anterior")
    atual=$VERSAO
    pasta=$dir
    selecionar "$volta"
    if duck && [[ ! -f $dir/DuckDNS.yaml ]]; then falhar 'Versão anterior sem DuckDNS.'; fi
    cmp -s "$dir/Esquema.txt" "$pasta/Esquema.txt" || falhar 'Migrations diferentes. Ensaie restauração isolada do banco e anexos.'
    docker image inspect "$projeto-api:$volta" >/dev/null
    selecionar "$atual"
    copiar
    selecionar "$volta"
    salvar "$raiz/atual" "$volta"
    install -m 700 "$dir/Operar.sh" "$raiz/Operar.sh"
    subir
    echo 'Versão anterior ativa, dados preservados. Execute Abrir depois da conferência.'
    ;;
  *) falhar "Ação desconhecida." ;;
esac
