#!/usr/bin/env bash
set -euo pipefail
umask 077
raiz=/srv/aplicacoes/carebygabi-teste
src=$(cd "$(dirname "$0")" && pwd -P)
exec 9>/run/lock/carebygabi-teste.lock
flock -n 9 || { echo 'Outra operação em andamento.'; exit 1; }
[[ $EUID == 0 && -f $raiz/.gerenciado && ! -L $raiz ]]
id=$(cat "$raiz/atual")
[[ $id =~ ^[0-9a-f]{12,40}-[0-9]{14}$ && $(cat "$raiz/privado/host") == carebygabi.duckdns.org ]]
dir=$raiz/versoes/$id
tmp=$(mktemp -d "$raiz/.reparo.XXXXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
conferir() {
  local hash
  hash=$(sha256sum "$1")
  hash=${hash%% *}
  if [[ $hash == "$2" || $hash == "${3:-}" ]]; then return 0; fi
  # Somente o Dockerfile instalado pode ter saído de git archive com CRLF.
  if [[ $1 == "$dir/borda/Dockerfile.DuckDNS" ]]; then
    case "$hash" in
      ffa291d65a687916fceed997fdf11e3455f13287a6dc2b457d0696743e3c80d3|3a70ec5afe6dbd497ee534721a2764d8af31ac603e8e1bd5e60fc7bfe50eb594)
        echo 'Dockerfile conhecido com CRLF. A nova cópia usará LF.'
        return 0 ;;
    esac
  fi
  echo "Versão divergente em $1. Reparo interrompido. SHA256 encontrado: $hash" >&2
  exit 1
}
install -m 700 "$src/Operar.sh" "$tmp/Operar.sh"
install -m 600 "$src/Dockerfile.DuckDNS" "$tmp/Dockerfile.DuckDNS"
conferir "$tmp/Operar.sh" ca66bf4ff2079cc6c9741f5d6de8855d23304b4241ea2bbce67a381f8564df71
conferir "$tmp/Dockerfile.DuckDNS" 9b73701d6772c91ea2d195f270e5d6a6898bc4a0e767759dd8ed7d0b748788b2
bash -n "$tmp/Operar.sh"
conferir "$raiz/Operar.sh" a9c27156787058c8a49f58ba23e3e188d4441f881af376b5a8dd709560e647ff ca66bf4ff2079cc6c9741f5d6de8855d23304b4241ea2bbce67a381f8564df71
conferir "$dir/Operar.sh" a9c27156787058c8a49f58ba23e3e188d4441f881af376b5a8dd709560e647ff ca66bf4ff2079cc6c9741f5d6de8855d23304b4241ea2bbce67a381f8564df71
conferir "$dir/borda/Dockerfile.DuckDNS" 889f2f838108407bea732d70b2a6d4c1709f8560d7039f79e60bac4cf2cba619 9b73701d6772c91ea2d195f270e5d6a6898bc4a0e767759dd8ed7d0b748788b2
backup=$raiz/copias/entrada-$id-821
if [[ ! -d $backup ]]; then
  mkdir "$tmp/backup"
  cp "$dir/Operar.sh" "$dir/borda/Dockerfile.DuckDNS" "$tmp/backup/"
  mv "$tmp/backup" "$backup"
fi
cp "$tmp/Operar.sh" "$tmp/ativo"
mv "$tmp/Dockerfile.DuckDNS" "$dir/borda/Dockerfile.DuckDNS"
mv "$tmp/Operar.sh" "$dir/Operar.sh"
mv "$tmp/ativo" "$raiz/Operar.sh"
if [[ -s $raiz/privado/duck/token && -s $raiz/privado/duck/hash ]]; then
  echo 'Token e hash presentes. Use Enter para conservar.'
else
  echo 'Credenciais incompletas. Abrir pedirá os valores.'
fi
echo 'Reparo 8.2.2 instalado. Execute Abrir para reconstruir e testar a entrada.'
