# Inventário de funcionalidades: ES File Explorer 4.4.3.9

Fonte: engenharia reversa do APK `ES File Explorer_4.4.3.9.apk` (pacote `com.estrongs.android.pop`, compileSdk 34) com apktool 3.0.3 (`d -s`) e jadx 1.5.7 (sem `--deobf`). Data: 2026-12-12.
Saídas brutas: `%TEMP%\claude\...\scratchpad\es-re\` (`apktool\`, `jadx\sources\`, `manifest_summary.txt`, `prefs.txt`).

**Legenda de evidência**
- **[código]**: confirmado em código decompilado (classe/método citado).
- **[manifesto]**: declarado no AndroidManifest.
- **[res]**: só existe em recursos (strings/layout/xml). A implementação pode ter sido removida ou ficar atrás de servidor/premium.

**Observação sobre nomes:** quase toda a lógica está ofuscada no pacote `es.*` (ex.: `es.o91`). Os nomes legíveis ficam em `com.estrongs.*`. Nos caminhos abaixo, `~` = `com.estrongs.android.pop`.

**Esquemas de caminho virtuais** (o ES trata tudo como "sistema de arquivos"; ver `es.je4`) [código]:
`file://`, `smb://`, `ftp://`, `ftps://`, `ftpes://`, `sftp://`, `webdav://`, `webdavs://`, `bt://`, `net://` (nuvem), `pcs://` (nuvem própria ES/Baidu), `pcsres://`, `SP://` (fotos de redes sociais), `usb://`, `adb://` (Android TV), `flashair://`, `dlna_device://`, `mynetwork://`, `scannedserver://`, `remote://`, `music://`, `pic://`, `picture://`, `gallery://`, `video://`, `book://`, `apk://`, `app://` (gerenciador de apps; `app://backuped`, `app://update`), `appfolder://`, `archive://`, `encrypt://`, `recycle://`, `download://`, `favorite://`, `search://`, `finder://`, `log://` (Logger/novos arquivos), `filesend://` (histórico do Sender), `analysis://`, `clean://`, `function://`, `cmpn://`, `du://`, `externalstorage://`, `content://`, `http(s)://`, `#home_page#`.

---

## 1. Manifesto: componentes expostos e intent-filters

132 activities, 15 services, 7 receivers e 6 providers no total. Abaixo estão todos os componentes que têm intent-filter ou `exported=true` [manifesto]. Quando o código diz o que o componente faz, a linha está marcada [código].

### 1.1 Receber compartilhamento (ACTION_SEND / SEND_MULTIPLE)

| Componente | Ações / MIME | O que o ES faz |
|---|---|---|
| `~.app.SaveToESActivity` (extends `FileChooserActivity`) | `SEND`, `SEND_MULTIPLE` com `*/*`; também `VIEW` sem dados | **"Salvar no ES"** [código]. Lê `EXTRA_STREAM` (um URI ou lista). Para `content://`, resolve via `wd0.y(ContentResolver, uri)`; para `file://`, usa o caminho. Abre o seletor de **pasta de destino**, que aceita qualquer FS do ES: local, LAN, FTP e nuvem (`lk1.B(path)`). Depois executa uma **tarefa de cópia** (`y41`) com diálogo de progresso ("Copy files to ..."). Não trata `EXTRA_TEXT`: se não houver stream, mostra `operation_not_supported_message`. Também aceita o extra interno `files_selected`. |
| `~.app.filetransfer.FileTransferSendActivity` | `SEND`, `SEND_MULTIPLE` com `*/*` | **"ES Sender"** [código]. Recebe os arquivos (`EXTRA_STREAM`) e entra direto na tela de busca de destinatários (`file_transfer_search_page`) para enviar por Wi-Fi/hotspot (ver 4.4). |
| `~.app.editor.PopNoteEditor` | `SEND` com `text/*` | Abre o texto compartilhado no editor de notas [manifesto]. |
| `~.app.videoplayer.M3PlayerActivity` (exported) | `SEND` com `text/plain` | Recebe uma URL em texto e a reproduz como stream de vídeo [manifesto]. |

Componentes internos de compartilhamento, sem filtro externo [código]:
- `LocalFileSharingActivity`: "Send by LAN". Escaneia dispositivos ES na LAN (`es_net_target_scanning`) e envia os arquivos ou faz "Play to".
- `ESFileSharingActivity`: "Send by LAN" a partir de `SEND`/`SEND_MULTIPLE` interno, usando o provider `com.estrongs.files`.

### 1.2 Abrir arquivos (ACTION_VIEW)

| Componente | Tipos aceitos |
|---|---|
| `~.view.FileExplorerActivity` | `VIEW` + `com.estrongs...ACTION_VIEW_FOLDER` com `resource/folder`; `org.openintents.action.VIEW_DIRECTORY` com `file:`; `com.estrongs.android.SHOW_DISK_USAGE` |
| `~.app.compress.CompressionActivity` | `VIEW` com `application/zip`, `zipx`, `x-zip`, `x-rar-compressed`, `rar`, `x-gzip`, `x-7z-compressed`, `x-tar`, `x-bzip2`, `vnd.ms-cab-compressed` (abre o visualizador de arquivos compactados) |
| `~.app.AudioPlayerProxyActivity` | `VIEW` em `file`/`content` com `audio/mpeg`, `x-wav`, `mid`, `amr`, `ogg`, `x-mpegurl`; em `http`/`https`/`ftp`/`sftp` com `audio/mpeg`, `x-wav`, `amr`, `ogg` (streaming) |
| `~.app.videoplayer.M3PlayerActivity` (exported) | `VIEW` + `BROWSABLE` com `video/*`, `application/vnd.apple.mpegurl`, `application/x-mpegurl` em `content`/`file`/`http`/`https`; `http(s)` com pathPattern `.3gp` |
| `~.app.editor.PopNoteEditor` | `VIEW`/`EDIT` + `BROWSABLE` em `file`/`content` com `text/*`, `application/x-*`, `application/xml`, `postscript`, `plain`, `x-tcl`, `x-javascript`, `inf`, `octet-stream`; também `SEARCH` e `com.googlecode.android_scripting.action.EDIT_SCRIPT` (SL4A) |
| `~.app.PopRemoteImageBrowser` | `VIEW` com `image/*` |
| `~.app.videoeditor.VideoEditProxyActivity` | `VIEW` com `video/mp4` (abre o editor de vídeo) |
| `~.app.transferstation.FileTransferStationActivity` (exported) | `VIEW` com `*/*`. **"ES file transfer station"** [código]: cartão com miniatura, nome e tamanho, e ações **Abrir / Compartilhar / Copiar (salvar) / Propriedades**. Pode ser desligado com a pref `open_file_transfer_station`. |
| `~.app.BrowserDownloaderActivity` (**exported=false**) | `VIEW` em `http`/`https`/`ftp`/`sftp` com `image/*`, `video/*`, `audio/*`, `text/plain`. pathPatterns: apk, mp3, ape, mp4, avi, 3gp, 3gpp, amr, asf, chm, doc(x), mpg, oga, ogg, ogv, pps, ppt(x), ppx, rm, rmvb, txt, wav, wma, wmv, xls(x), zip. Hosts `dwz.cn` e `www.estrongs.com/esshare`. É o interceptador de downloads; como `exported=false`, fica inacessível de fora nesta build. |
| `~.app.LocalFileSharingActivity` | `VIEW` sem dados |
| `com.dropbox.core.android.AuthActivity` | esquema `db-7ydzyghbedham3v` (callback OAuth do Dropbox) |

