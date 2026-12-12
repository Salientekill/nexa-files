"""Lógica do Storage Analyzer PRO, sem interface (testável)."""
import os
import html
import hashlib
import subprocess
from datetime import datetime
from concurrent.futures import ThreadPoolExecutor

APP = "Storage Analyzer PRO"
BG = "#0a0f1c"
PANEL = "#111a2e"
PANEL2 = "#18243d"
HOVER = "#1f2f4f"
LINE = "#24324f"
BLUE = "#3b82f6"
BLUE_SOFT = "#93c5fd"
TEXT = "#e8eef7"
MUTED = "#8b9ab3"
GREEN = "#22c55e"
WARN = "#f59e0b"
DANGER = "#ef4444"
FONT = "Segoe UI"
LARGE = 500 * 1024 * 1024
PARTIAL_HASH = 64 * 1024
MAX_ROWS = 5000
SKIP_DIRS = {"System Volume Information", "$Recycle.Bin", "$RECYCLE.BIN"}
COLS = ("path", "size", "bar", "info")
VIEWS = {
    "disks": ("UNIDADE", "CAPACIDADE", "OCUPAÇÃO", "DETALHES"),
    "folder": ("ITEM", "TAMANHO", "PROPORÇÃO", "DETALHES"),
    "large": ("ARQUIVO", "TAMANHO", "PROPORÇÃO", "MODIFICADO"),
    "old": ("ARQUIVO", "TAMANHO", "PROPORÇÃO", "MODIFICADO"),
    "dup": ("ARQUIVO", "TAMANHO", "PROPORÇÃO", "GRUPO"),
    "programs": ("PROGRAMA", "TAMANHO", "PROPORÇÃO", "VERSÃO • EDITOR"),
    "temp": ("ARQUIVO", "TAMANHO", "PROPORÇÃO", "MODIFICADO"),
    "types": ("TIPO", "TAMANHO", "PROPORÇÃO", "ARQUIVOS • EXTENSÕES MAIS COMUNS"),
}
# Paleta categórica (passo escuro) validada contra o fundo PANEL; ordem fixa por categoria.
CATEGORIES = [
    ("Vídeos", "#3987e5", "mp4 mkv avi mov wmv flv webm m4v mpg mpeg ts 3gp"),
    ("Imagens", "#d95926", "jpg jpeg png gif bmp webp tif tiff heic raw cr2 nef arw psd svg ico"),
    ("Áudio", "#199e70", "mp3 wav flac aac ogg m4a wma opus mid"),
    ("Documentos", "#c98500", "pdf doc docx xls xlsx ppt pptx odt ods odp txt rtf csv md epub"),
    ("Compactados e ISOs", "#d55181", "zip rar 7z tar gz tgz bz2 xz zst iso img cab"),
    ("Programas e bibliotecas", "#008300", "exe msi msix appx dll sys ocx drv"),
    ("Código, builds e dados", "#9085e9",
     "py js ts json xml html css c cpp h hpp java cs go rs db sqlite sql pak bin dat "
     "rlib rmeta pdb o obj lib a pch ilk idb so jar class pyc whl node map lock"),
    ("Máquinas virtuais e backups", "#e66767", "vhd vhdx vmdk vdi qcow2 bak backup wim esd"),
]
OTHER = ("Outros", "#5b6b85")
FOLDER_COLOR = "#2b3d5e"
_EXT_CATEGORY = {ext: name for name, _, exts in CATEGORIES for ext in exts.split()}
CATEGORY_COLOR = dict([(name, color) for name, color, _ in CATEGORIES] + [OTHER])
SORT_KEYS = {
    "path": lambda r: r[1].lower(),
    "size": lambda r: r[0],
    "bar": lambda r: r[3] if len(r) > 3 else r[0],
    "info": lambda r: r[2].lower(),
}


def human(n):
    n = float(n or 0)
    for unit in ("B", "KB", "MB", "GB", "TB", "PB"):
        if unit == "B" and n < 1024:
            return f"{int(n)} B"
        if n < 1024 or unit == "PB":
            return f"{n:.1f} {unit}".replace(".", ",")
        n /= 1024


def fmt_int(n):
    return f"{n:,}".replace(",", ".")


def fmt_date(ts):
    try:
        return datetime.fromtimestamp(ts).strftime("%d/%m/%Y %H:%M")
    except (OSError, ValueError, OverflowError):
        return "—"


def usage_color(pct):
    return DANGER if pct >= 90 else WARN if pct >= 75 else GREEN


def share_bar(pct, width=10):
    pct = max(0.0, min(100.0, pct))
    filled = round(pct / 100 * width)
    return "▰" * filled + "▱" * (width - filled) + f"  {pct:5.1f}%".replace(".", ",")


