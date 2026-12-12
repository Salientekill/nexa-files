# ES File Explorer (v4.4.3.9) — percurso ao vivo, tela por tela

Levantamento feito em 2026-12-12 no emulador (`emulator-5554`, 1080x2400, Android 14/15 com Google Play), app `com.estrongs.android.pop`, sem login e sem premium. Objetivo: paridade de recursos com o Nexa Files.

- Capturas: `C:\Users\Marcos\AppData\Local\Temp\claude\C--Users-Marcos-Pictures-nada-StorageAnalyzerPRO\1a2c7134-f22f-4313-8eea-afa06f898933\scratchpad\es-live\` (reduzidas para 540x1200). O nome de cada captura aparece no início da seção.
- Pasta de teste no aparelho: `/sdcard/EsTest` (Pasta1, app.apk, arquivo.zip, foto.jpg, musica.mp3, nota.txt, video.mp4, filme.mp4, filme.srt).
- Observação: `musica.mp3`, `video.mp4` e `app.apk` são arquivos sintéticos (não tocam / APK inválido). Por isso, a reprodução real foi testada com `filme.mp4` (vídeo válido), e o diálogo de APK válido foi testado com `Download/es.apk`.
- Legenda: **[BLOQUEADO]** significa que não deu para explorar (exige login, premium, root, aparelho real ou instalar algo).

---

## 1. Tela inicial (Home)

### 1.1 Home — `01-home.png`, `02-home-scroll.png`, `04-home-bottom.png`
- **Barra superior**:
  - ☰ (Navigate up) abre a barra lateral (seção 2).
  - "Chip" de aba/janela com ícone de casa + "Home" + **X**, que fecha a janela. Ao lado ficam ícones pequenos das outras janelas abertas (ex.: Note Editor, Cloud), e tocar num deles troca de janela. As janelas são uma lista horizontal de abas.
  - 🔍 Pesquisa (seção 4).
  - ⋮ Mais (1.3).
- **Linha de categorias**: Images, Movies, Documents, Music, APP. Cada uma abre a biblioteca da categoria (seção 5).
- **Card "Internal Storage"**: anel com % de uso (20%/19%) e "1.90 GB / 9.70 GB". Tocar abre o navegador Local em `/storage/emulated/0`.
- **Card "Space Analyzer"** ("more files to clean"): abre o Analisador (seção 7).
- **Grade de ferramentas** (configurável no editor do Toolbox): Cleaner, Cloud Drive, Compressed, Sender, Note Editor, Network, Recycle Bin, Downloader, View on PC, All Tools.
- **"New Files"**: feed de arquivos novos agrupados por tempo e origem ("40 mins ago · 1 image from SD Card", "1 song from EsTest", "1 APK from EsTest"...). Mostra miniaturas, e os cards de APK trazem nome, versão, tamanho e o selo "Installed". Ícone 👁 recolhe/oculta o feed (`03-home-eye.png`), e **>** abre a tela New Files (1.6). Tocar num grupo abre os arquivos.
- **"Bookmarks"**: seção de favoritos no fim da Home.
- Botão flutuante de gestos (só com Gesture ativado, ver `A46-search.png`): pílula lateral com ⌫, 🔍, 🙂 e ☰.

### 1.2 Diálogo "New" (⋮ > NEW na Home) — `06-home-new.png`, `09-new-type.png`
- Campo **Path** e lista suspensa **Type**: `http(Web)`, `file(Local)`, `https(Web)`, `samba(LAN)`.
- CANCEL / OK. Cria uma nova janela/aba apontando para o caminho ou URL.

### 1.3 Menu ⋮ da Home — `05-home-more.png`
- **NEW** (1.2), **REFRESH**, **WINDOWS** (1.4), **HISTORY** (1.5).

### 1.4 Windows (gerenciador de janelas) — `07-windows.png`
- Lista das janelas abertas com miniatura (ex.: Home, Cloud Drive) e contador.
- Rodapé: **New** (nova janela), **Default** (define as janelas padrão de inicialização), **Clear All** (fecha todas).

### 1.5 History — `08-history.png`
- Lista de caminhos visitados (Device, "Internal Storage (1.98 GB/9.70 GB)"...). Tocar navega até o caminho.
- Botão **Clear**.

### 1.6 New Files (tela completa) — `A82-newfiles.png`, `A82b-newfiles-more.png`
- Filtros no topo: **Image,etc.** (tipos) e **All Apps** (app de origem).
- Linha do tempo agrupada ("15 mins ago · 1 image from SD Card"...).
- ⋮: REFRESH, CLEAR, NOTIFICATION SETTINGS, FLOATING SETTINGS, WINDOWS.

---

## 2. Barra lateral (drawer)

### 2.1 Estrutura — `10-sidebar.png`, `11-sidebar2.png`, `19-sb-favorite.png` … `23-sb-tools.png`
Os grupos funcionam em sanfona: abrir um fecha o outro.
- **Login now** ("Open members immediately enjoy all privileges"): leva ao login (2.2).
- **Premium** (botão "view"): página de assinatura **[BLOQUEADO, compra]**.
- **Auto backup** (2.3).
- **Favorite**: lista de favoritos e item **Add** (adiciona a pasta atual).
- **Local**: Home, Device (`/`), Download, Internal Storage.
- **Library**: Images, Music, Movies, Documents, APP, Compressed.
- **Network**: Network, LAN, Cloud Drive, FTP, Android TV, Bluetooth, View on PC, Sender.
- **Tools**: Download Manager, Space Analyzer, Music Player, Hide List, Cleaner, Note Editor, Recycle Bin, Gesture, **Show hidden files** (interruptor).
- **System hidden files** (interruptor).
- **Theme** (2.5), **Settings** (seção 12), **Exit** (fecha o app).

### 2.2 Login — `18-login.png`, `18b-login-more.png`
- Campos de e-mail e senha, Login, Register, Forgot password, "More login methods" e caixa "I have read and agree to the User agreement and Privacy Policy". **[BLOQUEADO, login não feito]**

### 2.3 Auto backup — `13-auto-backup.png`, `14-auto-backup-adv.png`, `15-auto-backup-toggle.png`, `16-add-account.png`, `17-backup-path.png`
- Interruptores (estado inicial "Unabled"): **Auto backup pictures / videos / files / music**. Cada linha abre a página do tipo (ex.: "Auto backup pictures", com "Auto store precious memory", **View backup pictures** e **Select backup folder**).
- **Set backup account**: "Create and manage cloud account" e **Add account**, que abre "Please select backup account" com Baidu NetDisk, Gdrive, smb, webdav e ftp.
- **Set backup path**: "Custom backup destination".
- **Advanced Settings**: "Auto backup over WIFI only" e "Auto backup Frequency" (2 hours).
- Ligar sem configurar mostra um checklist: Set backup Cloud, Set backup path, Set backup content, Set backup switch, "Got it".
- **[BLOQUEADO]**: o backup real exige uma conta de nuvem.

### 2.4 Gesture — `24-gesture.png`, `25-gesture-add.png`, `25b-gesture-common.png`
- Interruptor **Enable Gesture**. Estados vazios: "Gesture disabled" / "No gesture defined".
- Barra: **Add a gesture** e **Set the position** (posição do botão flutuante).
- Add, primeiro passo: **Select Action**, com Open folder, Common (Back, Refresh, Close, Exit, Open Fast Access, Settings), Windows e Other apps (abrir app). Depois o usuário desenha o gesto.
- Com o gesto ativo aparece a pílula flutuante na tela. Ela foi desativada de novo ao final do teste.

### 2.5 Theme — `27-theme.png`
- Lista: Default Theme (ativo), Dawn Theme, Dark Theme, Summer Theme. Cada um tem **DOWNLOAD** (plugins de tema).
- Barra: **Uninstall** (remove um tema).
- Os downloads de tema não foram feitos, porque instalariam plugins.

---

## 3. Navegador de arquivos (Local)

### 3.1 Raiz do armazenamento interno — `A08-internal.png`, `94-local-root.png`
- Aba "Local" na barra de janelas.
- **Breadcrumb** clicável: `/ > storage > emulated > 0 > …`.
- Chip **19%** de uso no canto, que abre o Analisador.
- Grade de pastas com ícones especiais (DCIM câmera, Download seta, Android engrenagem, backups com o logo ES, Movies play, Music nota, Pictures, Ringtones).
- Nesta build **não há barra inferior fixa**: as ações ficam no ⋮ e no toque longo. A opção "Show the Select button / Windows button on the tool bar" existe em Display settings.

### 3.2 Menu ⋮ do navegador — `A09-local-menu.png`
- **NEW** (`A10-local-new.png`): Folder, Word, Excel, PowerPoint, File. Cria uma pasta ou um documento vazio a partir do nome digitado.
- **REFRESH**.
- **VIEW** (`A11-local-view.png`):
  - Layouts: Large/Medium/Small **Icon**, Large/Medium/Small **List**, Large/Medium/Small **Detail**. O modo Detail mostra tamanho, permissões (`-rw`, `drw`) e data.
  - **Sort**: Name, Type, Size, Modified, cada um com ascendente/descendente.
- **WINDOWS**, **FILE ANALYZER** (seção 7), **HISTORY**.

### 3.3 Pasta de teste em modo Detail — `A16-estest.png`
- Cada linha mostra ícone ou miniatura, nome, tamanho ("0 item" para pasta), permissões e data/hora, mais um ponto à direita (selecionar).

### 3.4 Toque longo: seleção e barra inferior — `A17-long-*.png`
- Topo: contador "1/7", **Select All** (vira Select None), **Select Interval** (seleciona o intervalo entre dois itens) e **Cancel**.
- Rodapé (todos os tipos): **Copy**, **Cut**, **Delete**, **Rename**, **More**.

### 3.5 Menus "More" por tipo — `A18-more-*.png`
| Tipo | Itens do More |
|---|---|
| Pasta | HIDE, ADD TO DESKTOP, CHROMECAST, SHARE, ADD TO PLAYING, PLAY, ADD TO FAVORITE, BACKUP TO PCS, DECRYPT, ENCRYPT, ASSOCIATE APP, COMPRESS, PROPERTIES, MOVE TO, COPY TO, WEB SEARCH, AUTO BACKUP |
| APK | SEND, HIDE, ADD TO DESKTOP, SHARE, INSTALL, OPEN AS, ADD TO FAVORITE, BACKUP TO PCS, ENCRYPT, COMPRESS, EXTRACT TO, OPEN, PROPERTIES, MOVE TO, COPY TO, WEB SEARCH |
| ZIP | igual ao APK, sem INSTALL |
| Imagem | SEND, HIDE, ADD TO DESKTOP, CHROMECAST, SHARE, OPEN AS, ADD TO FAVORITE, BACKUP TO PCS, ENCRYPT, COMPRESS, PROPERTIES, MOVE TO, COPY TO, WEB SEARCH |
| Áudio | HIDE, ADD TO DESKTOP, CHROMECAST, REMOTE PLAY, PLAY TO, SHARE, OPEN AS, ADD TO PLAYING, PLAY, ADD TO FAVORITE, BACKUP TO PCS, ENCRYPT, COMPRESS, PROPERTIES, MOVE TO, COPY TO, WEB SEARCH |
| Texto | SEND, HIDE, ADD TO DESKTOP, SHARE, OPEN AS, ADD TO FAVORITE, BACKUP TO PCS, ENCRYPT, COMPRESS, PROPERTIES, MOVE TO, COPY TO, WEB SEARCH |
| Vídeo | SEND, HIDE, ADD TO DESKTOP, REMOTE PLAY, PLAY TO, SHARE, OPEN AS, ADD TO FAVORITE, BACKUP TO PCS, ENCRYPT, COMPRESS, PROPERTIES, MOVE TO, COPY TO, WEB SEARCH |
| Multi (3 itens) — `A31-multi.png`, `A32-multi-more.png` | SEND, HIDE, CHROMECAST, SHARE, ADD TO PLAYING, PLAY, BACKUP TO PCS, ENCRYPT, COMPRESS, PROPERTIES, MOVE TO, COPY TO, WEB SEARCH |

O que cada ação faz (testado):
- **PROPERTIES** de pasta (`A19-folder-props.png`): nome, Type, Path (botões **Copy** e **Copy fullpath**), Contains (N arquivos, N pastas), Size em bytes, Used (tamanho em disco), **Directory Analyze** (abre o analisador na pasta), Modified, Readable/Writable/Hidden, CANCEL.
- **PROPERTIES** de arquivo (`58-img-props.png`, `58b-img-checksum.png`): igual ao da pasta, mais Resolution (imagens) e **File checksum > Show checksum**, que mostra **MD5** e **SHA-1**, cada um com COPY, e o botão SAVE (salva os hashes).
- **COMPRESS** (`A20-compress.png`): diálogo "ES Zip Viewer" com File name, Type (zip), Compress Level (Standard), Password e Show password. CANCEL/OK.
- **ENCRYPT** (`A21-encrypt.png`): senha + confirmação, Show password, **Encrypt file name**, "Send password to my email" (exige conta ES, "Please log in to the ES account"). CANCEL/OK. O inverso é **DECRYPT**.
- **ASSOCIATE APP** (`A22-associate.png`): "Select app to associate — Associate app to show app icon on folder". Opções: None ou lista de apps. Caixa "Upload your choice anonymously". CANCEL/OK.
- **HIDE** (`A23-hide-result.png`, `A23b-after-hide.png`): oculta na hora, sem confirmação. Para restaurar, use a Hide List (seção 9.6).
- **BACKUP TO PCS** (`A24-backup-pcs-google-signin.png`): abre o login do Google ("Sign in"). **[BLOQUEADO]**
- **AUTO BACKUP** (pasta): leva ao fluxo de Auto backup (2.3).
- **ADD TO DESKTOP**: cria atalho na tela inicial do launcher.
- **ADD TO FAVORITE**: adiciona a Favorite/Bookmarks.
- **SEND**: abre o radar ES Sender (seção 8.2).
- **SHARE** (`62-img-share.png`): folha de compartilhamento do sistema (Quick Share, "Save to ES", Print, Drive, Maps...).
- **OPEN AS** (`59-img-openas.png`): Text, Audio, Video, Image, Other.
- **CHROMECAST** (`63-img-cast.png`): abre o visualizador e um diálogo "Chromecast" que procura dispositivos (nenhum encontrado). **[BLOQUEADO, sem Chromecast]**
- **REMOTE PLAY / PLAY TO**: transmitir para TV ou DLNA. Não testado (sem dispositivos).
- **ADD TO PLAYING / PLAY**: adiciona à fila ou toca no ES Media Player.
- **WEB SEARCH** (`61-img-websearch.png`): abre uma aba "Web" no navegador interno do ES e pesquisa o nome do arquivo no **Baidu**.
- **MOVE TO / COPY TO** (`64-img-moveto.png`): seletor de destino. Na biblioteca de imagens aparece como grade de álbuns.
- **INSTALL / OPEN / EXTRACT TO**: ver 3.7 e 3.8.
- **Rename** (`A27-rename.png`): campo de texto com o nome atual, CANCEL/OK.
- **Rename em lote**, com mais de um item selecionado (`A33-batch-rename.png`): "Batch Rename". Monta o nome com "Input a new name" + **+** (adiciona tokens) **Number** (Start number, formato 1/01/001), **Original filename**, **Rename extension name** e **Default**. CANCEL/OK.
- **Delete** (`A28-delete.png`): "Move to Recycle Bin — Are you sure to move nota.txt to recycle bin? Size: 13 B", caixa **Move to recycle bin** (desmarcada, exclui de vez) e CANCEL/OK.

### 3.6 Copiar, Recortar e Colar — `A29-copy.png`, `A30-paste-conflict.png`
- Depois de Copy ou Cut, a barra inferior vira **Paste / New / Cancel**. Dá para navegar até outra pasta (e criar uma com **New**) antes de colar.
- Colar na mesma pasta não mostrou diálogo nem criou cópia ("foto (1)"). Na prática foi um no-op silencioso.
- Display settings tem a opção "Show Clipboard floating button", um botão flutuante que aparece quando a área de transferência tem conteúdo.

### 3.7 APK — `A01-all-apks.png`, `A02-apk-tap.png`, `A03-apk-es.png`
- Tocar num APK abre o diálogo **Properties**: Name, Version, Installed (versão instalada), Size, Package Name, **VIEW APK CONTENT**, **MARKET** (abre a loja), CANCEL e **INSTALL**. Num APK inválido aparece "N/A". A instalação não foi testada.
- **VIEW APK CONTENT** abre o APK no Compression Manager (3.8).

### 3.8 Visualizador de arquivo compactado (Compression Manager) — `A04-apk-content.png`, `A05-archive-menu.png`, `A06-archive-long.png`, `A07-archive-extract.png`, `A35-zip-tap.png`, `A36-zip-viewer.png`, `A37-zip-extractto.png`
- Tocar num zip abre o seletor "ES Zip Viewer / Nexa Files" (Always / This Time Only).
- O conteúdo aparece como lista de pastas e arquivos (tipo, tamanho, data "N/A"), com navegação por pastas.
- ⋮: REFRESH, SORT, WINDOWS.
- Toque longo: **Extract**, **Web Search**, **Copy**, com seleção (Select All / Interval / Cancel).
- Extract / EXTRACT TO: "Extract selected files to", com destino sugerido (`arquivo/`), **Current path**, **Choose path**, **AUTO** (subpasta automática) e CANCEL/OK.

### 3.9 Seletor "abrir com" do ES — `65-openwith-chooser.png`, `76-txt-open.png`, `88-music-open.png`, `A38-video-chooser.png`
- Folha própria do ES, "Select", com **Always** / **This Time Only**:
  - Imagem: ES Image Browser, ES Chromecast Player, Markup, Photos.
  - Texto: ES Note Editor, Chrome, HTML Viewer, Nexa Files.
  - Áudio: ES Media Player, ES Chromecast Player, YouTube Music.
  - Vídeo: ES Media Player, **ES video editor**, Photos.
  - Zip: ES Zip Viewer, Nexa Files.

---

## 4. Pesquisa — `A46-search.png`, `A47-search-results.png`, `A48-search-more.png`, `A49-deep-search.png`
- 🔍 transforma a barra num campo de busca com ← para voltar.
- A busca roda na pasta ou janela atual. Os resultados ("foto") listam arquivos e pastas com tamanho, permissões e data. Os resultados aceitam todas as ações de toque longo.
- No fim da lista aparece **"File not found? Try deeper search"**, que abre o diálogo "Grant permission" (BATCH AUTHORIZE / CANCEL / GRANT NOW) para dar acesso a `Android/data` (SAF).
- ⋮ nos resultados: NEW, REFRESH, VIEW, WINDOWS, HISTORY.

---

## 5. Bibliotecas (categorias da Home)

### 5.1 Images — `53-images.png`, `54-images-more.png`, `55-images-folder.png`, `56-img-longpress.png`, `57-img-more.png`
- Chips: **Last opened**, **Last created**, **Download**. Seção **All Pictures** com grade de álbuns por pasta ("共N个" é a contagem, em chinês mesmo).
- ⋮: REFRESH, VIEW, WINDOWS, FILE ANALYZER, **FILTER**, HISTORY.
- Dentro do álbum: breadcrumb "Images > EsTest" e grade de miniaturas.
- Toque longo numa imagem: Copy to, Jump to (abre a pasta real), Delete, Rename, More (SEND, WEB SEARCH, OPEN AS, CHROMECAST, ADD TO FAVORITE, PROPERTIES, SHARE, MOVE TO).

### 5.2 Movies — `68-movies.png`, `68b-movies-menu.png`, `69-movies-view.png`, `70-movies-filter.png`, `74-last-played.png`
- Chips: **Video Editing**, **Video Merging**, **Video to GIF**, **Last played** (vazio). Seção **All Videos** por pasta.
- ⋮: REFRESH, VIEW, WINDOWS, FILE ANALYZER, FILTER, HISTORY.
- **VIEW**: Album / Movies (agrupado ou lista) e Sort Name/Type/Size/Modified.
- **FILTER** (painel): Addition (Exclude system files, Include hidden files, Show library files only), Size (<1M, 1-10M, 10-100M, >100M), Date (Today, 3 days, 7 days, 1 month, 6 months), Type (Documents, Music, Movies, Images...). Botões Cancel / Reset / OK.

### 5.3 Ferramentas de vídeo — `71-video-editing.png`, `71b-video-editor.png`, `72-video-merging.png`, `73-video-to-gif.png`
- **Video Editing**: grade "All Videos" com duração. Ao escolher um vídeo abre **Edit video** (botão Save), com prévia, linha do tempo (00:00.0–00:35.5) e ferramentas **Trim, Crop, Add music, Add subtitle, Speed, Remove middle, Add image, Background image, Rotate**.
- **Video Merging**: seletor "Videos & Images" (vídeos e fotos misturados) com contador **Merge(n)**.
- **Video to GIF**: escolhe um vídeo e abre o editor de GIF.

### 5.4 Documents — `75-documents.png`
- Chips de tipo: **All, DOC, XLS, PPT, PDF, TXT, EBOOK**. Grade de documentos com ícone por tipo.

### 5.5 Music — `87-music.png`
- Chips: **Last played**, **Download**, **Last created**, **Recordings**. Seção **All Music**.
- Barra de mini-player no rodapé enquanto algo toca (título/artista). Tocar nela abre o player.

### 5.6 APP (gerenciador de apps) — `95-app.png`, `96-app-menu.png`, `97-app-usertoggle.png`, `98-app-long.png`, `99-app-more.png`, `A00-app-props-sysinfo.png`, `A01-all-apks.png`
- Chips: **All apks** (APKs no armazenamento, agrupados em Installed / Not Installed) e **Backed-up Apps** (vazio).
- Lista suspensa **User Apps / System Apps**. Linhas com ícone, nome, versão, tamanho e data.
- ⋮: REFRESH, VIEW, WINDOWS, FILE ANALYZER, HISTORY.
- Toque longo num app: **Uninstall**, **Backup** (gera APK em `/sdcard/backups/apps/`), **Properties** (abre "App info" do Android), **Share**, More (**SEND**, **ADD TO DESKTOP**). Seleção múltipla com Select All / Interval.

---

## 6. Visualizadores

### 6.1 ES Image Browser — `66-imgviewer.png`, `66b-imgviewer-tap.png`, `67-imgviewer-menu.png`
- Tela cheia em fundo preto. Um toque mostra ou esconde a interface, que some sozinha depois de ~2 s.
- Topo: nome ("foto.jpg"), álbum e posição ("EsTest (1/1)"), ícone de **busca web**, ícone de **cast** e ⋮.
- Rodapé: **tira de miniaturas** do álbum, para navegar. Também dá para deslizar entre fotos.
- ⋮: **Delete, Turn right** (girar), **Set background** (papel de parede), **Slideshow, Share, Chromecast, Properties**.

### 6.2 ES Media Player (áudio) — `89-music-player.png`, `90-player-menu.png`, `91-player-addpl.png`, `92-player-queue.png`, `93-player-lists.png`, `93c-player-lists-more.png`, `93d-player-settings.png`, `93e-song-rowmenu.png`, `93g-song-more.png`, `A89-musicplayer-sb.png`
- Topo: ←, alternância entre **tocando agora** e **listas**, e ⋮.
- Tela "tocando agora": título, artista, disco giratório com arte, barra de progresso com tempos, ⏮ ▶ ⏭.
- Rodapé: **repetir**, **aleatório**, **busca web**, **adicionar à playlist** (diálogo "Save to play list": Unsaved list / Create new play list) e **fila** (Unsaved list).
- ⋮ (tocando agora): ADD TO PLAYLIST, REMOVE FROM PLAYLIST, DELETE FILE, SET RINGTONE, SHARE, CHROMECAST, PROPERTIES, EXIT.
- Tela de listas: lista suspensa **All Songs** / playlists, linhas numeradas (título, pasta) com ponto de seleção.
  - ⋮: **SETTINGS** ("Only show audio files >500KB in the playlist"), CHROMECAST, EXIT.
  - Seleção: 1/3, Select All, Select Interval, Cancel. Rodapé: **Play, Add to playlist, Set ringtone, Share, More** (WEB SEARCH, DELETE, PROPERTIES).
- Abrir pela barra lateral (Tools > Music Player) vai direto para a tela de listas.
- O MP3 de teste é sintético (00:00), então áudio real não foi verificado.

### 6.3 ES Media Player (vídeo) — `A39-video-player.png`, `A40-video-more.png`, `A41-video-subtitle.png`, `A44-video-aspect.png`
- Player de tela cheia. Um toque mostra os controles, que somem rápido.
- Topo: **X** (fechar), título, **cast** e **⋯**. Na lateral direita, **lápis** (abre o editor de vídeo).
- ⋯ abre a folha "Video Player Setting":
  - **Subtitle**: Available Subtitles ("No subtitles"), External Subtitles (**Import**), Subtitle Settings e Preferences. Não carregou o `filme.srt` ao lado automaticamente.
  - **Audio track**.
  - **Aspect Ratio**: Original, Fill, 16X9, 4X3.
  - **Continuous Play** (tocar o próximo).
  - **Properties**, **Share**.

### 6.4 ES Note Editor — `77-note-editor.png`, `78-note-menu.png`, `78b-note-other.png`, `79-note-tab.png`, `80-note-settings.png`, `80-note-settings-1.png`, `81-note-docinfo.png` … `86-note-find.png`, `A56-note-editor-home.png`
- Barra: **Tab** abre a gaveta de arquivos abertos (nome + caminho completo, várias abas, "Text Editor"). O título mostra "nota.txt · UTF-8 · Text". **More menus** fica à direita.
- Área de texto com **números de linha**. Aberto pela Home, começa com "Untitled 1".
- Menu, agrupado:
  - **File**: Save As, Save All, Last opened.
  - **Edit**: Redo, Line break.
  - **Search**: **Find/Replace...** (palavras-chave, Case sensitive, Only match words, **Regex matching**, "Specified directory" para buscar em pasta; CLOSE/SEARCH), Jump to Start, Jump to End, **Jump to Line**, Prev location, Next location.
  - **View**: **Document Info** (Encoding, Word count, Character count, Line count), **Change Theme** (Chrome, Tomorrow Night, GitHub, XCode), **Highlight Language** (cerca de 40 linguagens: JSP, Kotlin, Makefile, Markdown, MATLAB, MySQL, Objective-C, Pascal, Perl, PHP, Python, Ruby, ShellScript, Smali, SQL, SVG, Swift, Text...), **Encoding** ("Open again using this encoding": ISO-8859-x, KOI8, macintosh, Shift_JIS, UTF-8/16/32 BE/LE, UTF-7...).
  - **Other**: **Run** (executa script) e **Settings**.
- **Settings** do editor:
  - Editor: Font size (13 sp), Cursor width (2 sp), Use multitouch to change font size, Automatic line breaks, Show line no., Show whitespaces, Automatic indent, Uses spaces instead of tabs, Tab size (4), Auto capitalize first letter, **Custom Symbol List** (barra de símbolos).
  - Highlights and theme: Enable syntax highlighting, Restrict highlighted file size (500 KB).
  - Other: **Auto save**, Remember the last file I opened, Automatically open last file upon editor launch, Screen orientation (Automatic).

---

## 7. Analisador de espaço (File Analyzer / Space Analyzer) — `A12-file-analyzer.png`, `A13-analyzer-0.png`, `A13-analyzer-1.png`, `A14-dup-details.png`, `A15-dup-smart.png`, `A88-space-analyzer.png`
Uma página rolável de cards:
- **Internal Storage Analyze**: tamanhos por tipo (Picture, Document, Audio, APPs, Video, Others).
- **All Files**: pastas maiores (Download 177 MB, EsTest 83 MB...), com "Details".
- **Recently Created Files**.
- **Junk Files**: "Scan for Ad junk and more junk files", botão **Clean Now**.
- **Duplicate Files** (170.95 MB), com **Details**:
  - Grupos "2 items · 122 MB" com cada cópia (caminho, data, tamanho) e cabeçalho "Amount: 0/36 Size: 0/170.95 MB".
  - **Smart select**: SELECT ALL, SELECT NONE e KEEP ONLY (SMART KEEP, NEWEST, OLDEST, LONGEST PATH, SHORTEST PATH).
  - Rodapé: **Move to, Delete, Sort, Refresh**.
- **Large Files** (lista dos maiores arquivos).
- **Redundant Files** ("25 item(s)": .tmp, .log, arquivos e pastas vazios).
- **App Associated Folder** (pastas criadas por cada app).

---

## 8. Compartilhamento e transferência

### 8.1 Compartilhar a partir do ES
- **SHARE** abre a folha do sistema (`62-img-share.png`). O próprio ES aparece como alvo "**Save to ES**".
- **SEND** abre o ES Sender (8.2).

### 8.2 ES Sender — `A55-sender.png`, `A62-sender-receive.png`, `A94-sender-more.png`, `A95-sender-settings.png`, `60-img-send.png`, `60b-send-apple.png`, `60c-send-noes.png`, `60d-send-help.png`, `B04-es-sender.png`
- Tela "Cross-platform transmission" com botões **SEND** e **RECEIVE** e o link "They didn't install ES?".
- **SEND** pelo menu de arquivo abre "Send File": radar animado que lista os aparelhos ES próximos (achou "sdk_gphone64_x86_64"). Rodapé:
  - **connect to Apple equipment**: 3 passos (baixar ES na AppStore, mesma Wi-Fi conecta direto, senão NEXT).
  - **They didn't install ES?**: transferência por hotspot. Pede GPS e permissão de localização (Open / CANCEL / COMPLETED).
  - **Can't find the recipient?**: passos de ajuda.
- O botão SEND da tela inicial do Sender não reagiu no emulador.
- **RECEIVE**: "Choose default save path" (`/storage/emulated/0/esShare`), "Can be changed in Sender Settings", caixa "Ask me every time" e NO/YES.
- ⋮: **SENDER SETTINGS** (Set nickname, Choose save path, **Select Same Wi-Fi Mode**, que transfere pela mesma Wi-Fi em vez de criar hotspot) e **CLEAR ALL HISTORY**.
- **[BLOQUEADO]**: a transferência real exige um segundo aparelho.

### 8.3 Compartilhar PARA o ES (intents) — `B01` … `B16`
| Intent | O que o ES oferece |
|---|---|
| SEND image/jpeg (`B01-share-in-image.png`) | Duas entradas: **ES Sender** e **Save to ES** (Just once / Always) |
| Save to ES (`B02-save-to-es.png`) | Diálogo "Choose path" com árvore de pastas, **CREATE A FOLDER**, CANCEL/**SELECT**. Salva uma cópia (foto.jpg foi para Pasta1) e fecha sem confirmação visível |
| ES Sender (`B04-es-sender.png`) | Abre direto o radar "Send File" |
| SEND APK (`B05-share-in-apk.png`) | ES Sender, Save to ES |
| SEND text/plain com EXTRA_TEXT (`B06-share-in-text.png`) | **ES Media Player, ES Note Editor, ES Sender, Save to ES** |
| Texto > ES Note Editor (`B09-text-to-noteeditor.png`) | Abre um documento novo ("Untitled 2") |
| Texto > Save to ES (`B10-text-save-to-es.png`) | Mostra "Choose path", mas **nenhum arquivo foi criado**: texto puro é ignorado em silêncio |
| SEND video/mp4 (`B07-share-in-video.png`) | ES Sender, Save to ES |
| SEND_MULTIPLE image/* (`B08-share-in-multi.png`) | ES Sender, Save to ES |
| VIEW APK (`B12-view-apk.png`) | Tela "**ES file transfer station**" com o APK (nome, tamanho) e ações **Install, Share, Copy to, Properties** |
| VIEW zip (`B13-view-zip.png`) | "Open with": ES File Explorer (estação de transferência) ou **ES Zip Viewer** |
| VIEW txt (`B14-view-txt.png`) | "Open with": ES File Explorer (estação) ou **ES Note Editor** |
| GET_CONTENT */* (`B15-get-content.png`, `B16-get-content-estest.png`) | Seletor "Choose path": navega por pastas, lista arquivos, **CREATE A FOLDER**, CANCEL. Tocar no arquivo devolve ele ao app |

- "File transfer station" (Display settings): mostra a entrada da estação de transferência do ES quando outro app usa "abrir com".

---

## 9. Ferramentas (tiles da Home / All Tools)

### 9.1 All Tools (Toolbox) — `A61-alltools.png`, `A83-toolbox-more.png`, `40-layout-0.png`, `40-layout-1.png`
- Topo: os atalhos da Home (Cleaner ... View on PC), com o botão **Edit**.
- **File Management**: Cleaner, Recycle Bin, New Files, Compressed, Downloader, **Encrypted**, Note Editor.
- **Remote Connection**: Cloud Drive, Network, **Cast**.
- **File Transfer**: Sender, View on PC.
- **Video Editing**: Video Editing, Video Merging, Video to GIF.
- ⋮: WINDOWS.
- O editor (**Edit**, ou Settings > Layout Management > Layout) tem Cancel/OK e permite arrastar ferramentas para dentro ou fora dos atalhos da Home.

### 9.2 Cleaner — `A50-cleaner.png`, `A51-cleaner-more.png`
- Varredura automática com total no topo ("17 MB · Total Size: 194MB").
- Categorias que expandem, cada uma com tamanho e itens com **Advice: Keep/Clean**: **Recycle** (lixeira), **Residual Junk**, **Obsolete APKs** (APKs já instalados ou não instalados), **Ad Junk** e **Download** (arquivos baixados antigos).
- Botão **CLEAN NOW**. Não foi executado, porque apagaria arquivos fora da pasta de teste. ⋮: WINDOWS.

### 9.3 Cloud Drive — `A52-cloud.png`, `A52b-cloud-more.png`, `A53-cloud-other.png`
- Tela "Access all your files anytime, anywhere": **Log in to Google Drive** (15 GB) e **Log in with other cloud drive**.
- Provedores: Baidu NetDisk, 中国移动云盘, Box, SugarSync, DropBox, OneDrive, Gdrive, S3, Yandex, MediaFire, Nutstore, além de "Add My Cloud Drive".
- ⋮: NEW, REFRESH, VIEW, WINDOWS, HISTORY.
- **[BLOQUEADO, login]**

### 9.4 Compressed (Compression Manager) — `A54-compressed.png`, `A78-compressed-new.png`, `A79-compressed-more.png`
- Lista de todos os .zip/.7z do aparelho (nome, tamanho, data) com botão **unzip** em cada linha.
- **New**: escolhe pasta ou arquivos ("ES Zip Viewer", árvore, CREATE A FOLDER, OK) e segue para o diálogo de compressão.
- ⋮: REFRESH, SORT, WINDOWS.

### 9.5 Recycle Bin — `A58-recycle.png`, `A75-recycle-long.png`, `A76-recycle-more.png`, `A77-recycle-restore.png`
- Lista dos itens apagados e botão **Clear All** no topo.
- Toque longo: **Delete** (definitivo), **Restore**, **Properties**, **Web Search**. O Restore volta o arquivo ao lugar original sem confirmação (testado com nota.txt).
- ⋮: CLEAR ALL, REFRESH, VIEW, WINDOWS, HISTORY.

### 9.6 Hide List — `A86-hidelist.png`, `A87-hidelist-restored.png`
- Lista dos itens ocultados (nome + caminho), com **RESTORE** e **OPEN** em cada um. Topo: **Restore All**. Vazio: "Empty List".
- Pode ter senha própria (Password settings > Hide list protection).

### 9.7 Downloader / Download Manager — `A59-downloader.png`, `A63-dl-more.png`, `A66-dl-new.png`
- Lista de downloads ("Empty Folder" quando vazia).
- ⋮: **NEW**, REFRESH, WINDOWS, HISTORY.
- NEW abre o diálogo "Download" com **Path** (URL), **Name** e **DOWNLOAD NOW**. O teste com URL digitada não chegou a iniciar.

### 9.8 View on PC (servidor FTP) — `A60-viewonpc.png`, `A64-viewonpc-on.png`, `A65-viewonpc-more.png`, `A93-ftpserver-settings-0.png`
- "Network Status" (SSID) e o texto "You can manage your device through your PC after you turn on the service".
- **TURN ON** mostra o endereço `ftp://10.0.2.16:3721/` e o botão **TURN OFF**.
- ⋮: **SETTINGS**, WINDOWS, HISTORY.
- Settings: Close on exit, **Set port** (1025–65534; padrão 3721), **Set root directory** (/sdcard), **Set manage account** (Anonymous ou usuário/senha), **Set charset** (UTF-8).