### 1.3 ES como seletor de arquivos

- `~.app.ESContentChooserActivity` (extends `FileChooserActivity`): `GET_CONTENT` + `OPENABLE` com `*/*` [código]. A seleção pode ser devolvida de dois modos, escolhidos no array `pick_and_return_file_entries`: "Normal Android Way (MMS, Gmail…)", que devolve `content://` via `FileContentProvider` (`com.estrongs.files`), ou "File Way", que devolve `file://` [código].
- `~.app.FileChooserActivity`: `com.estrongs.action.PICK_FILE`, `PLUGIN_PICK_FILE`, `PICK_DIRECTORY` e `PLUGIN_PICK_DIRECTORY`, com ou sem `scheme=file`. Também `CREATE_SHORTCUT` (atalho de pasta ou arquivo no launcher antigo) [manifesto].
- `~.app.ESRingtoneChooserActivity`: `RINGTONE_PICKER` (escolher toque a partir de arquivo) [código].
- `~.app.ESWallPaperChooserActivity`: `SET_WALLPAPER` [código].
- `~.app.FileSaveToActivity`: `com.estrongs.action.SAVE_TO_FILE` (diálogo de nome e destino; trata conflito de nome) [código].
- `~.app.OpenRecommActivityAlias`: `com.estrongs.android.pop.action.OPEN_CHOOSER` (chooser "Abrir com" próprio do ES).

### 1.4 Atalhos, entradas e receivers

- Launcher: `~.app.openscreenad.NewSplashActivity` com `MAIN` + `LAUNCHER` + **`LEANBACK_LAUNCHER`** (roda em Android TV).
- `~.app.TransitActivity`: `com.estrongs.android.SHOW_DISK_USAGE`, `SHOW_APP_MGR`, `SHOW_SDCARD`, `SHOW_MUSIC_PLAYER` (destinos de atalhos).
- Atalhos fixados via `ShortcutManagerCompat`/`requestPinShortcut` (`es.sf5`, `es.hx1`) [código]: "Add to desktop" para arquivo, pasta, app e janela; `ESFtpShortcut` cria o atalho "ESFTP".
- **Widgets: nenhum.** Não há receiver `APPWIDGET_UPDATE` nem `appwidget-provider`. **DocumentsProvider/SAF: nenhum.** **Sem `android.app.shortcuts` estáticos.** [manifesto]
- `~.app.AdbControllerActivity`: ação `com.estrongs.android.pop.app.AdbControllerActivity`.
- `~.app.UsbMonitorActivity`: `USB_DEVICE_ATTACHED`/`DETACHED` (filtro `@xml/device_filter`). Abre o pendrive OTG.
- `~.app.premium.newui.ChinaMemberActivity`: `com.estrongs.action.EDITOR_GO_VIP_PAGE` (premium).
- Receivers:
  - `AudioPlayerService$MediaButtonReceiver` (`MEDIA_BUTTON`).
  - `~.EnableOEMConfig` (`MEDIA_MOUNTED`/`UNMOUNTED`/`BAD_REMOVAL`).
  - `~.app.InstallMonitorReceiver` (`PACKAGE_ADDED`/`REMOVED`, `scheme=package`): análise do app instalado e limpeza de resíduos.
  - `~.app.StartServiceReceiver` (`USER_PRESENT`, `com.estrongs.action.PERFNOTIFY`, `MEDIA_MOUNTED`).
  - `AnalysisNotificationDeletedReceiver` (exported).
  - `androidx.profileinstaller.ProfileInstallReceiver`.
- Serviços:
  - `~.bt.OBEXFtpServerService` (`START_OBEX_FTP_SERVER`).
  - `com.estrongs.fs.impl.local.AutoAuthService`: **AccessibilityService** exported, `@xml/auto_auth_service_config`. Clica sozinho na concessão SAF de `/Android/data`.
  - `com.estrongs.dlna.core.DlnaUpnpService`, `com.estrongs.android.ftp.ESFtpService`, `ESTaskService`, `FileScannerService`, `FileMonitorService`, `PerformanceAccelerateService`, `AnalysisInstallAppService`, `SaveDataService`, mais os jobs `ESMediaContentJob`/`ESMediaStoreContentJob`.
- Providers:
  - `~.app.FileContentProvider` (`com.estrongs.files`, não exportado, grantUriPermissions).
  - `androidx.core.content.FileProvider` (`com.estrongs.android.pop.fileprovider`).
  - `com.iadb.IadbProvider` (`...iadb`, **exported**, permissão `INTERACT_ACROSS_USERS_FULL`).
  - Os outros são de SDKs.
- Exportados de terceiros: `WXEntryActivity`/`WXPayEntryActivity` (WeChat), `RevocationBoundService` (Google Sign-In), `SinglePicturePreviewActivity`/`PlayerActivity` (módulo de vídeo `com.esfile.screen.recorder`).

---

## 2. Operações de arquivo

### 2.1 Menu de seleção / "Mais" (long-press)

O menu é montado em **`es.o91`**. O construtor registra 52 itens (`y61`) num mapa por chave. O método `q()` define listas de chaves por contexto, e `u(w61)` escolhe a lista conforme a pasta atual. Cada item só aparece se o predicado `y61.c(w61)` for verdadeiro. O contexto `es.w61` calcula flags a partir do caminho e da seleção [código].

**Tipos detectados na seleção** (`w61.a()`, via `es.t16`):
- X = todos APK;
- Y = todos compactados;
- Z = áudio;
- a0 = imagem;
- b0 = vídeo;
- c0 = criptografado (`.eslock`);
- e0 = contém pasta;
- U = quantidade selecionada;
- `folder_sticky` e `read_only_local_dir` vêm de extras do item.

Na tabela, "local" quer dizer pasta comum do aparelho (`B0==0`). "Remoto" quer dizer SMB, FTP, SFTP, WebDAV, Bluetooth, nuvem, USB ou ADB, desde que não seja a raiz do servidor (`d`).