def _is_link(entry):
    # Junctions (ex.: "Application Data") apontam para pastas já contadas e podem gerar loops.
    return entry.is_symlink() or getattr(entry, "is_junction", lambda: False)()


def iter_files(folder, cancel=None, on_file=None):
    """Percorre a pasta sem seguir links/junctions; produz (caminho, stat)."""
    stack = [folder]
    while stack:
        if cancel is not None and cancel.is_set():
            return
        try:
            with os.scandir(stack.pop()) as it:
                entries = list(it)
        except OSError:
            continue
        for e in entries:
            try:
                if _is_link(e):
                    continue
                if e.is_dir():
                    if e.name not in SKIP_DIRS:
                        stack.append(e.path)
                elif e.is_file():
                    if on_file:
                        on_file()
                    yield e.path, e.stat()
            except OSError:
                pass


def folder_breakdown(folder, cancel=None, on_file=None):
    """Tamanho de cada item imediato da pasta (subpastas somadas recursivamente)."""
    try:
        with os.scandir(folder) as it:
            entries = list(it)
    except OSError as err:
        raise RuntimeError(f"Não foi possível abrir a pasta:\n{err}") from err
    rows = []
    for e in entries:
        if cancel is not None and cancel.is_set():
            break
        try:
            if _is_link(e):
                continue
            if e.is_dir():
                if e.name in SKIP_DIRS:
                    continue
                size = count = 0
                for _, st in iter_files(e.path, cancel, on_file):
                    size += st.st_size
                    count += 1
                rows.append((size, e.path, f"📁 Pasta • {fmt_int(count)} arquivo(s)"))
            elif e.is_file():
                st = e.stat()
                if on_file:
                    on_file()
                rows.append((st.st_size, e.path, fmt_date(st.st_mtime)))
        except OSError:
            pass
    return sorted(rows, reverse=True)


def file_hash(path, limit=None):
    h = hashlib.sha256()
    read = 0
    with open(path, "rb") as f:
        while chunk := f.read(1 << 20 if limit is None else min(1 << 20, limit - read)):
            h.update(chunk)
            read += len(chunk)
    return h.hexdigest()


def _groups(keyed):
    groups = {}
    for key, p in keyed:
        groups.setdefault(key, []).append(p)
    return [g for g in groups.values() if len(g) > 1]


def _hashes(paths, limit, cancel, on_file, workers=8):
    def one(p):
        if cancel is not None and cancel.is_set():
            return p, None
        if on_file:
            on_file()
        try:
            return p, file_hash(p, limit)
        except OSError:
            return p, None

    # Leitura de disco libera o GIL; threads aceleram bastante em SSD.
    with ThreadPoolExecutor(workers) as ex:
        return [(p, h) for p, h in ex.map(one, paths) if h]


def find_duplicates(files, cancel=None, on_file=None):
    """files: iterável de (caminho, tamanho). Retorna [(tamanho, [caminhos])] com conteúdo idêntico."""
    size_of = {p: size for p, size in files if size > 0}
    candidates = [p for g in _groups((s, p) for p, s in size_of.items()) for p in g]
    # Hash parcial descarta a maioria dos candidatos sem ler o arquivo inteiro.
    partial = _groups(((size_of[p], h), p) for p, h in _hashes(candidates, PARTIAL_HASH, cancel, on_file))
    small = [g for g in partial if size_of[g[0]] <= PARTIAL_HASH]
    big = [p for g in partial if size_of[g[0]] > PARTIAL_HASH for p in g]
    full = _groups(((size_of[p], h), p) for p, h in _hashes(big, None, cancel, on_file))
    return sorted(((size_of[g[0]], sorted(g)) for g in small + full), reverse=True)


def protected_roots():
    """Pastas onde cópias "duplicadas" costumam ser necessárias (sistema, programas, dados de apps)."""
    names = ("WINDIR", "ProgramFiles", "ProgramFiles(x86)", "ProgramW6432", "ProgramData",
             "APPDATA", "LOCALAPPDATA")
    return [os.environ[n] for n in names if os.environ.get(n)]


# Cópias idênticas aqui são esperadas; remover uma quebra o repositório/ambiente.
DEV_FOLDERS = {".git", ".svn", ".hg", "node_modules", ".venv", "venv", "site-packages", ".cargo", ".rustup"}


def _in_dev_folder(path):
    return any(part.lower() in DEV_FOLDERS for part in os.path.normpath(path).split(os.sep))