### 9.9 Network (LAN / FTP / Android TV) — `A57-network.png`, `A68-network-scan.png`, `A69-network-more.png`, `A70-ftp.png`, `A71-net-new.png`, `A72-net-ftp-tab.png`, `A73-new-sftp.png`, `A74-new-lan.png`
- Abas **LAN**, **FTP**, **Android TV**, mais "Search Result" e o botão **SCAN**.
- SCAN mostra "Loading…/Scanning…" com CANCEL/HIDE e encontrou `10.0.2.2` (host SMB do emulador).
- ⋮: **NEW** (ftp, sftp, ftps, webdav, LAN, Android TV), REFRESH, VIEW, WINDOWS, HISTORY.
- **New SFTP Server**: Server, Port (22), Username, Password, **Login by private key**, Encoding (AUTO), Display as. Os diálogos de ftp/ftps/webdav são equivalentes, com porta própria e modo anônimo.
- **New LAN (SMB)**: Domain, Server ("IP Addr. or IP Addr./SharedFolder", ex.: `192.168.1.100/My Documents`), Username, Password, **Anonymous**, Display as e o aviso "Mac Users Notice".
- Conexão real com servidor não foi testada (exige credenciais).

### 9.10 FTP / Android TV / Bluetooth (pela barra lateral) — `A90-sb-ftp.png`, `A91-sb-androidtv.png`, `A92-sb-bluetooth.png`, `A92b-bluetooth-after.png`
- **FTP**: lista de servidores salvos, com **New** e **SCAN**.
- **Android TV**: SCAN para TVs com ES instalado (vazio).
- **Bluetooth**: pede permissão de localização (negada) e depois mostra SCAN e lista vazia. **[BLOQUEADO, emulador sem BT real]**

