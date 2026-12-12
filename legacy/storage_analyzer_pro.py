import os
import csv
import shutil
import threading
import webbrowser
from pathlib import Path
from datetime import datetime, timedelta
import tkinter as tk
import tkinter.simpledialog
from tkinter import ttk, filedialog, messagebox

from analyzer_core import (
    APP, BG, PANEL, PANEL2, HOVER, LINE, BLUE, BLUE_SOFT, TEXT, MUTED, GREEN, WARN, DANGER, FONT,
    LARGE, MAX_ROWS, COLS, VIEWS, SORT_KEYS, CATEGORY_COLOR, OTHER, FOLDER_COLOR,
    human, fmt_int, fmt_date, usage_color, share_bar, iter_files, folder_breakdown, type_breakdown,
    find_duplicates, plan_duplicate_removal, protected_roots, send_to_recycle_bin, delete_permanently,
    temp_roots, is_inside, build_report, installed_programs, reveal, category_of, squarify,
)

MAP_ITEMS = 60
FILTER_DELAY_MS = 220
REST_COLOR = "#3a4660"


class App(tk.Tk):
    def __init__(self):
        super().__init__()
        self.title(APP)
        self.geometry("1260x830")
        self.minsize(1040, 680)
        self.configure(bg=BG)
        self.rows, self.filtered, self.shown, self.disk_data = [], [], [], []
        self.view, self.title_text = "disks", ""
        self.sort_col, self.sort_desc = "size", True
        self.busy, self.cancel, self.scanned, self.phase = False, threading.Event(), 0, "Analisando"
        self.current_folder = self.dup_folder = None
        self.dup_groups = []
        self.map_mode, self.map_hits, self.hover = False, [], None
        self.usage_pct = 0
        self.nav_items = {}
        self._filter_job = None
        self._style()
        self._ui()
        self.refresh_disks()

    # ---- estilo e layout ----
    def _style(self):
        s = ttk.Style(self)
        try:
            s.theme_use("clam")
        except tk.TclError:
            pass
        scale = float(self.tk.call("tk", "scaling"))
        s.configure("Treeview", background=PANEL, foreground=TEXT, fieldbackground=PANEL,
                    rowheight=int(21 * scale), borderwidth=0, font=(FONT, 9))
        s.configure("Treeview.Heading", background=PANEL2, foreground=MUTED, relief="flat",
                    font=(FONT, 8, "bold"), padding=(8, 6))
        s.map("Treeview.Heading", background=[("active", HOVER)])
        s.map("Treeview", background=[("selected", "#1d4ed8")], foreground=[("selected", "white")])
        s.layout("Treeview", [("Treeview.treearea", {"sticky": "nswe"})])
        s.configure("Vertical.TScrollbar", background=PANEL2, troughcolor=PANEL, borderwidth=0,
                    arrowcolor=MUTED, gripcount=0, bordercolor=PANEL, lightcolor=PANEL2, darkcolor=PANEL2)
        s.map("Vertical.TScrollbar", background=[("active", HOVER)])
        s.configure("Horizontal.TProgressbar", troughcolor=PANEL2, background=BLUE, borderwidth=0,
                    thickness=4, bordercolor=PANEL2, lightcolor=BLUE, darkcolor=BLUE)
        self.px = scale / (96 / 72)  # converte larguras pensadas para 100% de escala

    def button(self, parent, text, cmd, bg=PANEL2, hover=HOVER, fg=TEXT):
        b = tk.Button(parent, text=text, command=cmd, bg=bg, fg=fg, activebackground=hover,
                      activeforeground=fg, relief="flat", bd=0, highlightthickness=0,
                      font=(FONT, 9, "bold"), padx=14, pady=7, cursor="hand2")
        b.bind("<Enter>", lambda _e: b.config(bg=hover))
        b.bind("<Leave>", lambda _e: b.config(bg=b.base_bg))
        b.base_bg = bg
        return b

    def _ui(self):
        header = tk.Frame(self, bg=BG)
        header.pack(fill="x", padx=24, pady=(20, 14))
        tk.Label(header, text="◈", bg=BG, fg=BLUE, font=(FONT, 24, "bold")).pack(side="left")
        titles = tk.Frame(header, bg=BG)
        titles.pack(side="left", padx=10)
        tk.Label(titles, text="Storage Analyzer PRO", bg=BG, fg=TEXT,
                 font=(FONT, 18, "bold")).pack(anchor="w")
        tk.Label(titles, text="Diagnóstico • Limpeza assistida • Relatórios", bg=BG, fg=MUTED,
                 font=(FONT, 9)).pack(anchor="w")
        tk.Label(header, text="●  100% local", bg=BG, fg=GREEN, font=(FONT, 9, "bold")).pack(side="right")

        self._metrics()
        main = tk.Frame(self, bg=BG)
        main.pack(fill="both", expand=True, padx=24, pady=(0, 10))
        self._sidebar(main)
        self._content(main)
        tk.Label(self, text="Windows 10/11 • Nenhum dado é enviado para a internet • "
                            "Duplo clique abre/aprofunda • Botão direito para mais opções",
                 bg=BG, fg="#5b6b85", font=(FONT, 8)).pack(fill="x", padx=24, pady=(0, 10))

    def _metrics(self):
        row = tk.Frame(self, bg=BG)
        row.pack(fill="x", padx=24, pady=(0, 14))
        self.metric_labels = {}
        cards = [("total", "CAPACIDADE TOTAL", BLUE), ("used", "EM USO", WARN),
                 ("free", "DISPONÍVEL", GREEN), ("pct", "OCUPAÇÃO", BLUE_SOFT)]
        for i, (key, title, accent) in enumerate(cards):
            card = tk.Frame(row, bg=PANEL, highlightbackground=LINE, highlightthickness=1)
            card.pack(side="left", fill="both", expand=True, padx=(0 if i == 0 else 12, 0))
            tk.Frame(card, bg=accent, height=3).pack(fill="x")
            body = tk.Frame(card, bg=PANEL, padx=16, pady=12)
            body.pack(fill="both", expand=True)
            tk.Label(body, text=title, bg=PANEL, fg=MUTED, font=(FONT, 8, "bold")).pack(anchor="w")
            val = tk.Label(body, text="—", bg=PANEL, fg=TEXT, font=(FONT, 20, "bold"))
            val.pack(anchor="w", pady=(2, 0))
            self.metric_labels[key] = val
        self.usage_bar = tk.Canvas(body, height=6, bg=PANEL2, highlightthickness=0)
        self.usage_bar.pack(fill="x", pady=(6, 0))
        self.usage_bar.bind("<Configure>", self.draw_usage)

    def _sidebar(self, main):
        nav = tk.Frame(main, bg=PANEL, width=235, highlightbackground=LINE, highlightthickness=1)
        nav.pack(side="left", fill="y", padx=(0, 14))
        nav.pack_propagate(False)
        sections = [
            ("ANÁLISE", [("disks", "◉", "Visão geral", self.refresh_disks),
                         ("folder", "▤", "Analisar pasta", self.choose_folder),
                         ("types", "◧", "Tipos de arquivo", self.scan_types),
                         ("large", "⬢", "Arquivos grandes", self.scan_large),
                         ("old", "◷", "Arquivos antigos", self.scan_old),
                         ("dup", "⧉", "Duplicados", self.scan_duplicates)]),
            ("SISTEMA", [("programs", "▦", "Programas instalados", self.scan_programs),
                         ("temp", "♻", "Temporários", self.scan_temp)]),
            ("RELATÓRIOS", [("html", "◈", "Relatório HTML", self.export_html),
                            ("csv", "⇩", "Exportar CSV", self.export_csv)]),
        ]
        for section, items in sections:
            tk.Label(nav, text=section, bg=PANEL, fg="#5b6b85",
                     font=(FONT, 8, "bold")).pack(anchor="w", padx=18, pady=(14, 4))
            for key, icon, text, cmd in items:
                self._nav_item(nav, key, icon, text, cmd)
        tk.Label(nav, text="🛡  Nada é removido sem seleção\n     e confirmação. Itens de sistema\n"
                           "     são somente leitura.",
                 bg=PANEL, fg=MUTED, justify="left", font=(FONT, 8)).pack(side="bottom", anchor="w",
                                                                          padx=14, pady=14)

    def _nav_item(self, parent, key, icon, text, cmd):
        row = tk.Frame(parent, bg=PANEL)
        row.pack(fill="x", padx=8, pady=1)
        bar = tk.Frame(row, bg=PANEL, width=3)
        bar.pack(side="left", fill="y")
        btn = tk.Button(row, text=f"  {icon}    {text}", command=cmd, anchor="w", bg=PANEL, fg=MUTED,
                        activebackground=HOVER, activeforeground=TEXT, relief="flat", bd=0,
                        highlightthickness=0, font=(FONT, 10), padx=8, pady=6, cursor="hand2")
        btn.pack(side="left", fill="x", expand=True)
        btn.bind("<Enter>", lambda _e: btn.config(bg=HOVER) if key != self.view else None)
        btn.bind("<Leave>", lambda _e: btn.config(bg=PANEL2 if key == self.view else PANEL))
        self.nav_items[key] = (bar, btn)

    def _content(self, main):
        pane = tk.Frame(main, bg=PANEL, highlightbackground=LINE, highlightthickness=1)
        pane.pack(side="left", fill="both", expand=True)
        top = tk.Frame(pane, bg=PANEL)
        top.pack(fill="x", padx=18, pady=(16, 4))
        left = tk.Frame(top, bg=PANEL)
        left.pack(side="left", fill="x", expand=True)
        self.heading = tk.Label(left, bg=PANEL, fg=TEXT, font=(FONT, 14, "bold"), anchor="w")
        self.heading.pack(fill="x")
        self.subtitle = tk.Label(left, bg=PANEL, fg=MUTED, font=(FONT, 9), anchor="w")
        self.subtitle.pack(fill="x")
        self.up_btn = self.button(top, "⬆  Pasta acima", self.go_up)

        tools = tk.Frame(pane, bg=PANEL)
        tools.pack(fill="x", padx=18, pady=(8, 10))
        box = tk.Frame(tools, bg=PANEL2, padx=10, pady=6)
        box.pack(side="left")
        tk.Label(box, text="⌕  Filtrar", bg=PANEL2, fg=MUTED, font=(FONT, 9)).pack(side="left")
        self.query = tk.StringVar()
        self.query.trace_add("write", self.on_filter)
        tk.Entry(box, textvariable=self.query, bg=PANEL2, fg=TEXT, insertbackground=TEXT,
                 relief="flat", font=(FONT, 10), width=38).pack(side="left", padx=(8, 0))
        self.map_btn = self.button(tools, "", self.toggle_map)
        self.map_btn.pack(side="right", padx=(12, 0))
        self.status = tk.Label(tools, bg=PANEL, fg=BLUE_SOFT, font=(FONT, 9, "bold"))
        self.status.pack(side="right")

        holder = tk.Frame(pane, bg=PANEL)
        holder.pack(fill="both", expand=True, padx=18)
        self.list_frame = tk.Frame(holder, bg=PANEL)
        self.tree = ttk.Treeview(self.list_frame, columns=COLS, show="headings", selectmode="extended")
        for col, width, anchor in (("path", 380, "w"), ("size", 90, "e"),
                                   ("bar", 210, "w"), ("info", 220, "w")):
            self.tree.column(col, width=int(width * self.px), minwidth=int(60 * self.px),
                             anchor=anchor, stretch=col == "path")
        self.tree.tag_configure("odd", background="#0f1729")
        self.tree.tag_configure("ok", foreground=GREEN)
        self.tree.tag_configure("warn", foreground=WARN)
        self.tree.tag_configure("hot", foreground=DANGER)
        scroll = ttk.Scrollbar(self.list_frame, orient="vertical", command=self.tree.yview)
        self.tree.configure(yscrollcommand=scroll.set)
        scroll.pack(side="right", fill="y")
        self.tree.pack(side="left", fill="both", expand=True)
        self.tree.bind("<Double-1>", lambda _e: self.activate(self.focused_path()))
        self.tree.bind("<Return>", lambda _e: self.activate(self.focused_path()))
        self.tree.bind("<Button-3>", self.on_tree_menu)
        self.tree.bind("<Control-a>", lambda _e: self.tree.selection_set(self.tree.get_children()))

        self.canvas = tk.Canvas(holder, bg=PANEL, highlightthickness=0, cursor="hand2")
        self.canvas.bind("<Configure>", lambda _e: self.draw_map())
        self.canvas.bind("<Motion>", self.on_map_motion)
        self.canvas.bind("<Leave>", lambda _e: self.set_hover(None))
        self.canvas.bind("<Double-1>", self.on_map_double)
        self.canvas.bind("<Button-3>", self.on_map_menu)
        self.list_frame.pack(fill="both", expand=True)

        self.menu = tk.Menu(self, tearoff=0, bg=PANEL2, fg=TEXT, activebackground=BLUE,
                            activeforeground="white", bd=0)

        bottom = tk.Frame(pane, bg=PANEL)
        bottom.pack(fill="x", padx=18, pady=12)
        self.progress = ttk.Progressbar(bottom, mode="indeterminate")
        self.action_btn = self.button(bottom, "", None, bg="#7f1d1d", hover="#991b1b")
        self.cancel_btn = self.button(bottom, "✕  Cancelar", self.cancel.set)

    # ---- estado da visão ----
    def set_view(self, view, title, subtitle=""):
        self.view, self.title_text = view, title
        self.heading.config(text=title)
        self.subtitle.config(text=subtitle)
        self.sort_col, self.sort_desc = ("path", False) if view in ("disks", "programs") else ("size", True)
        self.update_headings()
        for key, (bar, btn) in self.nav_items.items():
            active = key == view
            bar.config(bg=BLUE if active else PANEL)
            btn.config(bg=PANEL2 if active else PANEL, fg=TEXT if active else MUTED,
                       font=(FONT, 10, "bold" if active else "normal"))
        if view == "folder":
            self.up_btn.pack(side="right")
        else:
            self.up_btn.pack_forget()
        self.action_btn.pack_forget()
        self.apply_mode()

    def apply_mode(self):
        show_map = self.map_mode and self.view != "disks"
        self.map_btn.config(text="☰  Lista" if show_map else "▦  Mapa")
        if self.view == "disks":
            self.map_btn.pack_forget()
        else:
            self.map_btn.pack(side="right", padx=(12, 0), before=self.status)
        if show_map:
            self.list_frame.pack_forget()
            self.canvas.pack(fill="both", expand=True)
        else:
            self.canvas.pack_forget()
            self.list_frame.pack(fill="both", expand=True)

    def toggle_map(self):
        self.map_mode = not self.map_mode
        self.apply_mode()
        self.draw_map()

    def update_headings(self):
        for col, label in zip(COLS, VIEWS[self.view]):
            arrow = (" ▼" if self.sort_desc else " ▲") if col == self.sort_col else ""
            self.tree.heading(col, text=label + arrow, command=lambda c=col: self.sort_by(c))

    def sort_by(self, col):
        if col == self.sort_col:
            self.sort_desc = not self.sort_desc
        else:
            self.sort_col, self.sort_desc = col, col in ("size", "bar")
        self.update_headings()
        self.render()

    def on_filter(self, *_):
        # Espera a pessoa parar de digitar: reordenar centenas de milhares de linhas a cada tecla trava a UI.
        if self._filter_job:
            self.after_cancel(self._filter_job)
        self._filter_job = self.after(FILTER_DELAY_MS, self.render)

    def render(self):
        self._filter_job = None
        self.tree.delete(*self.tree.get_children())
        q = self.query.get().strip().lower()
        rows = [r for r in self.rows if q in r[1].lower() or q in r[2].lower()] if q else list(self.rows)
        rows.sort(key=SORT_KEYS[self.sort_col], reverse=self.sort_desc)
        total = sum(r[0] for r in rows)
        self.filtered, self.shown = rows, rows[:MAX_ROWS]
        for i, r in enumerate(self.shown):
            pct = r[3] if len(r) > 3 else (r[0] / total * 100 if total else 0)
            size = "—" if self.view == "programs" and not r[0] else human(r[0])
            tags = ["odd"] if i % 2 else []
            if self.view == "disks":
                tags.append("hot" if pct >= 90 else "warn" if pct >= 75 else "ok")
            self.tree.insert("", "end", iid=str(i), values=(r[1], size, share_bar(pct), r[2]), tags=tags)
        if not self.busy:
            more = f" • exibindo {fmt_int(MAX_ROWS)}" if len(rows) > MAX_ROWS else ""
            self.status.config(text=f"{fmt_int(len(rows))} item(ns) • {human(total)}{more}")
        self.draw_map()

    def draw_usage(self, _e=None):
        c = self.usage_bar
        c.delete("all")
        c.create_rectangle(0, 0, c.winfo_width() * self.usage_pct / 100, 6,
                           fill=usage_color(self.usage_pct), width=0)

    # ---- mapa (treemap) ----
    def item_style(self, row):
        """(cor, nome da legenda) — a cor segue o tipo do item, nunca a posição no ranking."""
        if row is None:
            return REST_COLOR, "Itens menores"
        if self.view == "types":
            return CATEGORY_COLOR.get(row[1], OTHER[1]), row[1]
        if self.view == "folder" and row[2].startswith("📁"):
            return FOLDER_COLOR, "Pastas"
        cat = "Programas e bibliotecas" if self.view == "programs" else category_of(row[1])
        return CATEGORY_COLOR[cat], cat

    def label_of(self, row):
        if self.view in ("types", "programs"):
            return row[1]
        return os.path.basename(row[1].rstrip("\\/")) or row[1]

    def draw_map(self):
        if not (self.map_mode and self.view != "disks"):
            return
        c = self.canvas
        c.delete("all")
        self.map_hits, self.hover = [], None
        w, h = c.winfo_width(), c.winfo_height()
        legend_h = int(30 * self.px)
        rows = [r for r in self.filtered if r[0] > 0]
        if not rows or w < 50 or h < 50:
            msg = "Analisando…" if self.busy else "Nada para exibir"
            c.create_text(w / 2, h / 2, text=msg, fill=MUTED, font=(FONT, 11))
            return
        rows.sort(key=lambda r: r[0], reverse=True)
        items = [(r[0], r) for r in rows[:MAP_ITEMS]]
        rest = rows[MAP_ITEMS:]
        if rest:
            items.append((sum(r[0] for r in rest), None))
            items.sort(key=lambda it: it[0], reverse=True)
        self.map_total = sum(it[0] for it in items)
        self.map_rest = len(rest)
        legend = {}
        for (x, y, rw, rh), (size, row) in zip(squarify([it[0] for it in items], 0, 0, w, h - legend_h), items):
            color, name = self.item_style(row)
            legend.setdefault(name, color)
            box = (x + 1, y + 1, x + rw - 1, y + rh - 1)  # 2px de respiro entre blocos
            c.create_rectangle(*box, fill=color, outline="")
            self.map_hits.append((box, size, row))
            self.draw_map_label(box, size, row)
        self.draw_legend(legend, h - legend_h + 8)

    def draw_map_label(self, box, size, row):
        x0, y0, x1, y1 = box
        bw, bh = x1 - x0, y1 - y0
        if bw < 46 * self.px or bh < 18 * self.px:
            return
        name = self.label_of(row) if row else f"+{fmt_int(self.map_rest)} itens menores"
        chars = max(3, int((bw - 12) / (6.5 * self.px)))
        name = name if len(name) <= chars else name[:chars - 1] + "…"
        self.canvas.create_text(x0 + 7, y0 + 5, text=name, anchor="nw", fill="white", font=(FONT, 9, "bold"))
        if bh >= 36 * self.px:
            self.canvas.create_text(x0 + 7, y0 + 5 + 17 * self.px, text=human(size), anchor="nw",
                                    fill="#e6ecf5", font=(FONT, 8))

    def draw_legend(self, legend, y):
        x = 2
        for name, color in legend.items():
            self.canvas.create_rectangle(x, y + 2, x + 10, y + 12, fill=color, outline="")
            t = self.canvas.create_text(x + 16, y + 7, text=name, anchor="w", fill=MUTED, font=(FONT, 8))
            x = self.canvas.bbox(t)[2] + 18

    def hit(self, event):
        for box, size, row in self.map_hits:
            if box[0] <= event.x <= box[2] and box[1] <= event.y <= box[3]:
                return box, size, row
        return None

    def set_hover(self, found, event=None):
        c = self.canvas
        c.delete("hl", "tip")
        self.hover = found
        if not found:
            return
        box, size, row = found
        c.create_rectangle(*box, outline=TEXT, width=2, tags="hl")
        pct = size / self.map_total * 100 if self.map_total else 0
        if row:
            lines = [row[1], f"{human(size)}  •  {pct:.1f}% do exibido".replace(".", ",", 1), row[2]]
        else:
            lines = [f"{fmt_int(self.map_rest)} itens menores agrupados", human(size)]
        t = c.create_text(event.x + 16, event.y + 16, text="\n".join(lines), anchor="nw", fill=TEXT,
                          font=(FONT, 9), tags="tip")
        x0, y0, x1, y1 = c.bbox(t)
        # Perto da borda, o tooltip vira para o outro lado do cursor.
        dx = -(x1 - x0) - 32 if x1 > c.winfo_width() - 10 else 0
        dy = -(y1 - y0) - 32 if y1 > c.winfo_height() - 10 else 0
        c.move(t, dx, dy)
        x0, y0, x1, y1 = c.bbox(t)
        bg = c.create_rectangle(x0 - 8, y0 - 6, x1 + 8, y1 + 6, fill=PANEL2, outline=LINE, tags="tip")
        c.tag_lower(bg, t)

    def on_map_motion(self, event):
        found = self.hit(event)
        if found is not self.hover or found:
            self.set_hover(found, event)

    def on_map_double(self, event):
        found = self.hit(event)
        if found and found[2]:
            self.activate(found[2][1])

    def on_map_menu(self, event):
        found = self.hit(event)
        if found and found[2]:
            self.show_menu(found[2][1], event)

    # ---- execução em segundo plano ----
    def is_busy(self):
        if self.busy:
            messagebox.showinfo(APP, "Aguarde a análise atual terminar ou clique em Cancelar.")
        return self.busy

    def tick(self):
        self.scanned += 1  # só exibição: perder um incremento entre threads não importa

    def start(self, view, title, subtitle, task):
        if self.is_busy():
            return
        self.busy, self.scanned, self.phase = True, 0, "Analisando"
        self.cancel = threading.Event()
        self.cancel_btn.config(command=self.cancel.set)
        self.set_view(view, title, subtitle)
        self.rows = []
        self.render()
        self.progress.pack(side="left", fill="x", expand=True, padx=(0, 12))
        self.progress.start(12)
        self.cancel_btn.pack(side="right")

        def run():
            try:
                rows, err = task(), None
            except Exception as e:  # mostrado ao usuário em finish()
                rows, err = [], e
            self.after(0, lambda: self.finish(rows, err))

        threading.Thread(target=run, daemon=True).start()
        self.poll()

    def poll(self):
        if self.busy:
            self.status.config(text=f"{self.phase}…  {fmt_int(self.scanned)} arquivo(s)")
            self.after(250, self.poll)

    def finish(self, rows, err):
        self.busy = False
        self.progress.stop()
        self.progress.pack_forget()
        self.cancel_btn.pack_forget()
        if err:
            messagebox.showerror(APP, str(err))
        self.rows = rows
        self.render()
        if self.cancel.is_set():
            self.status.config(text=self.status.cget("text") + " • cancelado (parcial)")
        if self.view == "dup" and self.dup_groups:
            wasted = sum(size * (len(g) - 1) for size, g in self.dup_groups)
            self.subtitle.config(text=f"{self.dup_folder} • {len(self.dup_groups)} grupo(s) • "
                                      f"espaço recuperável: {human(wasted)}")
            self.show_action("♻  Mover cópias extras para a Lixeira", self.remove_duplicates)
        if self.view == "temp" and rows:
            self.show_action("🗑  Limpar selecionados", self.clean_temp)

    def show_action(self, text, cmd):
        self.action_btn.config(text=text, command=cmd)
        self.action_btn.pack(side="right")

    def ask_folder(self, title):
        return None if self.is_busy() else filedialog.askdirectory(title=title, parent=self)

    # ---- ferramentas ----
    def refresh_disks(self):
        if self.is_busy():
            return
        self.set_view("disks", "Visão geral dos discos", "Duplo clique em uma unidade para ver o que ocupa espaço")
        if os.name == "nt":
            import ctypes
            mask = ctypes.windll.kernel32.GetLogicalDrives()
            drives = [f"{chr(65 + i)}:\\" for i in range(26) if mask & (1 << i)]
        else:
            drives = ["/"]
        self.disk_data = []
        for d in drives:
            try:
                u = shutil.disk_usage(d)
            except OSError:
                continue
            pct = u.used / u.total * 100 if u.total else 0
            self.disk_data.append({"drive": d, "total": u.total, "used": u.used, "free": u.free, "pct": pct})
        total = sum(d["total"] for d in self.disk_data)
        used = sum(d["used"] for d in self.disk_data)
        self.usage_pct = used / total * 100 if total else 0
        self.metric_labels["total"].config(text=human(total))
        self.metric_labels["used"].config(text=human(used))
        self.metric_labels["free"].config(text=human(total - used))
        self.metric_labels["pct"].config(text=f"{self.usage_pct:.1f}%".replace(".", ","),
                                         fg=usage_color(self.usage_pct))
        self.draw_usage()
        self.rows = [(d["total"], d["drive"], f"Usado {human(d['used'])} • Livre {human(d['free'])}", d["pct"])
                     for d in self.disk_data]
        self.render()

    def analyze(self, folder):
        self.current_folder = folder
        self.start("folder", "O que ocupa espaço nesta pasta", folder,
                   lambda: folder_breakdown(folder, self.cancel, self.tick))

    def choose_folder(self):
        folder = self.ask_folder("Selecione uma pasta para analisar")
        if folder:
            self.analyze(os.path.normpath(folder))

    def go_up(self):
        if not self.current_folder:
            return
        parent = str(Path(self.current_folder).parent)
        if parent == self.current_folder:
            self.refresh_disks()
        else:
            self.analyze(parent)

    def scan_types(self):
        folder = self.ask_folder("Qual pasta (ou unidade) classificar por tipo de arquivo?")
        if folder:
            self.map_mode = True
            folder = os.path.normpath(folder)
            self.start("types", "Espaço por tipo de arquivo", folder,
                       lambda: type_breakdown(folder, self.cancel, self.tick))

    def scan_large(self):
        folder = self.ask_folder("Onde procurar arquivos grandes?")
        if folder:
            self.start("large", f"Arquivos com {human(LARGE)} ou mais", os.path.normpath(folder),
                       lambda: [(st.st_size, p, fmt_date(st.st_mtime))
                                for p, st in iter_files(folder, self.cancel, self.tick) if st.st_size >= LARGE])

    def scan_old(self):
        folder = self.ask_folder("Onde procurar arquivos antigos?")
        if not folder:
            return
        days = tkinter.simpledialog.askinteger("Arquivos antigos", "Mostrar arquivos sem alteração há quantos dias?",
                                               initialvalue=180, minvalue=1, maxvalue=36500, parent=self)
        if not days:
            return
        cutoff = (datetime.now() - timedelta(days=days)).timestamp()
        self.start("old", f"Arquivos sem alteração há mais de {days} dias", os.path.normpath(folder),
                   lambda: [(st.st_size, p, fmt_date(st.st_mtime))
                            for p, st in iter_files(folder, self.cancel, self.tick) if st.st_mtime < cutoff])

    def dup_rows(self):
        rows = []
        for n, (size, group) in enumerate(self.dup_groups, 1):
            keep = min(group, key=lambda pm: (pm[1], pm[0]))[0]
            for p, _ in group:
                mark = " • ★ original (mantido)" if p == keep else ""
                rows.append((size, p, f"Grupo {n} • {len(group)} cópias{mark}"))
        return rows

    def scan_duplicates(self):
        folder = self.ask_folder("Onde procurar arquivos duplicados?")
        if not folder:
            return
        self.dup_folder = folder = os.path.normpath(folder)

        def task():
            mtimes, files = {}, []
            for p, st in iter_files(folder, self.cancel, self.tick):
                files.append((p, st.st_size))
                mtimes[p] = st.st_mtime
            self.phase, self.scanned = "Comparando conteúdo", 0
            groups = find_duplicates(files, self.cancel, self.tick)
            self.dup_groups = [(size, [(p, mtimes[p]) for p in paths]) for size, paths in groups]
            return self.dup_rows()

        self.dup_groups = []
        self.start("dup", "Duplicados confirmados por SHA-256", folder, task)

    def remove_duplicates(self):
        selected = set(self.selected_paths())
        paths = plan_duplicate_removal([g for _, g in self.dup_groups], selected, protected_roots())
        if not paths:
            messagebox.showinfo(APP, "Nada a remover. A cópia mais antiga de cada grupo é sempre mantida, e "
                                     "pastas do Windows, de programas, AppData e de projetos (.git, node_modules…) são ignoradas.")
            return
        size_of = {r[1]: r[0] for r in self.rows}
        scope = "dos grupos selecionados" if selected else "de todos os grupos"
        if not messagebox.askyesno(APP, f"Mover {fmt_int(len(paths))} cópia(s) extra(s) {scope} para a Lixeira "
                                        f"({human(sum(size_of.get(p, 0) for p in paths))})?\n\n"
                                        "• A cópia mais antiga de cada grupo é mantida.\n"
                                        "• Pastas do Windows, de programas, AppData e de projetos (.git, node_modules…) são ignoradas.\n"
                                        "• Tudo pode ser restaurado pela Lixeira."):
            return

        def task():
            moved = send_to_recycle_bin(paths)
            gone = {p for p in paths if not os.path.lexists(p)}
            self.dup_groups = [(s, [pm for pm in g if pm[0] not in gone]) for s, g in self.dup_groups]
            self.dup_groups = [(s, g) for s, g in self.dup_groups if len(g) > 1]
            msg = f"{fmt_int(moved)} de {fmt_int(len(paths))} cópia(s) movida(s) para a Lixeira."
            self.after(0, lambda: messagebox.showinfo(APP, msg))
            return self.dup_rows()

        self.start("dup", "Duplicados confirmados por SHA-256", self.dup_folder, task)

    def scan_programs(self):
        if os.name != "nt":
            messagebox.showinfo(APP, "A lista de programas instalados está disponível apenas no Windows.")
            return
        self.start("programs", "Programas instalados",
                   "Tamanho informado pelo próprio instalador (pode estar ausente)", installed_programs)

    def temp_task(self):
        return [(st.st_size, p, fmt_date(st.st_mtime))
                for root in temp_roots() for p, st in iter_files(root, self.cancel, self.tick)]

    def scan_temp(self):
        self.start("temp", "Arquivos temporários",
                   "Selecione (Ctrl+A para todos) e clique em Limpar • arquivos em uso são ignorados",
                   self.temp_task)

    def clean_temp(self):
        roots = temp_roots()
        paths = [p for p in self.selected_paths() if is_inside(p, roots)]
        if not paths:
            messagebox.showwarning(APP, "Selecione arquivos temporários na lista (Ctrl+A seleciona todos).")
            return
        wanted = set(paths)
        size = sum(r[0] for r in self.rows if r[1] in wanted)
        choice = messagebox.askyesnocancel(
            APP, f"Limpar {fmt_int(len(paths))} arquivo(s) temporário(s) ({human(size)})?\n\n"
                 "Sim — excluir permanentemente (libera o espaço agora)\n"
                 "Não — mover para a Lixeira (recuperável)\n"
                 "Cancelar — não fazer nada")
        if choice is None:
            return

        def task():
            if choice:
                removed, freed = delete_permanently(paths)
                msg = f"{fmt_int(removed)} de {fmt_int(len(paths))} arquivo(s) excluído(s) • {human(freed)} liberados."
            else:
                moved = send_to_recycle_bin(paths)
                msg = (f"{fmt_int(moved)} de {fmt_int(len(paths))} arquivo(s) movido(s) para a Lixeira. "
                       "O espaço é liberado ao esvaziá-la.")
            self.after(0, lambda: messagebox.showinfo(APP, msg))
            return self.temp_task()

        self.start("temp", "Arquivos temporários", "Limpeza concluída — lista atualizada", task)

    # ---- exportação ----
    def export_csv(self):
        if not self.rows:
            messagebox.showinfo(APP, "Execute uma análise antes de exportar.")
            return
        path = filedialog.asksaveasfilename(defaultextension=".csv", filetypes=[("CSV", "*.csv")],
                                            initialfile="storage_report.csv", parent=self)
        if not path:
            return
        h = VIEWS[self.view]
        try:
            with open(path, "w", newline="", encoding="utf-8-sig") as f:
                w = csv.writer(f, delimiter=";")  # ";" abre corretamente no Excel em português
                w.writerow(["Bytes", h[1].title(), h[0].title(), h[3].title()])
                for r in self.rows:
                    w.writerow([r[0], human(r[0]), r[1], r[2]])
        except OSError as e:
            messagebox.showerror(APP, f"Não foi possível salvar o CSV:\n{e}")
            return
        messagebox.showinfo(APP, f"CSV salvo em:\n{path}")

    def export_html(self):
        path = filedialog.asksaveasfilename(defaultextension=".html", filetypes=[("Relatório HTML", "*.html")],
                                            initialfile="relatorio_storage_analyzer.html", parent=self)
        if not path:
            return
        rows = [] if self.view == "disks" else self.rows
        try:
            Path(path).write_text(build_report(self.disk_data, self.title_text, VIEWS[self.view], rows),
                                  encoding="utf-8")
        except OSError as e:
            messagebox.showerror(APP, f"Não foi possível salvar o relatório:\n{e}")
            return
        webbrowser.open(Path(path).as_uri())

    # ---- interação com a lista e o mapa ----
    def selected_paths(self):
        return [self.shown[int(i)][1] for i in self.tree.selection()]

    def focused_path(self):
        i = self.tree.focus()
        return self.shown[int(i)][1] if i else None

    def activate(self, p):
        if not p:
            return
        if self.view in ("disks", "folder") and os.path.isdir(p):
            if not self.is_busy():
                self.analyze(p)
        else:
            self.open_path(p)

    def open_path(self, p):
        try:
            reveal(p)
        except OSError as e:
            messagebox.showerror(APP, f"Não foi possível abrir:\n{e}")

    def on_tree_menu(self, event):
        iid = self.tree.identify_row(event.y)
        if not iid:
            return
        if iid not in self.tree.selection():
            self.tree.selection_set(iid)
        self.tree.focus(iid)
        self.show_menu(self.shown[int(iid)][1], event)

    def show_menu(self, p, event):
        self.menu.delete(0, "end")
        if os.path.isdir(p):
            self.menu.add_command(label="🔎  Analisar esta pasta", command=lambda: self.is_busy() or self.analyze(p))
        if os.path.exists(p):
            self.menu.add_command(label="📂  Mostrar no Explorer", command=lambda: self.open_path(p))
        self.menu.add_command(label="📋  Copiar caminho/nome", command=lambda: self.copy(p))
        if self.view == "temp" and not self.map_mode:
            self.menu.add_separator()
            self.menu.add_command(label="🗑  Limpar selecionados", command=self.clean_temp)
        self.menu.tk_popup(event.x_root, event.y_root)

    def copy(self, text):
        self.clipboard_clear()
        self.clipboard_append(text)
        self.status.config(text="Copiado para a área de transferência")


if __name__ == "__main__":
    if os.name == "nt":
        try:  # texto nítido em telas com escala > 100%
            import ctypes
            ctypes.windll.shcore.SetProcessDpiAwareness(1)
        except (AttributeError, OSError):
            pass
    App().mainloop()