| Chave / rótulo | Quando aparece (resumo do predicado) |
|---|---|
| `copy` Copiar | local, arquivo compactado, log, home, finder, criptografados, nuvem PCS, raiz appfolder, filesend, remoto, backups de apps, apk/música/vídeo/documentos |
| `copy_to` Copiar para | os mesmos, mais galeria de imagens |
| `cut` Recortar | local, compactados, log, home, finder, appfolder, criptografados, PCS, remoto, categorias de biblioteca |
| `move_to` Mover para | os mesmos, mais galeria |
| `delete` Excluir | quase todos os contextos, incluindo lixeira, downloads, galeria e favoritos. Bloqueado em pasta só-leitura em Android 13+ (`T`) e na raiz do FlashAir |
| `rename` Renomear | local, compactados, remoto, categorias; galeria só com 1 item. Seleção múltipla abre o **renomear em lote** (ver 2.3). Removido na raiz do servidor e no FlashAir |
| `share` Compartilhar | local, arquivo compactado, finder, criptografados; PCS com 1 item; remoto com 1 item não-pasta; galeria. Nunca no FlashAir. Usa `SEND`/`SEND_MULTIPLE` do sistema, com limite (`share_too_many_files`), ou "Share by cloud" (link da nuvem). Pastas são resolvidas via `lx0.G` (`es.gm1.X/Z`) |
| `compression` Compactar | local, arquivo compactado, finder, criptografados (oculto se a flag remota `g74.t` estiver ativa) |
| `encrypt` Criptografar | local, compactados, finder, criptografados, sem arquivo já criptografado na seleção |
| `decrypt` Descriptografar | mesmos contextos, só se a seleção tem `.eslock` (c0) ou é pasta |
| `shortcut` Adicionar à área de trabalho | 1 item local, finder, appfolder, criptografados; 1 servidor; 1 apk; categorias |
| `add_to_server_list` | 1 item, raiz de servidor de rede |
| `add_to_favorite` Adicionar aos favoritos (bookmark) | 1 item em quase todos os contextos |
| `property` Propriedades | praticamente sempre |
| `file_transfer` Enviar (ES Sender) | local, arquivo compactado, log, home, finder, appfolder, criptografados, remoto (1 item), apk, música, vídeo, documentos, galeria, gerenciador de apps; flag `g74.t0` |
| `play_to` Reproduzir em (DLNA) | 1 arquivo de áudio ou vídeo em pasta local, compactada, log, home ou finder; categorias música e vídeo |
| `remote_play_to` Remote Play (TV com ES) | igual a `play_to`, se não houver sessão ativa (`h51`) |
| `chromecast_play` Chromecast | se `ChromeCastManager.isSupport()`; pasta ou áudio, imagem, ou categoria música |
| `open_as` Abrir como | 1 arquivo não-pasta em local, compactados, PCS ou remoto; 1 apk/backup; categorias; galeria |
| `play` Reproduzir / `playing` Adicionar à fila | seleção com áudio ou pastas; categoria música |
| `extract_to` Extrair para / `open` Abrir | 1 APK ou arquivo compactado em local, compactados, log, home, finder, appfolder; apk/backup |
| `install` Instalar | seleção só de APK (local ou remota), categoria apk ou backups |
| `hide` Ocultar (Hide list) | local, compactados, finder, criptografados, remoto |
| `edit_server` Editar servidor | raiz de servidor (smb, ftp, bt, webdav, sftp, usb, adb, net, pcs…) |
| `stop_share` Parar compartilhamento | arquivo compartilhado por link da nuvem (`rp1.I`) |
| `pcs_backup` / `save_res_to_my_pcs` | backup para a nuvem PCS (local, remoto, categorias) |
| `associate_app` Associar app | 1 pasta local em que `AppFolderInfoManager` reconhece o app dono (mostra o ícone do app na pasta) |
| `sticky` / `cancel_sticky` Fixar no topo | 1 pasta na raiz do armazenamento (`r`) |
| `auto_backup` Auto backup | pastas locais: adiciona a pasta ao auto-backup na nuvem |
| `video_edit` Editar vídeo | 1 `.mp4` na categoria vídeo (flag `g74.f8796a`) |
| `web_search` Pesquisa web | busca na web pelo nome do arquivo |
| `set_background` Definir plano de fundo | imagem |
| `open_file` | 1 item suportado dentro de arquivo compactado (`CompressGridViewWrapper.L3`) |
| Gerenciador de apps: `app_uninstall`, `app_backup`, `app_property`, `app_share`, `app_shortcut`, `app_check_update`, `app_auto_check_update`, `app_update`, `adb_app_install_to` | aba `app://` (ver 5.2) |
| Downloads: `download_open_folder`, `download_delete`, `download_do_again`, `download_property` | `download://` |
| Arquivo compactado: `compression_extract` | dentro de `archive://` |
| Lixeira: `delete`, `restore`, `property` | `recycle://` |
| Android TV (adb): `adb_app_launch`, `adb_app_uninstall`, `adb_app_install_to` | `adb://` |
| Sender: `file_send_open_folder`, `file_send_delete_record` | histórico `filesend://` |
| Favoritos: `delete`, `favorite_edit`, `property` | lista de favoritos |
| Galeria e redes sociais: `image_jump_to`, `image_comment`, `image_edit`, `image_download`, `image_exit_account` | `gallery://`, `SP://` |

### 2.2 Barra/menu principal sem seleção (`es.qu`) [código]

Chaves:
- navegação e arquivos: `new`, `search`, `refresh`, `view`, `sort`, `select`, `windows`, `new_window`, `history`, `disk_analysis`, `quick_finder`, `view_pic_or_video`, `player`, `charset`, `extract`, `analyse`, `bt_discoverable`, `share`;
- lixeira e limpeza: `clear_recycle`, `clean_ram`;
- nuvem PCS: `pcs_login`, `pcs_register`, `pcs_directly`, `pcs_logout`, `pcs_set_path`, `pcs_chg_account`, `pcs_verify_account`, `pcs_change_password`, `remote_settings`;
- navegador web interno: `back`, `forward`, `lock_page`, `unlock_page`, `open_in_browser`, `add_fav`, `add_to_desk`, `zoom_in`, `zoom_out`;
- outros: `adb_install`, `message_box`, `log_clear`, `log_float_setting`, `log_notificationbar_setting`, `transfer_setting`, `transfer_clear`, `add_favorite`.

Conjuntos por contexto:
- local: novo, busca, atualizar, exibir, janelas, análise, filtro, histórico;
- arquivo compactado: charset, extrair, atualizar, ordenar;
- lixeira: esvaziar lixeira;
- Bluetooth: tornar visível;
- Logger: limpar e configurações de notificação e flutuante;
- web: zoom, voltar/avançar, favoritar, abrir no navegador, atalho.

O diálogo **"Novo"** oferece Pasta e Arquivo. Quando a condição `zO2` vale, também oferece **Word, Excel e PowerPoint**, que criam documento Office em branco [código].

### 2.3 Propriedades, lote, ordenação, exibição