### 9.11 Cast — `A80-tool-Cast.png`
- "Remote broadcast audio and video from mobile device", "Discover screen device" (WiFi, nome local `sdk_gphone64_x86_64@ES(10.0.2.16)`), **SCAN** e "No Device".

### 9.12 Encrypted — `A80-tool-Encrypted.png`
- Lista dos arquivos criptografados pelo ES, com **New** (criptografar um novo). Vazio no teste.

---

## 10. Configurações

### 10.1 Raiz — `28-settings.png`
- GENERAL SETTINGS, Layout Management, SECURITY SETTINGS, TOOLS SETTINGS, Personal Information Collection List, Access Partner Directory, Support us by rating this app (loja), About.

### 10.2 General Settings — `29-set-general-0.png`
- Display settings, Cleanup settings, Directory settings, Search engine setting, Notification settings, Logger floating widget settings, About Android11+.

### 10.3 Display settings — `30-set-display-0.png`, `30-set-display-1.png`
- **Show the Select button** na barra.
- **Show the Windows button** na barra.
- **Show icon labels on the toolbar**.
- History: **Show folders only in history**.
- File transfer station: **Display file transfer station** em "abrir com" de terceiros.
- Others:
  - **Show new file on homepage**.
  - **Show SD card usage on status bar**.
  - **Show hidden files** (arquivos com ".").
  - **Thumbnails** de imagens e vídeos.
  - **Show icon on folder** (ícone de app nas pastas geradas por apps).
  - **Show SD card size** no histórico.
  - **USB plug-in message**.
  - **Disable News Card**.
  - **Show Clipboard floating button**.
  - **Language settings** (Auto select).

