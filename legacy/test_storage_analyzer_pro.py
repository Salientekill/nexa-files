import os
import threading

from analyzer_core import (build_report, category_of, find_duplicates, folder_breakdown, human,
                           is_inside, iter_files, plan_duplicate_removal, share_bar, squarify,
                           type_breakdown)


def test_human():
    assert human(0) == "0 B"
    assert human(1536) == "1,5 KB"
    assert human(5 * 1024 ** 3) == "5,0 GB"


def test_share_bar_clamps():
    assert share_bar(150).endswith("100,0%")
    assert share_bar(-5).startswith("▱")


def test_scan_breakdown_and_duplicates(tmp_path):
    (tmp_path / "sub").mkdir()
    (tmp_path / "sub" / "a.bin").write_bytes(b"x" * 100_000)
    (tmp_path / "b.bin").write_bytes(b"x" * 100_000)
    (tmp_path / "c.bin").write_bytes(b"x" * 99_999 + b"y")  # mesmo tamanho, conteúdo diferente
    (tmp_path / "s1.txt").write_bytes(b"pequeno")  # duplicado menor que o hash parcial
    (tmp_path / "s2.txt").write_bytes(b"pequeno")
    (tmp_path / "$RECYCLE.BIN").mkdir()
    (tmp_path / "$RECYCLE.BIN" / "skip.bin").write_bytes(b"z")

    files = {os.path.basename(p) for p, _ in iter_files(str(tmp_path))}
    assert files == {"a.bin", "b.bin", "c.bin", "s1.txt", "s2.txt"}

    rows = folder_breakdown(str(tmp_path))
    sub = next(r for r in rows if r[1].endswith("sub"))
    assert sub[0] == 100_000 and "1 arquivo" in sub[2]

    groups = find_duplicates([(p, st.st_size) for p, st in iter_files(str(tmp_path))])
    names = [{os.path.basename(p) for p in g} for _, g in groups]
    assert names == [{"a.bin", "b.bin"}, {"s1.txt", "s2.txt"}]


def test_iter_files_cancel(tmp_path):
    (tmp_path / "a").write_text("1")
    cancel = threading.Event()
    cancel.set()
    assert list(iter_files(str(tmp_path), cancel)) == []


def test_is_inside(tmp_path):
    root = tmp_path / "Temp"
    root.mkdir()
    assert is_inside(str(root / "x.tmp"), [str(root)])
    assert is_inside(str(root / "x.tmp").upper(), [str(root)]) == (os.name == "nt")
    assert not is_inside(str(root), [str(root)])
    assert not is_inside(str(tmp_path / "TempEvil" / "x"), [str(root)])
    assert not is_inside(str(root / ".." / "outside.txt"), [str(root)])


def test_report_escapes_html():
    page = build_report([], "t", ("A", "B", "C", "D"), [(1, "<script>alert(1)</script>.txt", "x")])
    assert "<script>alert" not in page and "&lt;script&gt;" in page


def test_plan_duplicate_removal_keeps_oldest_and_protected(tmp_path):
    sysdir = str(tmp_path / "Windows")
    groups = [[("C:/a/novo.jpg", 200), ("C:/a/velho.jpg", 100), ("C:/b/meio.jpg", 150)],
              [(sysdir + "/x.dll", 50), ("C:/c/x.dll", 10)]]
    assert plan_duplicate_removal(groups, protected=[sysdir]) == ["C:/a/novo.jpg", "C:/b/meio.jpg"]
    # Selecionar só o original não remove nada daquele grupo.
    assert plan_duplicate_removal(groups, {"C:/a/velho.jpg"}) == []
    assert plan_duplicate_removal(groups, {"C:/b/meio.jpg"}) == ["C:/b/meio.jpg"]
    repo = [[("C:/p/a.txt", 1), ("C:/p/.git/objects/a", 2), ("C:/p/node_modules/x/a.txt", 3)]]
    assert plan_duplicate_removal(repo) == []


def test_squarify_fills_area_without_overlap():
    values = [500, 300, 120, 50, 20, 9, 1]
    rects = squarify(values, 0, 0, 400, 300)
    assert len(rects) == len(values)
    assert abs(sum(w * h for _, _, w, h in rects) - 400 * 300) < 1e-6
    for (x, y, w, h), v in zip(rects, values):
        assert x >= -1e-9 and y >= -1e-9 and x + w <= 400 + 1e-6 and y + h <= 300 + 1e-6
        assert abs(w * h - v / sum(values) * 400 * 300) < 1e-6
    assert squarify([], 0, 0, 10, 10) == [] and squarify([1], 0, 0, 0, 10) == []


def test_type_breakdown(tmp_path):
    (tmp_path / "f.MP4").write_bytes(b"v" * 300)
    (tmp_path / "g.jpg").write_bytes(b"i" * 100)
    (tmp_path / "semext").write_bytes(b"o" * 10)
    rows = type_breakdown(str(tmp_path))
    assert [(r[0], r[1]) for r in rows] == [(300, "Vídeos"), (100, "Imagens"), (10, "Outros")]
    assert ".mp4" in rows[0][2] and category_of("x.PDF") == "Documentos"
