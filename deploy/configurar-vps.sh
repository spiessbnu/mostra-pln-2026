#!/usr/bin/env bash
# Configuração única da Mostra PLN 2026.2 no VPS (executar como root).
#
#   bash configurar-vps.sh '<chave pública ssh-ed25519 do workflow>'
#
# 1. clona o repositório público em /opt/mostra-pln-2026 (somente leitura, via HTTPS);
# 2. instala o comando /usr/local/sbin/deploy-mostra-pln-2026;
# 3. cria o usuário deploy-pln2026, cuja chave só pode executar esse comando;
# 4. inclui o location /pln2026/ no bloco HTTPS de mrspiess.cloud, com backup,
#    nginx -t e restauração automática se algo falhar;
# 5. faz a primeira publicação.
# Não altera /aulas, /ppgdr, /api nem outras rotas.
set -Eeuo pipefail

if [ "$(id -u)" -ne 0 ]; then echo "run as root" >&2; exit 1; fi
if [ "$#" -ne 1 ]; then echo "usage: $0 '<ssh-ed25519 public key>'" >&2; exit 1; fi

public_key=$1
[[ "$public_key" =~ ^ssh-ed25519[[:space:]]+[A-Za-z0-9+/=]+([[:space:]]+[-A-Za-z0-9_.@]+)?$ ]]

repo_url=https://github.com/spiessbnu/mostra-pln-2026.git
repo=/opt/mostra-pln-2026
deploy_user=deploy-pln2026
deploy_home=/var/lib/deploy-pln2026
deploy_command=/usr/local/sbin/deploy-mostra-pln-2026
sudoers=/etc/sudoers.d/deploy-pln2026
snippet=/etc/nginx/snippets/mostra-pln-2026.conf
site_conf=/etc/nginx/sites-available/acervo-ppgdr
timestamp=$(date -u +%Y%m%dT%H%M%SZ)

command -v git rsync curl flock nginx python3 >/dev/null

# 1. clone
if [ ! -d "$repo/.git" ]; then
  git clone --depth 1 "$repo_url" "$repo"
fi
git -C "$repo" pull --ff-only
bash -n "$repo/deploy/deploy-mostra-pln-2026.sh"

# 2. comando de deploy
install -o root -g root -m 750 "$repo/deploy/deploy-mostra-pln-2026.sh" "$deploy_command"

# 3. usuário com comando forçado
if ! id "$deploy_user" >/dev/null 2>&1; then
  useradd --system --create-home --home-dir "$deploy_home" --shell /bin/bash "$deploy_user"
fi
passwd -l "$deploy_user" >/dev/null
install -d -o "$deploy_user" -g "$deploy_user" -m 700 "$deploy_home/.ssh"
printf 'command="sudo -n %s",no-agent-forwarding,no-port-forwarding,no-X11-forwarding,no-pty %s\n' \
  "$deploy_command" "$public_key" > "$deploy_home/.ssh/authorized_keys"
chown "$deploy_user:$deploy_user" "$deploy_home/.ssh/authorized_keys"
chmod 600 "$deploy_home/.ssh/authorized_keys"
sudoers_tmp=$(mktemp)
trap 'rm -f "$sudoers_tmp"' EXIT
printf '%s ALL=(root) NOPASSWD: %s\n' "$deploy_user" "$deploy_command" > "$sudoers_tmp"
chmod 440 "$sudoers_tmp"
visudo -cf "$sudoers_tmp"
install -o root -g root -m 440 "$sudoers_tmp" "$sudoers"
sshd -t

# 4. Nginx
[ -f "$site_conf" ]
install -d -m 755 /var/www/pln2026
install -o root -g root -m 644 "$repo/deploy/nginx-pln2026.conf" "$snippet"
if ! grep -q 'snippets/mostra-pln-2026.conf' "$site_conf"; then
  cp -a "$site_conf" "$site_conf.bak-$timestamp-pln2026"
  # insere o include logo após o server_name do bloco que escuta em 443
  python3 - "$site_conf" <<'PY'
import re, sys
path = sys.argv[1]
src = open(path, encoding="utf-8").read()
blocos = list(re.finditer(r"server\s*\{", src))
alvo = None
for i, b in enumerate(blocos):
    fim = blocos[i + 1].start() if i + 1 < len(blocos) else len(src)
    trecho = src[b.start():fim]
    if re.search(r"listen\s+[^;]*443", trecho) and "mrspiess.cloud" in trecho:
        m = re.search(r"\n([ \t]*)server_name[^;]*;", trecho)
        if m:
            alvo = b.start() + m.end()
            recuo = m.group(1)
            break
if alvo is None:
    sys.exit("bloco HTTPS de mrspiess.cloud não encontrado; incluir manualmente")
linha = f"\n\n{recuo}# Mostra PLN 2026.2\n{recuo}include snippets/mostra-pln-2026.conf;"
open(path, "w", encoding="utf-8").write(src[:alvo] + linha + src[alvo:])
PY
  if ! nginx -t; then
    echo "nginx -t falhou; restaurando $site_conf" >&2
    cp -a "$site_conf.bak-$timestamp-pln2026" "$site_conf"
    nginx -t
    exit 1
  fi
else
  nginx -t
fi
systemctl reload nginx

# 5. primeira publicação
"$deploy_command"

# rotas existentes continuam respondendo
for u in https://mrspiess.cloud/aulas/pln-2026/aula-1/ https://mrspiess.cloud/ppgdr/; do
  printf '%s %s\n' "$(curl -s -o /dev/null -w '%{http_code}' --max-time 20 "$u")" "$u"
done
sudo -l -U "$deploy_user"
printf 'configured_user=%s\nforced_command=%s\n' "$deploy_user" "$deploy_command"