### 10.4 Cleanup settings — `31-set-cleanup-0.png`
- Clean history on exit, Clear Cache on Exit, **Clear cache** (miniaturas etc.), **Clear defaults** (limpa os apps padrão de "abrir com").

### 10.5 Directory settings — `32-set-directory-0.png`
- **Home directory** (/storage/emulated/0), **Bluetooth share path** (/sdcard/), **Download path** (/storage/emulated/0/Download).

### 10.6 Search engine setting — `33-set-search-0.png`
- Search engine (Auto select), Show Search engine on Homepage.

### 10.7 Notification settings — `34-set-notif-0.png`
- Close notification when the task is finished, Notify after installing apps, Enable logger notification (avisa quando um arquivo novo é criado), New files format, Photography App new file.

### 10.8 Logger floating widget — `35-set-logger-0.png`
- Enable logger floating widget, New files format, New file source app settings.

### 10.9 About Android11+ — `36-set-android11-0.png`
- **Use iAdb** (acessa `/Android/data`) e **Install iAdb**. Não foi instalado.

### 10.10 Layout Management — `37-set-layout-0.png`, `40-layout-*.png`, `41-sidebar-mgmt-0.png`, `42-toolbar-mgmt-0.png`
- **Layout**: editor do Toolbox (9.1).
- **Sidebar Management**: caixas para Premium, Auto backup, Favorite, Local, Library, Network, Tools, System hidden files ("desmarcar só oculta a entrada") e **Save**.
- **Toolbar layout management**: "Select toolbar layout", com **Single toolbar** / **Double toolbar** e OK.