def plan_duplicate_removal(groups, selected=frozenset(), protected=()):
    """groups: [[(caminho, mtime)]]. Mantém sempre a cópia mais antiga de cada grupo e nunca toca
    em pastas protegidas. Sem seleção, considera todos os grupos."""
    remove = []
    for g in groups:
        keep = min(g, key=lambda pm: (pm[1], pm[0]))[0]
        for p, _ in g:
            if (p != keep and (not selected or p in selected) and not is_inside(p, protected)
                    and not _in_dev_folder(p)):
                remove.append(p)
    return remove


def send_to_recycle_bin(paths):
    """Move para a Lixeira (recuperável). Retorna quantos caminhos deixaram de existir."""
    import ctypes
    from ctypes import wintypes

    class SHFILEOPSTRUCTW(ctypes.Structure):
        _fields_ = [("hwnd", wintypes.HWND), ("wFunc", wintypes.UINT), ("pFrom", ctypes.c_void_p),
                    ("pTo", ctypes.c_void_p), ("fFlags", ctypes.c_uint16),
                    ("fAnyOperationsAborted", wintypes.BOOL), ("hNameMappings", ctypes.c_void_p),
                    ("lpszProgressTitle", ctypes.c_void_p)]

    fo_delete, flags = 3, 0x40 | 0x10 | 0x04 | 0x400  # ALLOWUNDO | NOCONFIRMATION | SILENT | NOERRORUI
    for i in range(0, len(paths), 200):
        text = "\0".join(os.path.abspath(p) for p in paths[i:i + 200]) + "\0\0"
        buf = (ctypes.c_wchar * len(text))(*text)  # a API exige lista separada por \0 e terminada em \0\0
        op = SHFILEOPSTRUCTW(None, fo_delete, ctypes.cast(buf, ctypes.c_void_p), None, flags, False, None, None)
        ctypes.windll.shell32.SHFileOperationW(ctypes.byref(op))
    return sum(not os.path.lexists(p) for p in paths)


def delete_permanently(paths):
    """Retorna (removidos, bytes liberados); arquivos em uso são ignorados."""
    removed = freed = 0
    for p in paths:
        try:
            size = os.path.getsize(p)
            os.remove(p)
            removed, freed = removed + 1, freed + size
        except OSError:
            pass
    return removed, freed


def category_of(path):
    return _EXT_CATEGORY.get(os.path.splitext(path)[1][1:].lower(), OTHER[0])


def type_breakdown(folder, cancel=None, on_file=None):
    totals = {}
    for p, st in iter_files(folder, cancel, on_file):
        ext = os.path.splitext(p)[1].lower() or "(sem extensão)"
        cat = totals.setdefault(_EXT_CATEGORY.get(ext[1:], OTHER[0]), {"size": 0, "count": 0, "exts": {}})
        cat["size"] += st.st_size
        cat["count"] += 1
        cat["exts"][ext] = cat["exts"].get(ext, 0) + st.st_size
    rows = []
    for name, t in totals.items():
        top = sorted(t["exts"], key=t["exts"].get, reverse=True)[:4]
        rows.append((t["size"], name, f"{fmt_int(t['count'])} arquivo(s) • {', '.join(top)}"))
    return sorted(rows, reverse=True)


def _worst(row, side):
    s = sum(row)
    return max(max(side * side * r / (s * s), s * s / (side * side * r)) for r in row)


def squarify(values, x, y, w, h):
    """Treemap "squarified" (Bruls et al.). values > 0 em ordem decrescente; retorna [(x, y, w, h)]."""
    total = sum(values)
    if total <= 0 or w <= 0 or h <= 0:
        return []
    areas = [v * w * h / total for v in values]
    rects, i = [], 0
    while i < len(areas):
        side = min(w, h)
        row = [areas[i]]
        i += 1
        while i < len(areas) and _worst(row + [areas[i]], side) <= _worst(row, side):
            row.append(areas[i])
            i += 1
        s = sum(row)
        if w >= h:  # preenche uma coluna à esquerda
            cw, cy = s / h, y
            for a in row:
                rects.append((x, cy, cw, a / cw))
                cy += a / cw
            x, w = x + cw, w - cw
        else:  # preenche uma linha no topo
            rh, cx = s / w, x
            for a in row:
                rects.append((cx, y, a / rh, rh))
                cx += a / rh
            y, h = y + rh, h - rh
    return rects


def temp_roots():
    candidates = [os.environ.get("TEMP"), os.environ.get("TMP"),
                  os.path.join(os.environ.get("WINDIR", r"C:\Windows"), "Temp")]
    seen = {}
    for c in filter(None, candidates):
        seen.setdefault(os.path.normcase(os.path.realpath(c)), c)
    return [c for c in seen.values() if os.path.isdir(c)]


