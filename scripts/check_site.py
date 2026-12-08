"""Verifica as paginas antes de publicar: HTML bem formado, titulo, idioma e links internos existentes.

Uso: python3 scripts/check_site.py   (so biblioteca padrao; sai com codigo 1 se achar problema)
"""

import sys
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parent.parent
VAZIOS = {
    "area",
    "base",
    "br",
    "col",
    "embed",
    "hr",
    "img",
    "input",
    "link",
    "meta",
    "source",
    "wbr",
}
OPCIONAIS = {"li", "p", "td", "th", "tr", "thead", "tbody", "dt", "dd", "option"}


class Pagina(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.pilha, self.links, self.erros = [], [], []
        self.titulo, self.lang, self.charset = "", None, False
        self._no_titulo = False

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if tag == "html":
            self.lang = a.get("lang")
        if tag == "meta" and (a.get("charset", "").lower() == "utf-8"):
            self.charset = True
        if tag == "title":
            self._no_titulo = True
        for chave in ("href", "src"):
            if a.get(chave):
                self.links.append(a[chave])
        if tag not in VAZIOS:
            self.pilha.append(tag)

    def handle_endtag(self, tag):
        if tag == "title":
            self._no_titulo = False
        if tag in VAZIOS:
            return
        if tag not in self.pilha:
            self.erros.append(f"</{tag}> sem abertura correspondente")
            return
        while self.pilha[-1] != tag:
            aberta = self.pilha.pop()
            if aberta not in OPCIONAIS:
                self.erros.append(f"<{aberta}> sem fechamento antes de </{tag}>")
        self.pilha.pop()

    def handle_data(self, data):
        if self._no_titulo:
            self.titulo += data


def verificar(arquivo: Path) -> list[str]:
    p = Pagina()
    p.feed(arquivo.read_text(encoding="utf-8"))
    p.close()
    erros = list(p.erros)
    resto = [t for t in p.pilha if t not in OPCIONAIS]
    if resto:
        erros.append(f"tags sem fechamento: {resto}")
    if not p.titulo.strip():
        erros.append("sem <title>")
    if p.lang != "pt-BR":
        erros.append(f'<html lang="{p.lang}">, esperado pt-BR')
    if not p.charset:
        erros.append('sem <meta charset="utf-8">')
    for link in p.links:
        partes = urlsplit(link)
        if partes.scheme == "http":
            erros.append(f"link sem HTTPS: {link}")
        elif not partes.scheme and partes.path and partes.path not in ("./", "."):
            if not (arquivo.parent / partes.path).is_file():
                erros.append(f"link interno quebrado: {link}")
    return erros


def main() -> int:
    paginas = sorted(ROOT.glob("*.html"))
    obrigatorias = {"index.html", "privacidade.html", "termos.html"}
    falhas = [f"falta {n}" for n in sorted(obrigatorias - {p.name for p in paginas})]
    for pagina in paginas:
        falhas += [f"{pagina.name}: {e}" for e in verificar(pagina)]
    for f in falhas:
        print(f"::error::{f}")
    print(f"{len(paginas)} paginas verificadas, {len(falhas)} problema(s)")
    return 1 if falhas else 0


if __name__ == "__main__":
    sys.exit(main())