### 10.11 Security Settings — `38-set-security-0.png`, `43-password-0.png`, `44-backup-set-0.png`
- **Password settings**: App protection (senha para abrir o ES), network protection (senha para recursos de rede), Hide list protection, Change password.
- **Backup settings**: Backup (das configurações), Restore, **Enable remote synchronize** (envia o arquivo remoto quando ele é editado localmente por outro app).

### 10.12 Tools Settings — `39-set-tools-0.png`, `45-set-app-0.png` … `49-set-gesture-0.png`
- **APP**: Backup before uninstall, App backup directory (`/sdcard/backups/apps/`), Clean associated folders after uninstallation. A seção ROOT ENHANCEMENT (Backup data, "(un)install apk automatically") é **[BLOQUEADO, root]**.
- **Download Manager**: Disable ES Downloader, Enable multi-thread copy and download.
- **Window settings**: Set the default windows (abertas em cada início).
- **Recycle Bin**: Enable Recycle Bin Function.
- **Gesture settings**: a mesma tela de 2.4.

### 10.13 Outras
- **Personal Information Collection List** (`50-set-pi-list-0.png`) e **Access Partner Directory** (`51-set-partner-0.png`): páginas web em chinês com a lista de dados coletados e os SDKs de anúncios (Baidu, Pangle/穿山甲, 广点通...).
- **About** (`52-set-about-0.png`): versão V4.4.3.9, Update settings, Help, User agreement, Privacy Policy, User Experience Program, Personalization options, Contact us (QQ群), Feedback e número ICP.

