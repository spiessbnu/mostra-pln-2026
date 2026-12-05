"""Valida o site estático antes do deploy.

Uso: python3 tools/validar_site.py site

Confere os arquivos obrigatórios, se cada href/src local de cada página .html
existe dentro da pasta (sem sair dela nem usar caminho absoluto, que quebraria
em /pln2026/) e se não sobrou endereço do canvas (/_blob/).
"""
import html.parser
import pathlib
import sys
import urllib.parse

OBRIGATORIOS = ["index.html", "sobre.html", "styles.css", "app.js", "assets/logo-dsc-furb.png"]


class Refs(html.parser.HTMLParser):
    def __init__(self):
        super().__init__()
        self.refs = []

    def handle_starttag(self, tag, attrs):
        for nome, valor in attrs:
            if nome in ("href", "src") and valor:
                self.refs.append(valor)


def main(raiz):
    raiz = pathlib.Path(raiz).resolve()
    erros = [f"falta {f}" for f in OBRIGATORIOS if not (raiz / f).is_file()]
    # os pôsteres são trabalhos dos alunos, publicados como enviados: só as páginas da mostra são verificadas
    paginas = [p for p in raiz.glob("*.html")]
    for pagina in paginas:
        texto = pagina.read_text(encoding="utf-8")
        if "/_blob/" in texto:
            erros.append(f"{pagina.name}: endereço do canvas (/_blob/)")
        p = Refs()
        p.feed(texto)
        for ref in p.refs:
            u = urllib.parse.urlsplit(ref)
            if u.scheme or ref.startswith(("#", "//")):
                continue
            if ref.startswith("/"):
                erros.append(f"{pagina.name}: caminho absoluto {ref}")
                continue
            alvo = (pagina.parent / urllib.parse.unquote(u.path)).resolve()
            if alvo.is_dir():
                alvo = alvo / "index.html"
            if raiz not in alvo.parents and alvo != raiz:
                erros.append(f"{pagina.name}: {ref} sai da pasta do site")
            elif not alvo.is_file():
                erros.append(f"{pagina.name}: {ref} não existe")
    for e in erros:
        print("ERRO:", e)
    print(f"{len(paginas)} páginas verificadas, {len(erros)} erro(s)")
    sys.exit(1 if erros else 0)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "site")