- **Propriedades** (`com.estrongs.android.ui.dialog.e0`) [código]: tamanho em bytes, quantidade de itens (pastas, arquivos e imagens), caminho com cópia para o clipboard, datas criado/modificado/acessado, legível/gravável/oculto, resolução de imagem e espaço livre. **Checksum MD5 e SHA-1** (`es.ti1`): calcula, copia ou salva em arquivo. Com root: permissões rwx, dono e grupo (`permission_dialog_*`, `owner_dialog_title`, chmod via `permission_chg_ok`). Propriedades de APK têm views próprias (`~.app.property.PropertyApk*View`).
- **Renomear em lote** [res + código `v41`]: novo nome, número inicial, manter o nome original e trocar a extensão (`batch_*`).
- **Seleção** [res]: selecionar tudo, nenhum, inverter, "Select Interval" (intervalo entre dois itens) e checkbox triplo.
- **Ordenação** [res]: Nome, Tipo, Tamanho, Modificado, crescente ou decrescente (`sort_by_*`). A análise de disco ordena por Nome, Tipo ou Tamanho.
- **Exibição** [res, `view_item_names`]: ícone grande/médio/pequeno, lista grande/média/pequena, detalhe grande/médio/pequeno. Pref `use_xlarge_layout`. Miniaturas de imagem e vídeo (`thumbnail`). Arquivos ocultos (`hidden_file`). Barra de rolagem rápida (`scroll_thumb`, `VerticalRecyclerViewFastScroller`). Ícone do app sobre a pasta (`show_associate_app`).
- **Fixar pasta no topo** (sticky) [código].

### 2.4 Busca

- Busca normal por palavra-chave na pasta atual, com subpastas (`search_include_sub_directories`); resultados em `search://` [código `ESSearchActivity`, `es.w65`].
- **Avançada** [código `es.w65` + arrays]:
  - data: Todos, Hoje, Ontem, Esta semana, Este mês, Este ano, >1 ano, ou entrada em dias/semanas;
  - tamanho: Todos, 0–100KB, 100KB–1MB, 1–16MB, 16–128MB, >128MB, ou entrada livre.
- Busca por categoria: App, Documento, Música (por álbum e por artista), Imagem, Vídeo [res].
- Busca na web com o motor configurável (`search_engine_default`: auto, Baidu, Google, Yahoo, Yandex, Naver, Amazon, MySearch) [res + pref].
- **Filtro "Finder"** (`finder://`, `~.app.finder.*`) [código]:
  - tipo;
  - tamanho;
  - data: hoje, 3 dias, 7 dias, 1 mês, 6 meses;
  - "App Created" (filtra por app de origem);
  - "Show library files only", "Exclude system files", "Include hidden files".

### 2.5 Favoritos, janelas, histórico, clipboard

- **Bookmarks/Favoritos** (`favorite://`, `FavoriteGridViewWrapper`, `HomeFavoriteAdapter`) com edição de nome [código].
- **Janelas/abas** (`MultiWindowActivity`, `PopMultiWindowGrid`) [código]:
  - até **12 janelas** (`toast_max_window_count`);
  - "Open in new window", "Close Others", bloquear e desbloquear janela;
  - **janelas padrão na abertura** (`DefaultWindowSetting`): Home, Dispositivo, SD, Imagens, Música, Filmes, Documentos, Download, LAN, Nuvem, PCS, FTP, Bluetooth, Apps, Remoto, Gerenciador de downloads, Minha rede, Lixeira.
- **Histórico** de pastas, com opção "só pastas" (`history_dir_only`) [res + pref].
- **Clipboard**: local virtual "Clipboard", botão flutuante quando há conteúdo (`show_clipboard_message`), "Paste All" e "Do not show Clipboard when copying" [res].

### 2.6 Hide list, lixeira, criptografia

- **Hide list** (`HideListActivity`) [código]: ocultar arquivos e pastas dentro do ES; restaurar um ou todos; limpar; proteger com senha (`hided_dirfiles_passwd_enable`).
- **Lixeira** (`recycle://`, pasta `/.estrongs/recycle`) [código `je4.c3`, `gm1`]:
  - excluir pergunta "Move to Recycle Bin";
  - não suportada em armazenamento externo/desconhecido nem dentro de `.estrongs`;
  - na lixeira: restaurar, excluir definitivo, propriedades, esvaziar (`clear_recycle`);
  - pref `enable_recycle`.
- **Criptografia** [código `l51`/`c51`, layout `encrypt_password_prompt_dialog`]:
  - extensão **`.eslock`**;
  - senha com confirmação e "mostrar senha";
  - **"Encrypt file name"**;
  - opção de enviar a senha para o e-mail da conta ES;
  - "Encryption Library" (`encrypt://`, `EncryptGridViewWrapper`);
  - um `.eslock` remoto precisa ser copiado para o SD antes de descriptografar.

### 2.7 Compressão e extração

- Motor nativo **7-Zip** (`libszbinding.so`, `com.github.szbinding`, `com.estrongs.io.archive.sevenzip`); AES-zip (`aeszip`), RAR (`rar`), compressores simples (`compressor`) [código].
- **Formatos de leitura e extração** (`ListArchiveFormat`): zip, zip.001 (multivolume), 7z, 7z.001, rar, part1.rar, tar, gz/gzip, bz2/bzip2, xz, lz4, zst, tar.gz, tar.bz2, tar.xz, tar.lz4, tar.zst. O manifesto também aceita zipx e cab.
- **Formatos de criação** (`CreateArchiveFormat`): zip, 7z, tar, gz, bz2, xz, lz4, zst, tar.gz, tar.bz2, tar.xz, tar.lz4, tar.zst [código].
- **Diálogo de compactar** (`archive_dialog.xml`): nome, tipo (spinner), nível de compressão e senha com "mostrar senha" [res]. O array `zip_levels` (Store/Fast/Standard/Best) existe, mas não é referenciado.
- **Extração**: "Extract To" com caminho atual ou escolhido; extrair selecionados; abrir item interno sem extrair (`open_file`); charset do nome (`charset`); cancelar compressão ou descompressão; "Compression Manager" [res + código].

### 2.8 "Abrir com" e "Abrir como"

- **`AppRunner`** (`~.view.utils.AppRunner`) [código]:
  - resolve MIME por extensão;
  - `.eslock` → descriptografar;
  - APK → instalador ou ver conteúdo;
  - compactados → visualizador interno;
  - áudio → `PopAudioPlayer`; vídeo → M3; texto → `PopNoteEditor`.
- **Arquivos remotos** [código]: abrir via servidor HTTP local (`wait_open_remotely`, `start_httpserver_fail`) ou cópia temporária. Com root, SMB pode ser **montado via `mount -t cifs`** em `/.smbmount`.
- **Chooser próprio** `OpenRecommActivity` [código]: "Open with", com "Always" ou "This Time Only". Guarda o app padrão por extensão e limpa os padrões com `clean_prefer`. Recomenda instalar o WPS para documentos (`recommend_wps`).
- **"Abrir como"** [código]: Texto, Áudio, Vídeo, Imagem ou Outro (`*/*`).
- **Tipos de documento** reconhecidos na biblioteca são configuráveis (`DocumentExtModifyList`, pref `document_ext_list`) [código].