def is_inside(path, roots):
    """True se path está DENTRO (não igual) de alguma das raízes; resolve 8.3, maiúsculas e links."""
    p = os.path.normcase(os.path.realpath(path))
    for r in roots:
        r = os.path.normcase(os.path.realpath(r)).rstrip("\\/")
        if p.startswith(r + os.sep):
            return True
    return False


def build_report(disks, title, headings, rows):
    e = html.escape
    disk_rows = "".join(
        f"<tr><td>{e(d['drive'])}</td><td>{human(d['total'])}</td><td>{human(d['used'])}</td>"
        f"<td>{human(d['free'])}</td><td><div class='bar'><i style='width:{d['pct']:.1f}%;"
        f"background:{usage_color(d['pct'])}'></i></div>{d['pct']:.1f}%</td></tr>" for d in disks)
    detail_rows = "".join(
        f"<tr><td>{e(str(r[1]))}</td><td class='num'>{human(r[0])}</td><td>{e(str(r[2]))}</td></tr>"
        for r in rows[:1000])
    detail = (f"<h2>{e(title)}</h2><p class='note'>{fmt_int(len(rows))} item(ns) — exibindo até 1.000.</p>"
              f"<table><tr><th>{e(headings[0])}</th><th>{e(headings[1])}</th><th>{e(headings[3])}</th></tr>"
              f"{detail_rows}</table>") if rows else ""
    return f"""<!doctype html><html lang="pt-br"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>{APP}</title><style>
body{{font:14px 'Segoe UI',Arial,sans-serif;background:{BG};color:{TEXT};margin:0;padding:32px;max-width:1200px;margin:auto}}
h1{{color:{BLUE_SOFT};margin-bottom:4px}}h2{{margin-top:36px;border-left:4px solid {BLUE};padding-left:10px}}
table{{border-collapse:collapse;width:100%;background:{PANEL};border-radius:10px;overflow:hidden}}
td,th{{padding:10px 14px;border-bottom:1px solid {LINE};text-align:left;overflow-wrap:anywhere}}
th{{background:{PANEL2};color:{MUTED};font-size:12px;letter-spacing:.05em}}tr:hover td{{background:{HOVER}}}
.num{{white-space:nowrap;text-align:right}}.note{{color:{MUTED}}}
.bar{{display:inline-block;width:120px;height:8px;background:{PANEL2};border-radius:4px;margin-right:10px;vertical-align:middle;overflow:hidden}}
.bar i{{display:block;height:100%}}</style></head><body>
<h1>◈ {APP}</h1><p class="note">Relatório gerado em {datetime.now().strftime('%d/%m/%Y %H:%M:%S')}</p>
<h2>Unidades de armazenamento</h2><table><tr><th>UNIDADE</th><th>TOTAL</th><th>USADO</th><th>LIVRE</th><th>OCUPAÇÃO</th></tr>{disk_rows}</table>
{detail}<p class="note">Nenhum arquivo foi removido durante a geração deste relatório.</p></body></html>"""


def installed_programs():
    import winreg

    def value(key, name, default=""):
        try:
            return winreg.QueryValueEx(key, name)[0]
        except OSError:
            return default

    locations = [
        (winreg.HKEY_LOCAL_MACHINE, r"SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall"),
        (winreg.HKEY_LOCAL_MACHINE, r"SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall"),
        (winreg.HKEY_CURRENT_USER, r"SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall"),
    ]
    found = {}
    for hive, path in locations:
        try:
            key = winreg.OpenKey(hive, path)
        except OSError:
            continue
        with key:
            for i in range(winreg.QueryInfoKey(key)[0]):
                try:
                    with winreg.OpenKey(key, winreg.EnumKey(key, i)) as sub:
                        name = str(value(sub, "DisplayName")).strip()
                        # Componentes de sistema e atualizações não aparecem em "Aplicativos instalados".
                        if not name or value(sub, "SystemComponent", 0) == 1 or value(sub, "ParentKeyName"):
                            continue
                        try:
                            size = int(value(sub, "EstimatedSize", 0) or 0) * 1024
                        except (TypeError, ValueError):
                            size = 0
                        ver, pub = str(value(sub, "DisplayVersion")), str(value(sub, "Publisher"))
                except OSError:
                    continue
                k = (name.lower(), ver)
                if k not in found or size > found[k][0]:
                    found[k] = (size, name, f"{ver or '—'} • {pub or '—'}")
    return sorted(found.values(), key=lambda r: r[1].lower())


def reveal(path):
    if os.path.isfile(path):
        subprocess.Popen(f'explorer /select,"{os.path.normpath(path)}"')
    elif os.path.isdir(path):
        os.startfile(path)