---

## 11. O que ficou bloqueado ou não verificável
- Login ES, Premium, Google Drive, outras nuvens e BACKUP TO PCS (login do Google). Também "Send password to my email" do Encrypt.
- Auto backup real (exige conta de nuvem).
- Chromecast, Remote Play/Play To, Cast, Android TV, Bluetooth e o envio real pelo Sender (sem segundo aparelho).
- ROOT ENHANCEMENT, iAdb (instalaria um app) e temas para baixar (plugins).
- INSTALL de APK, Uninstall e Backup de app (não executados de propósito). CLEAN NOW do Cleaner (apagaria arquivos fora da pasta de teste).
- Áudio real (MP3 de teste sintético). Download pelo Downloader não iniciou. Botão SEND da tela inicial do Sender não reagiu no emulador.

## 12. Destaques para paridade com o Nexa (resumo)
- **Janelas/abas múltiplas**, com gerenciador (New/Default/Clear All) e janelas padrão de inicialização.
- **Seleção por intervalo** ("Select Interval") e **Batch Rename** com tokens (número com zeros, nome original, extensão).
- **Checksum MD5/SHA-1**, **Copy fullpath**, "Used" (tamanho em disco) e **Directory Analyze** nas propriedades.
- **Encrypt/Decrypt** com opção de criptografar o nome; **Hide List** com senha; **Associate app** (ícone do app na pasta).
- **Duplicates com Smart select** (manter mais novo, mais antigo, caminho mais longo ou mais curto); cards Redundant Files e App Associated Folder.
- **Note Editor** completo: abas, regex, busca em pasta, ~40 realces, temas, troca de encoding, Run, barra de símbolos.
- **Player de vídeo** com legenda externa, faixa de áudio, aspecto e reprodução contínua; **editor de vídeo** (Trim/Crop/Música/Legenda/Velocidade/Remover trecho/Imagem/Fundo/Girar), **Merge** e **Video→GIF**.
- **Save to ES** como alvo de compartilhamento (com seletor de pasta), **file transfer station** para VIEW de APK, e o ES como seletor no **GET_CONTENT**.
- **Servidor FTP** (porta, raiz, conta, charset), cliente SMB/FTP/SFTP (com chave privada)/FTPS/WebDAV e varredura de LAN.
- **Filtro** por tamanho, data e tipo nas bibliotecas; **Downloader** por URL; **gestos** desenhados com ações.