---

## 3. Mídia

### 3.1 Visualizador de imagens (`~.app.imageviewer.ViewImage21`, `ESGallery`) [código]

- Pager com miniaturas.
- **Slideshow** com intervalo de 1, 3, 5, 10 ou 15 s (`image_slide_interval`).
- **Girar à direita** (`turn_right`).
- **Definir como** (`ATTACH_DATA`) e **Papel de parede**, com recorte (`CropImage`, `Wallpaper`, uCrop).
- Compartilhar, excluir, **Propriedades/Detalhes** (EXIF: data da foto, fabricante, modelo, resolução, tamanho; `image_details.xml`).
- **Chromecast** (enviar ou tocar local).
- Pesquisa web pela imagem.
- `PopRemoteImageBrowser` abre imagens remotas.
- Galeria por álbuns (`gallery://local/buckets/`) [código].
- "Editar" imagem só existe como chave `image_edit` no contexto de galeria/rede social; **não há editor de imagem completo** [código, ausência].

### 3.2 Player de música (`PopAudioPlayer`, `AudioPlayerService`) [código]

- Play/pause, próxima, anterior, barra de progresso, capa do álbum, mini-player inferior (`bottom_music_player_view`).
- **Playlists**: criar, salvar, renomear, excluir, adicionar ou remover músicas, "Add to playing". Pref para mostrar só áudios >500KB.
- Definir como **toque, alarme ou notificação**.
- Busca por álbum ou artista.
- Notificação com 4 ações (`audio_notification_ics`) e botões de mídia (`MediaButtonReceiver`).
- Chromecast e backup na nuvem.
- **Sem equalizador:** não há `Equalizer`/`BassBoost` no código.

### 3.3 Player de vídeo "M3" (`~.app.videoplayer.*`, ExoPlayer + `libffmpegJNI`) [código]

- Proporção: Original, Fill, 16:9, 4:3.
- **Faixa de áudio**.
- **Legendas**: faixas embutidas, importação externa e preferências.
- **Velocidade**.
- Playlist e lista de vídeos da pasta; anterior/próximo; "Continuous Play".
- **Retomar da última posição** (`m3_more_history`).
- Info de mídia: codec, bitrate, fps, resolução, canais, sample rate, idioma.
- Gestos: brilho e volume no deslize vertical, seek no horizontal, **toque duplo para avançar/voltar** estilo YouTube (`M3YouTubeOverlay`), **long-press para acelerar** (`M3LongPressPlayerView`), **trava da tela**.
- **LoudnessEnhancer** (reforço de volume).
- Chromecast (`M3CastHandler`).
- Streaming http/https, m3u8 e rtmp (`librtmp-jni`).
- Players antigos ainda presentes: `StreamingMediaPlayer` e `pop_video_player`.

### 3.4 Editor de vídeo (`com.esfile.screen.recorder.*`) [manifesto + código]

Cortar (trim), girar, recortar (crop), intro/outro, imagem de fundo, música de fundo, legenda, sobrepor imagem, velocidade, **mesclar vídeos**, **mesclar vídeo + imagens**, **vídeo para GIF** e pré-visualização. A entrada é `VideoEditProxyActivity` (VIEW `video/mp4`) e a chave de menu `video_edit`.

### 3.5 Editor de texto (`com.jecelyin.*`, recursos `je_*`, `PopNoteEditor`) [código]

- Comandos (`Command` enum): salvar, salvar como, abrir, desfazer, refazer, recortar, copiar, colar, selecionar tudo, duplicar linha ou seleção, converter quebras de linha (\n ou \r\n), ir para linha, início/fim, localizar, voltar/avançar posição, info do documento (linhas, palavras, caracteres, encoding), modo somente-leitura, realce de sintaxe (escolher linguagem), modo, inserir texto/cor, reabrir com encoding, tela cheia.
- Localizar e substituir com regex, case sensitive, palavra inteira, busca recursiva em pasta (`ExtGrep`) e logs de busca/substituição.
- Maiúsculas/minúsculas.
- Abas (vários arquivos), "Save All", arquivos recentes.
- Preview no navegador.
- Rodar script via SL4A (background ou terminal).
- Tema noturno.
- Prefs em 6.3.

### 3.6 PDF e documentos Office

- **Sem leitor de PDF interno.** Não há `PdfRenderer` nem lib PDF; o PDF abre em app externo [código, ausência].
- Documentos Office: integração e recomendação do WPS (`cn.wps.moffice`, `recommend_wps`) e criação de Word/Excel/PowerPoint vazios no menu "Novo" [código].

---

## 4. Rede, nuvem e transferência

### 4.1 Protocolos remotos [código]

- **SMB**: SMB1 com jcifs, SMB2/3 com smbj (`com.hierynomus.*`). Inclui domínio e varredura da LAN (`lan_scan_*`, `scannedserver://`, "Advanced LAN", `menu_advanced_lan`). SMB2 aparece como desbloqueável por anúncio (`scene_unlock_smb2_card`).
- **FTP, FTPS (implícito/explícito), FTPES**: modo ativo/passivo e encoding com ~25 codepages (`ftp_codepage_entries`).
- **SFTP** (jsch).
- **WebDAV/WebDAVs**.
- **Bluetooth OBEX** (`bt://`, `OBEXFtpServerService`, `com.estrongs.bluetooth.parser`): navegar, enviar e "tornar visível". Renomear não é suportado pelo protocolo.
- **USB OTG** (`usb://`, `com.estrongs.fs.impl.usb`, driver SCSI próprio, **NTFS**) com aviso de conexão.
- **Android TV via ADB** (`adb://`, `com.estrongs.fs.impl.adb`): navegar e instalar, abrir ou desinstalar APK na TV.
- **Toshiba FlashAir** (`flashair://`).
- **"My network"** (`mynetwork://`).
- Erros diagnosticados ao usuário: firewall, FTP fora do ar, IP inválido, sem permissão, SMB fora da sub-rede, SMB desligado, Wi-Fi desligado.

### 4.2 Nuvens [código: registry `es.n14`, implementações `INetFileSystem`]

| Provedor | Status |
|---|---|
| Google Drive | implementado (`es.kz1`, googleapis drive v3) |
| OneDrive | implementado (`es.x84`, Microsoft Graph) |
| Dropbox | implementado (`com.estrongs.android.pop.netfs.DropboxFileSystem`, SDK Dropbox) |
| Yandex | via WebDAV preset (`webdavs://…@webdav.yandex.ru`, `je4`) |
| Baidu PCS / ES Cloud | implementado (`com.estrongs.fs.impl.pcs.PcsFileSystem`) |
| AliyunDrive | implementado (`ALiYunDriveFileSystem`) |
| HeCaiYun (China Mobile 139) | implementado (`es.n82`) |
| Box, SugarSync, S3, MegaCloud, MediaFire, VDisk | **só no mapa e em strings** (`netdisk_names`); as classes não existem no APK [res] |

