#!/usr/bin/env bash
# Atualiza https://mrspiess.cloud/pln2026/ a partir do clone /opt/mostra-pln-2026.
# Instalado como /usr/local/sbin/deploy-mostra-pln-2026 e executado como root,
# diretamente ou pelo comando forçado do usuário deploy-pln2026.
set -Eeuo pipefail

exec 9>/run/lock/deploy-mostra-pln-2026.lock
if ! flock -n 9; then
  echo "another deployment is already running" >&2
  exit 2
fi

repo=/opt/mostra-pln-2026
web_root=/var/www/pln2026
backup_base=/var/backups/mostra-pln-2026
url=https://mrspiess.cloud/pln2026/
timestamp=$(date -u +%Y%m%dT%H%M%SZ)
backup_dir="$backup_base/$timestamp"
changed=0

rollback() {
  status=$?
  trap - ERR
  if [ "$changed" -eq 1 ]; then
    echo "deployment failed; restoring $backup_dir" >&2
    rm -rf -- "$web_root"
    if [ -d "$backup_dir/site" ]; then
      install -d -m 755 "$web_root"
      rsync -a "$backup_dir/site/" "$web_root/"
    fi
  fi
  exit "$status"
}
trap rollback ERR

[ "$(realpath -m "$repo")" = "/opt/mostra-pln-2026" ]
[ "$(realpath -m "$web_root")" = "/var/www/pln2026" ]
[ -d "$repo/.git" ]
git -C "$repo" diff --quiet
git -C "$repo" diff --cached --quiet
git -C "$repo" pull --ff-only

# Atualiza o comando instalado para a próxima execução sem substituir o processo atual.
install -o root -g root -m 750 "$repo/deploy/deploy-mostra-pln-2026.sh" /usr/local/sbin/deploy-mostra-pln-2026

source_dir="$repo/site"
[ -f "$source_dir/index.html" ]
[ -f "$source_dir/sobre.html" ]
[ -f "$source_dir/styles.css" ]
[ -f "$source_dir/app.js" ]
[ -d "$source_dir/assets" ]

install -d -m 750 "$backup_base"
if [ -d "$web_root" ]; then
  install -d -m 750 "$backup_dir"
  rsync -a "$web_root/" "$backup_dir/site/"
fi

changed=1
install -d -m 755 "$web_root"
# Só tipos de arquivo de um site estático; nada de .git, Markdown ou scripts de deploy.
rsync -a --delete --delete-excluded --prune-empty-dirs \
  --include='*/' \
  --include='*.html' --include='*.css' --include='*.js' --include='*.svg' \
  --include='*.png' --include='*.jpg' --include='*.webp' --include='*.pdf' \
  --exclude='*' \
  "$source_dir/" "$web_root/"

chown -R root:root "$web_root"
find "$web_root" -type d -exec chmod 755 {} +
find "$web_root" -type f -exec chmod 644 {} +

# Confere a página publicada pelo próprio Nginx.
# sem 'curl | grep -q': o grep sai cedo e, com pipefail, o curl falha (erro 23)
pagina=$(curl -fsS --max-time 20 "$url")
grep -q 'Mostra 2026.2' <<< "$pagina"
curl -fsS --max-time 20 -o /dev/null "${url}sobre.html"
curl -fsS --max-time 20 -o /dev/null "${url}styles.css"

# Mantém os 10 backups mais recentes.
find "$backup_base" -mindepth 1 -maxdepth 1 -type d | sort | head -n -10 | xargs -r rm -rf --

printf 'deployed_commit=%s\n' "$(git -C "$repo" rev-parse --short HEAD)"
printf 'url=%s\n' "$url"
