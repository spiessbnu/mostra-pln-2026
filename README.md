# Mostra PLN 2026.2

Mostra virtual dos trabalhos finais da disciplina de Processamento de Linguagem Natural (Ciência da Computação, FURB), semestre 2026/2.

Site publicado: <https://mrspiess.cloud/pln2026/>

## Conteúdo

- `site/`: o site estático publicado. `index.html` lista os projetos, `sobre.html` apresenta a disciplina e `posteres/` guarda os pôsteres hospedados na mostra.
- `deploy/`: publicação no VPS. Tem o comando de deploy, o trecho do Nginx, a configuração inicial e a chave pública do servidor.
- `.github/workflows/deploy.yml`: workflow manual **Deploy mostra**.
- `tools/validar_site.py`: verifica os arquivos obrigatórios e os links locais antes de publicar.

As páginas `index.html` e `sobre.html`, as miniaturas em `site/assets/img/` e os arquivos de `site/posteres/` são gerados por um script de curadoria mantido fora deste repositório. Esse script lê as entregas do fórum da disciplina. `styles.css` e `app.js` são editados à mão.

Os textos, as imagens e os pôsteres de cada projeto pertencem às respectivas equipes.

## Publicar uma atualização

1. Gere o site de novo e confira-o localmente:

   ```powershell
   python -m http.server 8765 --directory site
   ```

2. Faça commit e envie à branch `main`.
3. Acione o workflow:

   ```powershell
   gh workflow run deploy.yml --ref main
   ```

O workflow valida o site e se conecta ao VPS com uma chave restrita. A chave só pode executar `/usr/local/sbin/deploy-mostra-pln-2026`. Esse comando faz `git pull --ff-only`, guarda um backup de `/var/www/pln2026`, sincroniza somente HTML, CSS, JS, imagens e PDF e confere a página publicada. Se algo falhar, ele restaura o backup.

## Configuração inicial (uma vez, como root no VPS)

```bash
bash /caminho/para/configurar-vps.sh '<chave pública ssh-ed25519 do workflow>'
```

O script clona este repositório em `/opt/mostra-pln-2026`, cria o usuário `deploy-pln2026` com comando forçado e inclui o `location /pln2026/` no bloco HTTPS de `mrspiess.cloud`. Antes de mexer no Nginx, faz backup da configuração e roda `nginx -t`. As demais rotas do domínio não mudam.