Recursos de nuvem:
- várias contas;
- OAuth (`CreateOAuthNetDisk`, `PcsThirdPartOAuth`, `FullScreenDriveAuthActivity`);
- compartilhar link (`cloud_share_*`), parar compartilhamento;
- sincronização remota automática: editou o arquivo, ele é reenviado (`RemoteSynchronizer`, pref `enableRemoteSynchronizer`);
- download offline do PCS.

### 4.3 Servidor FTP / "View on PC" (`com.estrongs.android.ftp.ESFtpService`) [código + prefs]

- Liga e desliga, mostra `ftp://IP:porta` para digitar no PC.
- Notificação com status ocioso, upload e download.
- Porta (1025–65534), pasta raiz restrita, conta (usuário/senha ou anônimo), charset, "fechar ao sair".
- Atalho "ESFTP" (`ESFtpShortcut`).
- Na home aparece como "View on PC".

### 4.4 ES Sender / transferência de arquivos (`~.app.filetransfer.*`) [código]

- **Envio** (`FileTransferSendActivity`):
  - seleciona por categoria (Apps, Imagens, Músicas, Vídeos, Documentos, Arquivos do SD) em `TransferFileSelectActivity`;
  - cria um **hotspot Wi-Fi** (`sender_creating_ap`) ou usa a rede atual, mostrando SSID e senha;
  - procura receptores com radar (`RadarScanView`).
  - Descoberta por **UDP multicast na porta 6343** e socket UDP 6123 (`es.sd6`, mensagens `receive`/`version`).
- **Recebimento** (`FileTransferReceiveActivity`): cria ou entra no AP, escolhe a pasta padrão de destino (`sender_default_path_dialog_title`), aceita ou rejeita (`receiver_rejected`).
- **Progresso** (`FileTransferProcessActivity`) e **histórico** agrupado (`FileTransferHistoryAdapter`, `filesend://`), com abrir pasta e apagar registro.
- **Configurações** (`FileTransferSettingActivity`): nome do dispositivo/conta e pasta.
- **"Compartilhar o ES"** (`ApkShareActivity`): servidor **NanoHTTPD** que serve o próprio APK pelo hotspot para quem não tem o app.
- Prefs de AP: `random_ap` e `customized_ap`.
- **Rede ES / Net Manager** (`EsNetworkActivity`, `ESNetSettingActivity`): criar, entrar e sair de rede ES (hotspot Open ou WPA2-PSK).

### 4.5 DLNA e Chromecast [código]

- **DLNA** com Cling (`org.teleal`), `DlnaUpnpService`, `DlnaDeviceFileSelectActivity`.
- "Play To" envia mídia para um renderer.
- `DlnaRenderManager` e `MediaPlayers` fazem o ES funcionar como **receptor**, para "ES na TV" receber cast.
- Escolha de música e vídeo por dispositivo.
- **Chromecast** (`com.estrongs.chromecast.*`, Cast SDK, `PopChromecastPlayer`, notificação de controle).
- "Install to TV" via ADB.

### 4.6 Downloader [código]

- `DownloaderActivity`: baixar por URL, renomear destino, notificações de sucesso ou falha.
- `BrowserDownloaderActivity`: intercepta downloads; desativável com `browser_downloader_disabled`.
- Gerenciador `download://`: abrir pasta, excluir com ou sem arquivo, baixar de novo, propriedades, copiar a URL de origem.
- **Cópia e download multithread** (`MultiThreadCopy`, pref `multithread_copy_enabled`).
- Pasta de download configurável.

---

## 5. Ferramentas

### 5.1 Analisador e limpeza

- **Analyzer** (`~.app.analysis.*`, `AnalysisCtrl`) [código]:
  - analisar tudo, um diretório, apps, documentos, fotos, músicas e vídeos;
  - cartões: **arquivos grandes (>10MB)**, **novos (≤7 dias)**, **duplicados** (com "keep only"), **redundantes** (`.tmp`, `.log`, arquivos vazios), **imagens semelhantes**, **lixeira**, **pastas de apps** (catálogo e pastas associadas), **permissões sensíveis** (nome, descrição, nível de proteção);
  - gráfico de pizza e arco;
  - carregamento em janela flutuante;
  - notificação de análise do app recém-instalado (`AnalysisInstallAppService`);
  - relatório diário de novos arquivos (`NewFileDailyActivity`).
- **Cleaner** (`~.app.cleaner.*`) com categorias [código]:
  - Ad Junk (`es.t8`);
  - Obsolete APKs, com política instalado / não instalado / já com backup (`es.q74`);
  - Residual Junk de apps desinstalados (`es.zw4`);
  - Download (`es.cy0`);
  - Thumbnails (`es.ey5`);
  - Memory (`es.nt3`);
  - Recycle (`es.av4`);
  - "Cache Junk" [res].
- Política para mídia: incluir, excluir ou sem mídia.
- Resultado com tamanho limpo.
- Botão de limpar RAM (`clean_ram`) e notificação de desempenho (`PerformanceAccelerateService`, `PerfNotifyActivity`, que mostra espaço interno e externo).
- **Disk usage** (`DiskUsageGraphView`, `ListAdapter_DiskUsage`).

### 5.2 Gerenciador de apps (`app://`) [código + res]

- Categorias: usuário, sistema, no telefone, no SD, todos os APKs; backups (com backup, sem backup, versões antigas); "Newer version".
- Ações: desinstalar (um ou vários), **backup de APK** (pasta `app_backup_dir`; opcionalmente **dados/cache com root**), compartilhar APK, atalho, propriedades, enviar pelo Sender, instalar na TV.
- **Checar atualizações** de apps escolhidos (`AppCheckUpdateList`, só Wi-Fi), com pref para ignorar assinatura diferente.
- Backup automático antes de desinstalar (`auto_app_backup`).
- Limpar pastas associadas após desinstalar.
- Instalar com dados em cache e restaurar cache (root).
- Instalação/desinstalação silenciosa com root.
- **Notificação de permissões** após instalar.
- App Locker é externo (só recomendação) [res].

### 5.3 Root, iAdb e acesso a `/Android/data` [código + res]

- **Root Explorer** (toggle `open_root_explorer`): navegar em `/`, **montar `/system` como RW** (`mount_success`), chmod/dono/grupo, instalar e desinstalar silencioso.
- Android 11+: **iAdb** (`com.iadb.IadbProvider`, pref `use_iadb`, "Install iAdb"), **adbshell** (`fs.impl.local.adbshell`, Shizuku-like `UserService`) e **AutoAuthService** (acessibilidade que concede SAF sozinha).

### 5.4 Gestos, Logger e notificação de novos arquivos

