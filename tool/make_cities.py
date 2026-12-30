"""Gera assets/cidades.gz: o nome das cidades para o Mapa das fotos, sem perguntar a nenhum site.

Uso: baixe cities1000.zip de https://download.geonames.org/export/dump/ (GeoNames, CC BY 4.0) e rode
  python tool/make_cities.py caminho/cities1000.zip

Uma linha por cidade, "nome<TAB>latitude<TAB>longitude" em centésimos de grau: do Brasil e de Portugal, todas com mais
de mil habitantes; do resto do mundo, as com mais de 15 mil. Bairros (PPLX) ficam de fora.
"""

import gzip
import io
import sys
import zipfile

rows = []
with zipfile.ZipFile(sys.argv[1]) as z, z.open('cities1000.txt') as f:
    for line in io.TextIOWrapper(f, encoding='utf-8'):
        c = line.rstrip('\n').split('\t')
        name, lat, lon, kind, country, people = c[1], float(c[4]), float(c[5]), c[7], c[8], int(c[14])
        if kind == 'PPLX' or (country not in ('BR', 'PT') and people < 15000):
            continue
        rows.append((round(lat * 100), round(lon * 100), name))
rows.sort()
text = ''.join(f'{n}\t{a}\t{o}\n' for a, o, n in rows).encode()
with open('assets/cidades.gz', 'wb') as out:
    out.write(gzip.compress(text, 9, mtime=0))
print(len(rows), 'cidades')