- **Gestos** (`GestureManageActivity`, `ESGestureCtrl`, `ESGesturePanel`) [código]:
  - desenhar um gesto num painel cuja posição de início se arrasta;
  - ação ligada ao gesto: abrir pasta, abrir janela, iniciar app ou ação comum;
  - ações comuns (`es.y51`): voltar, fechar, atualizar, sair, Home, Imagens, Música, Filmes, Documentos, Fast Access, LAN, Nuvem, PCS, FTP, Bluetooth, Apps, Gerenciador de downloads, Analisador, Net Manager, Clipboard, Hide list, Root, Lixeira, Minha rede.
- **Logger / New Files** (`log://`, `~.app.log.*`, `FileMonitorService`) [código + prefs]:
  - lista novos arquivos por tipo (Imagem, Vídeo, Música, APK, DOC, XLS, PPT, PDF, TXT, Zip, Outros) e por **app de origem** (DCIM, Screenshots, Download, Backups, FTP, Nuvem);
  - widget flutuante (`new_file_notify_setting`) e notificação na barra (`new_file_notificationbar_setting`);
  - lembrete para apps de fotografia.
- Cartão "New files" na home.

### 5.5 Home, sidebar, toolbar e temas

- **Home** (`HomeAdapter`):
  - uso de armazenamento por volume;
  - biblioteca (Imagens, Música, Filmes, Documentos, Apps);
  - favoritos;
  - arquivos novos;
  - blocos Analyzer e Cleaner;
  - **atalhos de função reordenáveis** por long-press: Analyzer, Locker, Cloud, Compressed, Network, Downloader, New Files, Music, View on PC, Sender;
  - cartões de permissão e de anúncio;
  - gerenciado por `preference_home_manage` [código + res].
- **Sidebar** (`LeftNaviManagerActivity`, grupos Favorite, Local, Library, Network, Tools) [código + res]:
  - mostrar ou ocultar cada item;
  - Tools: Download Manager, Analyzer, Music Player, Hide list, Cleaner, Recycle Bin, Gesture (`es.hz5`);
  - expandir/recolher tudo.
- **Toolbar**: gerenciar o layout (`preference_toolbar_manage`), mostrar os botões Select e Windows, rótulos nos ícones [prefs].
- **Temas** (`com.estrongs.android.ui.theme.*`) [código]:
  - temas instaláveis e desinstaláveis;
  - editar: cor ou **imagem de fundo**, cor do texto, cores das abas, conteúdo e texto da navegação;
  - **cor de pasta** (Default, Yellow, Green, Red, Pink, Black);
  - layout;
  - restaurar o padrão.
- **Idioma** do app (38 opções).

### 5.6 Notificações e serviços em segundo plano [código + prefs]

- Progresso de tarefas (`es.vc1` + `ESTaskService`) com ícones por tipo: copiar, mover, excluir, enviar, receber, baixar, backup, renomear, sincronizar, criptografar, descriptografar, instalar.
- Opção de fechar a notificação ao terminar (`close_notification`).
- Uso do SD na barra de status (`show_sdcard_notification`).
- Alerta de pouco espaço após instalar app (`show_disk_remain`).
- Aviso de USB plugado.
- Novos arquivos.
- Permissões de app instalado.
- Análise (`InfoAnalysisNotification`).
- "Scenes" de marketing (`~.app.scene.*`: diálogo, tela cheia, notificação).
- Message Box com push de conteúdo (`~.app.messagebox.*`).

### 5.7 Auto backup (`com.estrongs.android.ui.autobackup.*`) [código]

- **O que copia**: imagens, vídeos, músicas e pastas escolhidas (`ImgBackupSettingFragment`, `VideoBackupSettingFragment`, `MusicBackupSettingFragment`, `FileBackupSettingFragment`; até N pastas).
- **Para onde**: conta de **nuvem** (Google Drive sugerido, `pcs` e outras contas net) em "ES Auto backup from <dispositivo>". A pasta de destino é configurável, com aviso de espaço usado/total.
- Frequência de 30 min, 1 h, 2 h, 6 h, 1 dia ou 7 dias (`backup_intervals`); **só Wi-Fi**.
- Estados de erro: sem rede, sem Wi-Fi, conta inválida, pasta inválida, sem espaço na nuvem.
- Pausa e retoma.
- Configuração em 4 passos: nuvem, caminho, switch, conteúdo.
- Coberto parcialmente por premium (`auto_backup_pay_dialog_*`).
- Separado disso, há **backup e restauração das configurações do ES** (`backupsettings` / `restoresettings`).

### 5.8 Segurança [prefs + código `VerifyPasswordDialog`]

Senha para abrir o app (`start_passwd_enable`), para recursos de rede (`net_passwd_enable`) e para a Hide list; troca de senha (6–34 caracteres, letras e números).

---

## 6. Configurações: todas as chaves de preferência

Origem: `res/xml/pref_*.xml`, `esnet_*`, `ftp_server_pref*` e `preference.xml` (editor). A sigla "def" indica o valor padrão. Fragments em `com.estrongs.android.ui.preference.fragments.*` [código + res].

**Hierarquia:** `pref_pop_setting_home` → Geral (`preference_common`), Layout, Segurança, Ferramentas, Privacidade (`preference_info_collection`, `preference_third_part_sdk`), `preference_rate`, `preference_about`.

| Tela | Chave | Título (padrão) |
|---|---|---|
| Geral (`pref_pop_setting_common`) | `preference_display_settings_category`, `preference_cleanup_settings_category`, `preference_directory_settings_category`, `pref_key_search_engine`, `notification_preference`, `preference_new_file_settings_category`, `preference_adb_settings_category` | submenus |
| Display | `show_select_button` | Botão Select na toolbar |
| | `show_windows_button` | Botão Windows na toolbar |
| | `toolbar_setting_show_name` | Rótulos na toolbar (true) |
| | `history_dir_only` | Histórico só pastas (false) |
| | `open_file_transfer_station` | Transfer station (true) |
| | `show_home_new_file` | Novos arquivos na home (true) |
| | `use_xlarge_layout` | Layout grande (false) |
| | `show_sdcard_notification` | SD na barra de status (false) |
| | `hidden_file` | Mostrar ocultos (false) |
| | `thumbnail` | Miniaturas (true) |
| | `show_associate_app` | Ícone de app na pasta (true) |
| | `scroll_thumb` | Barra de rolagem rápida (true) |
| | `show_disk_usage` | Tamanho do SD no histórico (true) |
| | `show_disk_remain` | Aviso de pouco espaço (true) |
| | `show_usb_prompt` | Aviso de USB (true) |
| | `show_homepage_message` | Desativar News Card (false) |
| | `show_clipboard_message` | Botão flutuante do clipboard (true) |
| | `language_setting` | Idioma (-1 = auto) |
| Limpeza | `app_clean_history_exit` | Limpar histórico ao sair (false) |
| | `auto_clear` | Limpar cache ao sair (false) |
| | `cache` | Limpar cache (miniaturas) |
| | `clean_prefer` | Limpar apps padrão |
| Diretórios | `root_dir` | Pasta inicial |
| | `bt_dir` | Pasta de compartilhamento Bluetooth |
| | `download_dir` | Pasta de download |
| Motor de busca | `search_engine_default` | auto/baidu/google/yahoo/yandex/naver/amazon/mysearch (auto) |
| | `show_search_engine` | Motor na home (true) |
| Notificações | `close_notification` | Fechar ao terminar (false) |
| | `open_app_permission_notification` | Permissões de app (true) |
| | `new_file_notificationbar_setting` | Notificação do Logger (true) |
| | `new_file_notificationbar_format` | Tipos |
| | `new_file_ps_apps` | Apps de fotografia (true) |
| Logger flutuante | `new_file_notify_setting` | Widget flutuante (false) |
| | `new_file_format` | Tipos de arquivo |
| | `new_apk_format` | Apps de origem |
| Android 11+ | `use_iadb` | Usar iAdb para `/Android/data` (false) |
| | `install_iadb` | Instalar iAdb |
| Layout | `preference_home_manage` | Home |
| | `preference_left_navi_manage` | Sidebar |
| | `preference_toolbar_manage` | Toolbar |
| Segurança | `preference_net_settings_category` | Senhas |
| | `preference_backup_settings_category` | Backup |
| Senha | `start_passwd_enable` | Proteger app (false) |
| | `net_passwd_enable` | Proteger rede (false) |
| | `hided_dirfiles_passwd_enable` | Proteger Hide list (false) |
| | `net_passwd_change` | Trocar senha |
| Backup | `backupsettings` / `restoresettings` | Backup/restauração das configurações |
| | `enableRemoteSynchronizer` | Reenviar arquivo remoto editado (true) |
| Ferramentas | `appmanager_preference`, `downloader_settings`, `window_settings`, `recycle_settings`, `gesture_settings` | submenus |
| App | `auto_app_backup` | Backup antes de desinstalar (false) |
| | `app_backup_dir` | Pasta de backup de apps |
| | `clear_associate_folders_after_uninstall` | Limpar pastas após desinstalar (true) |
| | `auto_check_list` | Apps com checagem de atualização (só WLAN) |
| | `ignore_inconsistent_sign_app` | Ignorar assinatura diferente (true) |
| | `backup_app_cache` | Backup de dados (root, false) |
| | `root_auto_install` | Instalar/desinstalar automático (root, false) |
| Downloads | `browser_downloader_disabled` | Desativar ES Downloader (false) |
| | `multithread_copy_enabled` | Cópia/download multithread (false) |
| Janelas | `default_window` | Janelas padrão ao iniciar |
| Lixeira | `enable_recycle` | Ativar lixeira (true) |
| Documentos | `document_ext_list` | Extensões tratadas como documento |
| Atualização | `upgrade_auto_check` | Checar versão automaticamente (true) |
| | `upgrade_check` | Checar agora |
| Sobre | `app_info`, `update_preference`, `preference_help`, `user_agreement`, `preference_privacy`, `preference_improvement_plan`, `preference_personalized_ad`, `preference_contact_qq`, `preference_feedback_email`, `icp` | informativos |
| Servidor FTP | `ftpsvr_auto_exit` | Fechar ao sair (true) |
| | `ftpsvr_port` | Porta 1025–65534 |
| | `ftpsvr_root_dir` | Raiz |
| | `ftpsvr_account_change` | Conta |
| | `ftpsvr_charset_change` | Charset |
| Rede ES / AP | `random_ap` | Nome de AP aleatório (true) |
| | `customized_ap` | Usar AP do sistema (false) |
| Editor (`preference.xml`) | `pref_font_size` | Fonte |
| | `pref_cursor_width` | Largura do cursor |
| | `pref_touch_to_adjust_text_size` | Pinça para zoom |
| | `pref_word_wrap` | Quebra de linha |
| | `pref_show_linenumber` | Números de linha |
| | `pref_show_whitespace` | Mostrar espaços |
| | `pref_auto_indent` | Auto-indentar |
| | `pref_insert_space_for_tab` | Espaços em vez de tab |
| | `pref_tab_size` | Tamanho do tab (4) |
| | `pref_auto_capitalize` | Auto-capitalizar |
| | `pref_symbol` | Barra de símbolos personalizada |
| | `pref_enable_highlight` | Realce de sintaxe |
| | `pref_highlight_file_size_limit` | Limite de realce (500 KB) |
| | `pref_auto_save` | Salvar automaticamente |
| | `pref_remember_last_opened_files` | Reabrir último arquivo |
| | `pref_screen_orientation` | Orientação (auto/landscape/portrait) |

Também há configurações fora do XML: auto backup (intervalo, só Wi-Fi), player de vídeo (`m3_setting`, legendas) e Sender (`FileTransferSettingActivity`).

---

## 7. SDKs excluídos (só registrados)

Anúncios, analytics, conta, premium e pagamento; não detalhados aqui:
- **Anúncios**: ByteDance/Pangle (`com.bytedance`, `com.byted*`), Kuaishou (`com.kwad`/`ksad`), Beizi, Tencent GDT/QQ, Baidu, Huawei Ads (`com.huawei.openalliance`), YFAN, JD, AlgoriX, Volcengine, telas de splash com anúncio (`openscreenad`), desbloqueio por anúncio (`ADUnlockActivity`, `scene_unlock_*`).
- **Analytics**: Umeng, EFS/Aliyun, FunReport, `com.estrongs.android.statistics`.
- **Conta ES**: `~.app.account.*`.
- **Premium/VIP**: `~.app.premium.*`.
- **Pagamento**: WeChat Pay (`wxapi`), Alipay.
- **Google Sign-In**.

---

## Contagens por área

| Área | Itens |
|---|---|
| 1. Manifesto (componentes com filtro ou exportados) | 46 componentes, 4 alvos SEND/SEND_MULTIPLE, 10 alvos VIEW, 6 seletores (GET_CONTENT, PICK_FILE/DIR, RINGTONE, WALLPAPER, SAVE_TO_FILE), 0 widgets, 0 DocumentsProvider |
| 2. Operações de arquivo | 52 ações de menu de seleção (`o91`) + 44 ações de toolbar (`qu`), ~45 recursos (propriedades, lote, busca, finder, janelas, hide list, lixeira, cripto, 17 formatos de leitura e 13 de criação, open-with) |
| 3. Mídia | ~55 recursos (imagem 10, música 12, vídeo 18, editor de vídeo 12, editor de texto ~30 comandos, PDF ausente) |
| 4. Rede, nuvem e transferência | 11 protocolos/FS remotos, 7 nuvens implementadas + 6 só em strings, FTP server, Sender (~10 recursos), DLNA/Chromecast, downloader |
| 5. Ferramentas | ~70 recursos (analyzer 9 cartões, cleaner 8 categorias, app manager ~15, root/iAdb, gestos ~25 ações, Logger, home/sidebar/toolbar/temas, notificações, auto backup) |
| 6. Configurações | ~95 chaves de preferência |
