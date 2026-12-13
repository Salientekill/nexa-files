# Paridade ES File Explorer × Nexa Files

Base: `docs/es-inventory.md` (engenharia reversa do APK do ES 4.4.3.9) e `docs/es-live-walkthrough.md` (percurso ao vivo). Cada linha foi conferida no código do Nexa (`lib/`, `android/app/src/main/AndroidManifest.xml`, `android/app/src/main/kotlin/`) em 2026-12-12. As evidências citam `arquivo:linha`.

**Status**
- **Tem**: o Nexa faz o mesmo ou algo equivalente.
- **Parcial**: existe, mas falta parte do que o ES faz (detalhado na última coluna).
- **Falta**: não existe no código.
- **Não se aplica**: anúncio, conta/premium do ES, recurso que só funciona com root, recurso que o Android removeu, nuvem só da China, ou produto descontinuado. O motivo está na coluna de evidência.

Abreviações: `Manifest` = `android/app/src/main/AndroidManifest.xml`; `kt/` = `android/app/src/main/kotlin/io/github/nexafiles/nexa_files/`.

---

## 1. Manifesto e integração com o sistema

| Recurso do ES | Status | Evidência | O que falta |
|---|---|---|---|
| "Salvar no ES": receber `SEND`/`SEND_MULTIPLE` `*/*` e escolher a pasta de destino | Falta | O Manifest:47-68 só tem `MAIN` e `VIEW`. Não há `SEND` em lugar nenhum: `IncomingBridge.handle` (kt/IncomingBridge.kt:37-57) ignora qualquer ação diferente de `VIEW` e `OPEN_PATH` | Falta um intent-filter `SEND`/`SEND_MULTIPLE` `*/*`. A ponte precisa ler `EXTRA_STREAM` (um URI ou uma lista), abrir `pickFolder` (lib/ui/widgets/folder_picker_page.dart:10, que já tem "Nova pasta" na linha 86) e copiar com progresso e tratamento de nome repetido (`transferFlow`, lib/ui/browser/entry_actions.dart:167) |
| Texto compartilhado (`EXTRA_TEXT`) salvo como arquivo | Falta | O ES também ignora (walkthrough 8.3, B10). No Nexa, nada recebe `SEND` | Salvar `EXTRA_TEXT` (e `EXTRA_SUBJECT` como nome) em `.txt` na pasta escolhida. É um ganho sobre o ES |
| ES Sender como alvo de `SEND` (compartilhar direto para o envio a aparelho próximo) | Falta | `NearbyPage` já aceita uma lista de caminhos (lib/ui/network/nearby_page.dart:16), mas nenhuma activity ou alias recebe `SEND` | Um segundo alvo de `SEND`, "Enviar com Nexa", que copia os streams para o cache e abre `NearbyPage(paths:)` |
| `SEND text/*` aberto no editor de notas | Falta | Sem filtro `SEND` | Abrir o texto recebido no `TextEditor` como nota nova. Pode ser só a opção "abrir no editor" do mesmo alvo "Salvar no Nexa" |
| `SEND text/plain` com URL tocado como stream no player | Parcial | O player abre URL pela ferramenta Stream (`openStreamFlow`, lib/ui/viewers/video_page.dart:832; aceita "MP4, M3U8, rádio" na linha 844), mas não por intent | Se o texto recebido for uma URL http(s), oferecer "Tocar no player" |
| `VIEW` de compactados (zip, rar, 7z, tar, gz…) | Parcial | Manifest:52-63 (zip, x-zip-compressed, 7z, rar, tar, gzip). `IncomingHandler._open` abre o `ZipViewer` com extração em Downloads (lib/ui/incoming_handler.dart:48-50) | Só aceita `content://` (Manifest:55). Faltam bzip2, xz, cab e cbz. A extração vai sempre para Download, sem perguntar a pasta. Não dá para abrir um item sem extrair (ver Operações) |
| `VIEW`/`EDIT` de texto (editor de notas) | Parcial | Manifest:64-67 (plain, markdown, csv, json). Abre no `TextEditor` em somente leitura, com "Salvar cópia" em Downloads (lib/ui/incoming_handler.dart:51; lib/ui/viewers/text_editor.dart:49, 215) | Faltam `EDIT` e a gravação de volta no `content://` de origem quando ele permite escrita. Também faltam `text/*` genérico, xml, javascript e `application/octet-stream` |
| `VIEW` de APK + "estação de transferência" (Instalar, Compartilhar, Copiar para, Propriedades) | Falta | Não há `application/vnd.android.package-archive` no Manifest, nem tela de estação. Já existem as peças: `apkInfo` (kt/AppsBridge.kt:54), as linhas de APK nos detalhes (lib/ui/browser/details_sheet.dart:304-307) e a instalação via `REQUEST_INSTALL_PACKAGES` (Manifest:15) | Filtro `VIEW` para APK e para `*/*`, com uma tela-cartão (ícone ou miniatura, nome, tamanho, versão e se está instalado) e as ações Abrir/Instalar, Compartilhar, Salvar em… (folder picker) e Detalhes |
| `VIEW` de imagem (visualizador próprio) | Falta | Não há filtro `image/*`. O `ImageViewer` só abre por dentro do app (lib/ui/browser/entry_actions.dart:37-39) | Filtro `image/*` que abre o `ImageViewer` com o arquivo copiado |
| `VIEW` de áudio e vídeo, inclusive `http(s)` e m3u8 | Falta | Não há filtro `audio/*` nem `video/*`. `VideoPage` e `MediaPlayer` só abrem por dentro do app (lib/ui/browser/entry_actions.dart:48-51) | Filtros `video/*`, `audio/*` e `application/x-mpegurl` em `content`, `file` e `http(s)`. Para vídeo grande, tocar direto do `content://` em vez de copiar para o cache |
| `VIEW` de PDF (o ES não tem leitor; o Nexa tem) | Falta | Há `PdfViewerPage` (lib/ui/viewers/pdf_viewer_page.dart), mas nenhum filtro `application/pdf` | Filtro `application/pdf` que abre o `PdfViewerPage`. É um ganho sobre o ES |
| `VIEW video/mp4` direto no editor de vídeo | Falta | Não há filtro. O editor existe (lib/ui/editors/video_editor_page.dart:22) | Baixa prioridade: um alias "Editar com Nexa" |
| `VIEW` de pasta (`resource/folder`, `VIEW_DIRECTORY`) | Falta | Não há filtro | Abrir a pasta no navegador. Poucos apps disparam isso |
| ES como seletor de arquivos (`GET_CONTENT`/`OPENABLE`) | Falta | Nenhum filtro `GET_CONTENT`/`OPEN_DOCUMENT`. Já existe o seletor interno `pickFiles` (lib/ui/widgets/file_picker_page.dart:16, com filtro por nome e seleção múltipla nas linhas 82-92) | Activity ou modo de seleção que responde a `GET_CONTENT` (respeitando o `type` e o `EXTRA_ALLOW_MULTIPLE`) e devolve `content://` do FileProvider com `FLAG_GRANT_READ_URI_PERMISSION` e `ClipData`. Hoje o FileProvider (Manifest:72-80) só cobre os caminhos de `@xml/file_paths` |
| `PICK_DIRECTORY` / `SAVE_TO_FILE` (escolher pasta ou "salvar como" para outro app) | Falta | Sem filtro | `CREATE_DOCUMENT` e `OPEN_DOCUMENT_TREE` exigem um DocumentsProvider. Ver o item seguinte |
| DocumentsProvider / SAF | Falta | O ES também não tem nenhum. O Nexa não declara provider de documentos | Opcional e acima do ES: expor o armazenamento e os servidores salvos (SFTP, SMB, WebDAV, Drive) no seletor do sistema |
| `RINGTONE_PICKER` / definir toque a partir de arquivo | Falta | Não há "toque" em lugar nenhum (grep vazio) | Ação "Definir como toque" no player e no menu de áudio, via `RingtoneManager` com `WRITE_SETTINGS` |
| `SET_WALLPAPER` / "Definir como" | Tem | "Definir como…" usa `ACTION_ATTACH_DATA` (kt/AppsBridge.kt:188-191; lib/ui/browser/entry_actions.dart:533-541) | — |
| Chooser próprio "Abrir com" (Sempre / Só desta vez, padrão por extensão) | Não se aplica | O Nexa usa o seletor do sistema (`OpenFilex`, lib/ui/browser/entry_actions.dart:60-65), que já tem Sempre/Só desta vez. O chooser do ES existe para empurrar os apps do próprio ES e o WPS (recomendação patrocinada) | — |
| Atalhos fixados na tela inicial (arquivo ou pasta) | Tem | `pinShortcut` (kt/AppsBridge.kt:53, 201-204) com token por instalação (kt/IncomingBridge.kt:39-46, 103-110); menu em lib/ui/browser/entry_actions.dart:507-515 | — |
| Atalhos de destino (Disk usage, App manager, SD, Music player) | Falta | Não há `shortcuts.xml` nem ações `SHOW_*` | Atalhos estáticos (`android.app.shortcuts`): Análise, Limpeza, Enviar e Receber |
| Launcher Android TV (`LEANBACK_LAUNCHER`) | Falta | Manifest:47-50 só tem `LAUNCHER` | Categoria `LEANBACK_LAUNCHER` e banner, se a UI tiver navegação por D-pad |
| Aviso de pendrive/USB OTG conectado | Tem | `VolumeWatcher` verifica os volumes a cada 5 s (lib/ui/volume_watcher.dart:9, 24); opção em lib/ui/settings_sections.dart:85 | — |
| Botões de mídia e controles na notificação (`MEDIA_BUTTON`) | Falta | Não há MediaSession nem receiver, e não há plugin de notificação no pubspec | MediaSession com notificação e tela de bloqueio para o áudio (ver Visualização/mídia) |
| Receiver `PACKAGE_REMOVED` (limpar restos ao desinstalar fora do app) | Parcial | Só oferece limpar ao desinstalar pelo próprio Nexa (lib/ui/settings_sections.dart:363) | Receiver de `PACKAGE_FULLY_REMOVED`: quando outro app remove um pacote, oferece limpar `Android/media/<pkg>` |
| FileProvider para compartilhar | Tem | Manifest:72-80 (`${applicationId}.files`, sem exportar, com `grantUriPermissions`) | Ampliar os `file_paths` quando chegar o `GET_CONTENT` |
| Widgets | Não se aplica | O ES não tem nenhum (inventário 1.4) | — |
| AccessibilityService que aceita sozinho a permissão SAF de `/Android/data` | Não se aplica | Burla a confirmação do usuário (abuso de acessibilidade, barrado pela política da Play). Desde o Android 14 nem o SAF dá acesso a `Android/data` | — |
| Provider iAdb / adbshell | Não se aplica | É um contorno estilo root/ADB para `Android/data`, que o Android 11+ fechou | — |
| Activities de WeChat, Pay, Google Sign-In e premium | Não se aplica | Conta, pagamento e premium do ES. O login Google do Nexa serve só ao Drive (lib/network/google_auth.dart) | — |

## 2. Operações de arquivo e menus por tipo

| Recurso do ES | Status | Evidência | O que falta |
|---|---|---|---|
| Copiar / Recortar / Colar, com conflito de nome | Tem | Clipboard em lib/ui/browser/entry_actions.dart:450-465; colar em 160-164; conflito Manter os dois / Substituir / Pular em 167-199; barra "Colar aqui" em lib/ui/browser/browser_widgets.dart:172-177 | — |
| Clipboard com vários conjuntos e botão flutuante | Tem | Histórico de até 10 conjuntos (lib/core/app_state.dart:381-387), folha em lib/ui/browser/clipboard_sheet.dart:27 | — |
| Copiar para… / Mover para… (seletor de destino) | Tem | `copyToFlow` (lib/ui/browser/entry_more_actions.dart:23-38) e o `pickFolder` com "Nova pasta" | — |
| Excluir, indo para a lixeira | Tem | `deleteFlow` (lib/ui/browser/entry_actions.dart:120-158); interruptor "Usar a lixeira" (lib/ui/settings_page.dart:56) | — |
| Renomear | Tem | lib/ui/browser/entry_actions.dart:76-86 | — |
| Renomear em lote (número inicial, nome original, trocar extensão, formato 1/01/001) | Parcial | Regras "Numerar" (base + número inicial, com zeros conforme a quantidade) e "Substituir" (lib/core/batch_rename.dart:11-41; lib/ui/tools/batch_rename_page.dart:74-77) | Faltam o token "nome original" (prefixo ou sufixo + número), o formato de zeros à escolha e a troca de extensão. Hoje a extensão é sempre mantida (lib/core/batch_rename.dart:5) |
| Selecionar tudo / Selecionar intervalo | Tem | lib/ui/browser/browser_controller.dart:169, 175-189; menu em lib/ui/browser/browser_widgets.dart:281-290 | — |
| Inverter seleção | Falta | Não há "inverter" no código (grep vazio) | Ação "Inverter seleção" no menu de seleção |
| Compartilhar (inclusive pastas) | Parcial | `shareEntries` envia só arquivos e descarta pastas em silêncio (lib/ui/browser/entry_actions.dart:67-74) | Expandir as pastas em arquivos (o ES faz isso, `lx0.G`), com limite e aviso ("muitos arquivos"), e avisar quando algo ficou de fora |
| Enviar (ES Sender) pelo menu do item | Parcial | "Enviar para aparelho" existe no menu de seleção (lib/ui/browser/browser_widgets.dart:307-315), mas não no menu de um item (lib/ui/browser/entry_actions.dart:410-634) | Pôr "Enviar para aparelho" no menu do toque longo de um item, como no ES |
| Compactar (nome, formato, nível, senha) | Parcial | Diálogo com formato, nível e senha AES-256 (lib/ui/browser/entry_actions.dart:258-330). Formatos: ZIP, 7z e TAR (lib/core/archive_multi.dart:125-128) | O ES também cria gz, bz2, xz, zst, lz4 e tar.* (inventário 2.7). O mais útil seria tar.gz |
| Extrair aqui / Extrair para… | Tem | lib/ui/browser/entry_actions.dart:570-586 e 339; `extractToFlow` em lib/ui/browser/entry_more_actions.dart:62-66 | — |
| Formatos de leitura | Parcial | zip, 7z, rar, tar, gz, tgz, tar.gz, tar.bz2, tar.xz e cbz/cb7/cbr/cbt (lib/core/archive_ops.dart:24-38) | Faltam .bz2 e .xz soltos, zst, lz4, zip e 7z multivolume (.001), cab e zipx |
| Visualizador de compactado: navegar em pastas, extrair os selecionados, abrir item sem extrair, charset | Parcial | O `ZipViewer` mostra uma lista plana de arquivos e só tem "Extrair tudo" (lib/ui/viewers/zip_viewer.dart:31-73) | Navegação por pastas; seleção com "Extrair selecionados para…"; tocar num item para extrair ao cache e abrir; escolha de charset para nomes de ZIP antigos |
| Ver conteúdo do APK | Falta | `.apk` não está em `archiveSuffixes` (lib/core/archive_ops.dart:24-38), então o APK vai direto para o instalador (lib/ui/browser/entry_actions.dart:57) | "Ver conteúdo" no menu do APK abrindo o `ZipViewer` (o APK é um ZIP) |
| Instalar APK | Tem | Abre o instalador do sistema (lib/ui/browser/entry_actions.dart:57-65; Manifest:15) e mostra versão e estado de instalação (lib/ui/browser/entry_more_actions.dart:126-138) | — |
| Criptografar / Descriptografar (com nome criptografado) | Tem | O cofre usa AES-256-CTR + HMAC, guarda nome e caminho originais criptografados e grava com nome aleatório (lib/core/vault.dart:14-16, 174-197); "Mover para o cofre" em lib/ui/browser/browser_widgets.dart:380-387; restaura no local original (lib/ui/vault/vault_page.dart:221) | (Diferença de modelo: o ES criptografa no lugar, com `.eslock`; o Nexa move para o cofre. Não precisa mudar) |
| Hide list (ocultar dentro do app, restaurar) | Tem | `hideFromListFlow` (lib/ui/browser/entry_more_actions.dart:41-54); tela "Itens ocultos" com Mostrar de novo e Abrir local (lib/ui/hidden_items_page.dart:28, 60-61) | — |
| Senha para a Hide list | Falta | `HiddenItemsPage` abre sem desbloqueio | Pedir biometria/PIN (`app_lock.dart`) antes de abrir "Itens ocultos" |
| Lixeira (restaurar, apagar de vez, esvaziar, ligar/desligar) | Tem | lib/ui/trash_page.dart:68-118; dias na lixeira em lib/ui/settings_sections.dart:560 | — |
| Propriedades: tamanho, contém, caminho com Copiar, modificado, leitura/gravação, resolução, EXIF, mídia, APK | Tem | lib/ui/browser/details_sheet.dart:40-52, 164, 200-212, 240-245, 280-283, 304-307 | Faltam as datas de criação e acesso no Android (hoje só no Windows, linha 200) e o tamanho ocupado em disco ("Used") |
| Checksum MD5/SHA-1 (copiar, salvar) | Tem | MD5, SHA-1 e SHA-256 numa leitura só (lib/core/checksum.dart:13-15); copiar e comparar com um hash (lib/ui/widgets/checksum_section.dart:91, 104) | Falta só "Salvar em arquivo" (.md5/.sha1). Baixo valor |
| "Directory Analyze" nas propriedades da pasta | Tem | Botão "Analisar pasta" (lib/ui/browser/details_sheet.dart:65) | — |
| Abrir com… / Abrir como (Texto, Áudio, Vídeo, Imagem, Outro) | Tem | lib/ui/browser/entry_actions.dart:441-449; `openAsFlow` em lib/ui/browser/entry_more_actions.dart:85-120 | — |
| Novo: Pasta, Arquivo, Word, Excel, PowerPoint | Parcial | Pasta, texto e .docx (lib/ui/browser/browser_page.dart:283-299) | Faltam .xlsx e .pptx em branco. Baixo valor |
| Adicionar aos favoritos | Parcial | Só para pastas (lib/ui/browser/entry_actions.dart:596-604) | Favoritar arquivos também (o ES aceita qualquer item) |
| Fixar pasta no topo (sticky) | Falta | Não há "fixar" nem "sticky" no código | Fixar pastas no topo da lista da raiz |
| Associar app à pasta (manual) | Parcial | O ícone do app aparece sozinho nas pastas (lib/ui/settings_sections.dart:71; lib/ui/widgets/folder_icon.dart) | Falta a escolha manual de qual app mostrar numa pasta |
| Pesquisa web pelo nome do arquivo | Tem | `webSearch` usa o Google (lib/ui/browser/entry_more_actions.dart:122) | — |
| Ordenar por Nome, Tipo, Tamanho, Data (cresc./decresc.) | Tem | lib/ui/browser/browser_widgets.dart:186-213 | — |
| Modos de exibição (ícone, lista, detalhe) | Tem | Lista, Lista compacta, Grade, Grade grande (lib/core/app_state.dart:15-25) | — |
| Miniaturas, ocultos, ícone do app na pasta, barra de rolagem rápida | Tem | Interruptores em lib/ui/settings_sections.dart:45, 63, 71; `Scrollbar(interactive: true)` em lib/ui/browser/browser_page.dart:348-350 | — |
| Janelas/abas (nova, fechar as outras, gerenciador) | Tem | lib/ui/browser/windows_page.dart:18-84; "Abrir em nova aba" em lib/ui/browser/entry_actions.dart:432-440; abas salvas e restauradas (lib/ui/browser/browser_controller.dart:42-59) | — |
| Janelas padrão ao iniciar | Parcial | Restaura as abas da última sessão (lib/core/app_state.dart:508) | Falta escolher um conjunto fixo de abas iniciais (o "Default" do ES) |
| Histórico de pastas (com "só pastas", Limpar) | Falta | O único histórico é o da área de transferência (lib/core/app_state.dart:378-387) | Lista das pastas visitadas com Limpar, acessível pelo menu do navegador |
| Busca por nome com subpastas, busca no conteúdo | Tem | lib/ui/browser/browser_page.dart:136-141; `ItemsPage.search` e `ItemsPage.content` em lib/ui/analysis/items_page.dart:39, 74 | — |
| Filtro avançado (tipo, tamanho, data) | Tem | `SearchFilter` (lib/core/search_filter.dart:4-18) com barra em lib/ui/analysis/items_page.dart:348 | Faltam "Excluir arquivos de sistema" e "Só arquivos de biblioteca". Baixo valor |
| Busca profunda em `Android/data` (SAF) | Não se aplica | Desde o Android 14, `Android/data` fica fechado também para o SAF | — |
| Motor de busca web configurável | Falta | O Google é fixo (lib/ui/browser/entry_more_actions.dart:122) | Opção de motor (Google, DuckDuckGo, Bing). Baixo valor |
| Itens de nuvem PCS (backup, stop share, auto backup PCS) | Não se aplica | Nuvem própria do ES/Baidu | — |
| Play / Adicionar à fila (áudio) pelo menu | Falta | Não há fila global. O `MediaPlayer` monta a playlist só com a pasta do arquivo (lib/ui/viewers/media_player.dart:15, 29-48) | "Tocar" e "Adicionar à fila" para os itens selecionados |

## 3. Visualização e mídia

| Recurso do ES | Status | Evidência | O que falta |
|---|---|---|---|
| Visualizador de imagens com pager e zoom | Tem | `PageView` + `InteractiveViewer` (lib/ui/viewers/image_viewer.dart:40-44) | — |
| Imagem: girar, slideshow, excluir, propriedades, papel de parede e tira de miniaturas no visualizador | Parcial | A barra do visualizador só tem posição, Editar e Compartilhar (lib/ui/viewers/image_viewer.dart:51-60) | Girar e salvar, slideshow com intervalo, excluir (com lixeira), detalhes/EXIF (reusar `showDetails`), "Definir como" e tira de miniaturas |
| Editor de imagem | Tem | `pro_image_editor` (lib/ui/editors/image_editor_page.dart). O ES nem tem | — |
| Galeria por álbuns (pastas) | Falta | `ItemsPage.kind` lista os arquivos sem agrupar por pasta (lib/ui/analysis/items_page.dart:53) | Agrupar Fotos e Vídeos por pasta (álbuns), com contagem e capa |
| Player de áudio: playlist da pasta, anterior/próxima, barra | Tem | lib/ui/viewers/media_player.dart:15, 134-135, 206-220 | — |
| Áudio: repetir, aleatório, playlists salvas, fila, só >500KB | Falta | Não há repeat, shuffle nem playlist salva (grep vazio em media_player.dart) | Repetir e aleatório; playlists salvas (criar, renomear, adicionar, remover); filtro de tamanho mínimo |
| Áudio: notificação, tela de bloqueio, botões do fone, mini-player | Falta | Existe "Tocar em segundo plano" (lib/core/app_state.dart:111), mas sem MediaSession nem notificação (nada disso no pubspec) | Serviço de mídia (ex.: `audio_service`) com notificação e controles de bloqueio, além de um mini-player na casca do app |
| Definir como toque, alarme ou notificação | Falta | Grep por "toque/ringtone" vazio | Ver o item do Manifesto |
| Player de vídeo: aspecto/encaixe, zoom, velocidade, faixa de áudio, legendas embutidas e externas, retomar, gestos, toque duplo, travar, próximo/anterior | Tem | lib/ui/viewers/video_page.dart:26, 42-58, 137-149, 275; lib/ui/viewers/video_controls.dart:89-153; lib/ui/viewers/video_tracks.dart:97-103 | — |
| Vídeo: reforço de volume, equalizador, sincronizar legenda e áudio, janela flutuante, stream por URL | Tem | lib/ui/viewers/player_menu.dart:144-182; lib/ui/viewers/video_page.dart:684-697, 832-844; PiP em kt/MainActivity.kt:55-71 | — |
| Vídeo: importar legenda de outro arquivo | Parcial | Carrega só `nome.srt` ou `nome.vtt` ao lado do vídeo (lib/ui/viewers/video_page.dart:137-149) | "Importar legenda…" escolhendo qualquer .srt/.vtt (`pickFiles`) |
| Vídeo: info de mídia (codec, resolução, duração) | Tem | lib/ui/browser/details_sheet.dart:280-283 | Faltam bitrate, fps, canais e sample rate. Baixo valor |
| Editor de vídeo: cortar, recortar, girar, velocidade, música de fundo | Tem | lib/ui/editors/video_editor_page.dart:22, 60-63, 98, 126-134 | — |
| Editor de vídeo: legenda, imagem sobreposta, intro/outro, imagem de fundo, remover trecho do meio | Parcial | Não estão no editor (lib/ui/editors/video_editor_page.dart) | Remover trecho do meio e texto/legenda gravados no vídeo. O resto tem baixo valor |
| Juntar vídeos / Vídeo para GIF | Tem | lib/ui/home/hub_tools.dart:262-290; lib/ui/browser/browser_widgets.dart:359-369; lib/ui/tools/video_gif_flow.dart | (O ES também junta vídeo com imagens; o Nexa não. Baixo valor) |
| Editor de texto: realce de sintaxe, localizar/substituir, desfazer/refazer, fonte, números de linha, quebra | Tem | lib/ui/viewers/text_editor.dart:38, 83-89, 205-251; lib/ui/editors/find_panel.dart:51-88; opções em lib/ui/settings_sections.dart:384-401 | — |
| Editor de texto: regex, palavra inteira, ir para linha, info do documento, troca de encoding, abas, busca em pasta, auto-save, temas | Parcial | O arquivo é lido sempre como UTF-8 (lib/ui/viewers/text_editor.dart:103). A busca só diferencia maiúsculas (lib/ui/editors/find_panel.dart:51) | Regex e palavra inteira; "Ir para a linha"; contagem de linhas, palavras e caracteres; detectar e reabrir em outro encoding (Latin-1, UTF-16); auto-save. Abas e busca em pasta têm baixo valor (a busca no conteúdo já existe no navegador) |
| Rodar script (SL4A) | Não se aplica | O SL4A foi abandonado e não roda no Android moderno | — |
| Pré-visualização de Markdown | Tem | lib/ui/viewers/text_editor.dart:188-191. O ES só tem preview no navegador | — |
| Leitor de PDF | Tem | lib/ui/viewers/pdf_viewer_page.dart:40-146 (senha, busca, ir para página, extrair páginas). O ES não tem | — |
| Documentos Office | Parcial | Editor .docx (lib/ui/editors/docx_editor_page.dart) | xlsx e pptx abrem em app externo, como no ES. Sem ação |

## 4. Rede, nuvem e transferência

| Recurso do ES | Status | Evidência | O que falta |
|---|---|---|---|
| SMB (domínio, anônimo, SMB2/3) | Parcial | `RemoteKind.smb` (lib/core/app_state.dart:339); conexão sempre com `domain: ''` (lib/network/remote_fs.dart:70-77) | Campo de domínio e opção "anônimo" explícita |
| FTP (anônimo, ativo/passivo, encoding) | Parcial | Entra como `anonymous` sem usuário (lib/network/remote_fs.dart:60-69) | Faltam modo ativo/passivo e escolha de encoding |
| FTPS / FTPES | Falta | Não há `RemoteKind` FTPS (lib/core/app_state.dart:336-342) nem opção de segurança no `FTPConnect` | FTPS implícito e explícito (o `ftpconnect` tem `securityType`) |
| SFTP | Parcial | Login por senha, com verificação da chave do host (lib/network/remote_fs.dart:40-47; lib/network/sftp_webdav.dart:12) | Login por chave privada (campo "Login by private key" do ES) |
| WebDAV / WebDAVs | Tem | lib/network/remote_fs.dart:48-51; URL http ou https (lib/network/sftp_webdav.dart:99) | — |
| Renomear arquivo no servidor remoto | Falta | A interface `RemoteFs` tem list, download, upload, mkdir e delete, sem rename (lib/network/remote_fs.dart:25-36); menu remoto em lib/ui/network/remote_browser_page.dart:258-260 | `rename` nos seis backends e no menu |
| Abrir arquivo remoto / reenviar o editado | Tem | "Abrir em outro app" e "Baixar" (lib/ui/network/remote_browser_page.dart:258-259); reenvio do arquivo editado (lib/ui/settings_sections.dart:452) | — |
| Varredura de LAN | Tem | lib/network/lan_scan.dart; lib/ui/network/lan_scan_page.dart:61 | — |
| Google Drive | Tem | `RemoteKind.gdrive` (lib/core/app_state.dart:342); lib/network/drive_fs.dart; lib/network/google_auth.dart | — |
| OneDrive / Dropbox | Falta | Não há backend (lib/core/app_state.dart:336-342) | OneDrive (Graph) e Dropbox via OAuth |
| S3 (e compatíveis) | Tem | lib/network/s3_fs.dart. O ES só tinha S3 nas strings | — |
| Yandex | Tem | Pode ser usado como WebDAV (`webdav.yandex.ru`), igual ao preset do ES | Opcional: preset |
| Baidu PCS, AliyunDrive, HeCaiYun, 139 | Não se aplica | Nuvens só da China e conta ES | — |
| Box, SugarSync, MegaCloud, MediaFire, VDisk | Não se aplica | No ES só existem nas strings; não há implementação (inventário 4.2) | — |
| Compartilhar link da nuvem / parar compartilhamento | Falta | Sem API de link nos backends | Link público para Drive e S3 (URL pré-assinada). Baixo valor |
| Bluetooth OBEX FTP (navegar no outro aparelho) | Não se aplica | O perfil OBEX FTP não é suportado pela pilha Bluetooth do Android moderno. Para enviar por Bluetooth, há o compartilhamento do sistema | — |
| USB OTG (pendrive) | Parcial | Volumes montados pelo Android aparecem como raízes (kt/MainActivity.kt:167-179) e há aviso ao conectar (lib/ui/volume_watcher.dart) | NTFS e exFAT dependem do aparelho. O ES tem driver próprio. Baixo valor |
| Android TV via ADB (instalar, abrir, desinstalar na TV) | Falta | Nada de ADB no código | Baixo valor |
| Toshiba FlashAir | Não se aplica | Produto descontinuado | — |
| Servidor FTP "Ver no PC" (porta, senha, raiz, conta, charset) | Parcial | Porta fixa ou automática e senha fixa ou aleatória (lib/ui/settings_sections.dart:420-513); raiz = armazenamento principal (lib/ui/home/hub_tools.dart:250); usuário fixo `nexa` (lib/network/ftp_server.dart:16) | Escolher a pasta raiz; modo só leitura ou anônimo opcional; notificação persistente com Desligar enquanto o servidor roda |
| Transferência por navegador (HTTP) | Tem | lib/ui/network/wifi_share_page.dart:58-126 (o ES não tem igual; cobre o "Eles não têm o ES?") | — |
| ES Sender: descoberta, aceitar/recusar, pasta de recebidos, progresso | Tem | lib/network/nearby_share.dart:8-12, 60-67, 149-185; pasta em lib/ui/settings_sections.dart:129 | — |
| Sender: hotspot próprio, histórico, servir o próprio APK | Parcial | Só funciona na mesma rede Wi-Fi (lib/ui/network/nearby_page.dart:124) | Histórico de enviados e recebidos (abrir a pasta, apagar o registro); "Compartilhar o Nexa" servindo o APK pela página Wi-Fi. Hotspot local (`LocalOnlyHotspot`) com QR |
| DLNA "Play to" | Tem | lib/network/dlna.dart; lib/ui/network/cast_page.dart:127-215; menu em lib/ui/browser/entry_actions.dart:552-560 | — |
| Chromecast | Falta | Não há Cast SDK | Google Cast sender. Valor médio, porque o DLNA já cobre muitas TVs |
| Nexa como receptor DLNA ("ES na TV") | Falta | lib/network/media_server.dart só serve arquivos para o cast | Baixo valor |
| Downloader por URL (nome, progresso, abrir) | Tem | lib/core/downloader.dart:10-28; lib/ui/tools/downloader_page.dart:57-132 | — |
| Downloader: renomear antes, baixar de novo, copiar URL, interceptar downloads, multithread | Parcial | Só baixa, cancela e abre (lib/ui/tools/downloader_page.dart:127-132) | Campo de nome, "Baixar de novo", copiar a URL de origem. Interceptar downloads do navegador e multithread têm baixo valor |
| Auto backup (pastas, servidor, frequência, só Wi-Fi, pausar) | Tem | lib/network/auto_backup.dart:17-59; lib/ui/network/auto_backup_page.dart:97-250 | Faltam os atalhos por tipo (Fotos, Vídeos, Músicas) e a frequência de 30 min a 2 h. Baixo valor |
| Senha para recursos de rede | Tem | "Pedir desbloqueio para abrir servidores" (lib/ui/settings_page.dart:77) | — |

## 5. Ferramentas

| Recurso do ES | Status | Evidência | O que falta |
|---|---|---|---|
| Analisador: todos os arquivos, recentes, lixo, duplicados, grandes, redundantes, pastas de apps, lixeira | Tem | lib/ui/analysis/storage_report_page.dart:129-185; redundantes incluem vazios (lib/core/storage_report.dart:12, 33) | — |
| Duplicados: "Smart select" (manter mais novo, mais antigo, caminho mais longo ou mais curto) | Parcial | Escolhe sozinho um original por grupo (`duplicateKeepers`, lib/core/analysis.dart:265-284; selo "Original" em lib/ui/analysis/items_page.dart:443-460) | Escolher o critério: mais novo, mais antigo, caminho curto ou longo |
| Imagens semelhantes | Falta | Grep por similar/phash vazio | Hash perceptual (dHash) para agrupar fotos parecidas |
| Permissões sensíveis dos apps | Falta | Sem leitura de permissões em kt/AppsBridge.kt | Baixo valor |
| Limpeza: miniaturas, cache, logs/temp, restos de apps, APKs, downloads antigos | Tem | lib/core/analysis.dart:299-385; lib/ui/analysis/recommendation_cards.dart:23-88; lib/ui/analysis/cleaner_page.dart | — |
| Limpeza: "Ad junk" (pastas de SDK de anúncio) | Falta | Não há lista de pastas de anúncio | Lista de pastas conhecidas de SDKs de anúncio. Baixo valor |
| Limpar RAM / acelerar | Não se aplica | O Android não deixa um app matar outros, e "limpar RAM" piora a bateria | — |
| Limpeza automática agendada | Tem | lib/core/auto_clean_scheduler.dart (WorkManager). O ES não tem | — |
| Gerenciador de apps: lista usuário/sistema, ordenar, buscar, abrir, backup do APK, compartilhar, detalhes, desinstalar | Tem | lib/ui/apps/apps_page.dart:97-298 | — |
| Apps: ações em lote (desinstalar ou fazer backup de vários) | Falta | As ações valem para um app por vez (lib/ui/apps/apps_page.dart:116-122, 189-216) | Seleção múltipla com backup e desinstalação em lote |
| Apps: lista de "backups" (com backup, sem backup, versões antigas) | Falta | O backup é gravado numa pasta (lib/ui/settings_sections.dart:356), mas não há aba que liste os backups | Aba "Backups" que lista os APKs da pasta de backup, com instalar e apagar |
| Apps: backup antes de desinstalar, limpar pastas depois | Tem | lib/ui/settings_sections.dart:348-364 | — |
| APKs no armazenamento (instalados / não instalados) | Tem | "Programas" (lib/ui/home/home_page.dart:167) com estado de instalação (lib/ui/browser/entry_more_actions.dart:126-138) | — |
| Checar atualizações de apps de terceiros | Não se aplica | Depende de servidor próprio do ES; a loja já faz isso | — |
| Root Explorer, montar /system RW, chmod/chown, instalação silenciosa, backup de dados | Não se aplica | Só com root | — |
| Gestos desenhados com ações | Falta | Nenhum código de gestos fora do player | Baixo valor |
| Logger / Novos arquivos (feed por tipo e app de origem) | Parcial | Linha do tempo "Recentes" na home e `ItemsPage.recent` (lib/ui/home/home_page.dart:310-361; lib/ui/analysis/items_page.dart:82) | Filtro por tipo e por pasta de origem (Câmera, Capturas, Download, WhatsApp). Notificação de arquivo novo e widget flutuante têm baixo valor |
| Home: armazenamento, biblioteca, recentes, favoritos, ferramentas editáveis | Tem | lib/ui/home/home_page.dart:85-486; lib/ui/home/hub_tools.dart:339-429 | — |
| Barra lateral configurável (mostrar ou ocultar itens) | Falta | `home_drawer.dart` é fixo (lib/ui/home/home_drawer.dart:51-104) | Baixo valor |
| Toolbar configurável (botões, rótulos, barra dupla) | Falta | Sem opção | Baixo valor |
| Temas: modo, cor, imagem de fundo, cor das pastas | Parcial | Claro, escuro ou sistema, OLED, Material You e cor semente (lib/ui/widgets/theme_picker.dart:44-170; lib/ui/settings_sections.dart:38) | Cor das pastas (hoje fixa: lib/core/file_kinds.dart:161-162). Imagem de fundo tem baixo valor |
| Idioma do app | Tem | pt-BR e inglês (lib/l10n/app_pt.arb, app_en.arb); Automático/Português/English em Configurações › Aparência | Falta espanhol |
| Notificação de progresso das tarefas (copiar, mover, extrair…) | Falta | O progresso aparece só dentro do app (lib/ui/tasks_panel.dart:8). Não há plugin de notificação | Notificação com progresso e Cancelar, e um serviço em primeiro plano para cópias longas |
| Uso do SD na barra de status / alerta de pouco espaço | Falta | Sem notificações | Baixo valor |
| Backup e restauração das configurações | Tem | lib/ui/settings_page.dart:100-112 | — |
| Senha para abrir o app | Tem | lib/ui/settings_page.dart:63; lib/ui/app_lock.dart | — |
| Verificar atualização do próprio app | Tem | lib/core/update_check.dart; lib/ui/settings_page.dart:138-145 | — |
| "Scenes", Message Box, cartões de anúncio, News Card | Não se aplica | Marketing e anúncios | — |

## 6. Configurações

| Recurso do ES | Status | Evidência | O que falta |
|---|---|---|---|
| Mostrar ocultos, miniaturas, ícone de app na pasta | Tem | lib/ui/settings_sections.dart:45, 63, 71 | — |
| Botão Select e Windows na barra, rótulos nos ícones | Falta | Sem opção (a barra é fixa: lib/ui/browser/browser_page.dart:163-211) | Baixo valor |
| Histórico só de pastas / limpar histórico ao sair | Falta | Não há histórico de pastas | Depende do item "Histórico de pastas" |
| "Display file transfer station" | Falta | Não há estação | Interruptor junto da estação de transferência |
| Mostrar novos arquivos na home | Parcial | A seção "Recentes" sempre aparece (lib/ui/home/home_page.dart:350) | Interruptor para esconder |
| Aviso de USB | Tem | lib/ui/settings_sections.dart:85 | — |
| Botão flutuante do clipboard | Tem | A barra "Colar aqui" aparece quando o clipboard tem conteúdo (lib/ui/browser/browser_widgets.dart:172-177) | — |
| Idioma | Tem | Ver Ferramentas | — |
| Limpar cache (miniaturas) | Tem | lib/ui/settings_sections.dart:554 | — |
| Limpar padrões de "abrir com" | Não se aplica | O padrão fica no sistema (Configurações do Android › Apps padrão) | — |
| Pasta inicial, pasta de download, pasta de recebidos | Tem | lib/ui/settings_sections.dart:113-129 | (O ES tem "pasta do Bluetooth"; não se aplica) |
| Motor de busca | Falta | Ver Operações | — |
| Notificações (fechar ao terminar, apps instalados, logger) | Falta | Sem notificações | Depende da notificação de tarefas |
| iAdb (Android 11+) | Não se aplica | Ver Manifesto | — |
| Gerenciar home / sidebar / toolbar | Parcial | Só a home é editável (lib/ui/home/hub_tools.dart:381-429) | Sidebar e toolbar: baixo valor |
| Senhas: app, rede, hide list, trocar senha | Parcial | App e servidores usam a biometria/PIN do aparelho (lib/ui/settings_page.dart:63, 77) | Proteger a lista de ocultos (ver Operações) |
| Backup e restauração das configurações; sincronização remota | Tem | lib/ui/settings_page.dart:100-112; lib/ui/settings_sections.dart:452 | — |
| Apps: backup antes de desinstalar, pasta de backup, limpar pastas | Tem | lib/ui/settings_sections.dart:348-364 | — |
| Apps: backup de dados e instalação automática (root) | Não se aplica | Só com root | — |
| Downloads: desativar o interceptador, multithread | Falta | Não há interceptador nem multithread | Baixo valor |
| Janelas padrão | Parcial | Ver Operações | — |
| Ativar lixeira | Tem | lib/ui/settings_page.dart:56 | — |
| Extensões tratadas como documento | Falta | A lista de tipos é fixa (lib/core/file_kinds.dart) | Baixo valor |
| Checar atualização automaticamente | Tem | lib/ui/settings_page.dart:138 | — |
| Servidor FTP: fechar ao sair, porta, raiz, conta, charset | Parcial | Porta e senha (lib/ui/settings_sections.dart:420-513) | Raiz, usuário e charset (ver Rede) |
| AP aleatório / AP do sistema (Sender) | Falta | Só funciona na mesma rede Wi-Fi | Depende do hotspot do Sender |
| Editor: fonte, quebra, números de linha | Tem | lib/ui/settings_sections.dart:384-401 | — |
| Editor: cursor, pinça para zoom, espaços, auto-indentar, tab, auto-capitalizar, barra de símbolos, limite do realce, auto-save, reabrir último, orientação | Parcial | Só as três opções acima | Tamanho do tab / espaços, barra de símbolos e auto-save. O resto tem baixo valor |
| Player: legendas, velocidade, toque duplo, fim do vídeo, gestos, retomar, decodificador | Tem | lib/ui/settings_sections.dart:187-264. O Nexa tem mais opções que o ES | — |
| Privacidade, sobre, QQ, ICP, anúncio personalizado, programa de experiência | Não se aplica | Conformidade chinesa e anúncios | — |

---

## Backlog priorizado

Itens Falta e Parcial agrupados em lotes de trabalho relacionado, na ordem de valor para o usuário. Tamanho: **S** até ~1 dia, **M** 2 a 4 dias, **L** uma semana ou mais.

### Lote 1: "Salvar no Nexa" (receber compartilhamento): M
- Filtros `SEND` e `SEND_MULTIPLE` `*/*` (activity-alias "Salvar no Nexa").
- `IncomingBridge`: ler `EXTRA_STREAM` (um URI ou uma lista) com a mesma validação de `isAcceptable` e `safeName`; transmitir sem copiar tudo antes para o cache (ou copiar com limite de espaço).
- Texto puro (`EXTRA_TEXT`) salvo como `.txt` (nome a partir de `EXTRA_SUBJECT` ou da data), com a opção "Abrir no editor" (cobre também `SEND text/*` → editor de notas). Se o texto for uma URL de mídia, oferecer "Tocar no player".
- Flutter: tela com a lista recebida, `pickFolder` com "Nova pasta", conflito de nome via `transferFlow`, progresso e snackbar "Salvo em…".

### Lote 2: "Abrir com Nexa": estação de transferência e visualizadores (`ACTION_VIEW`): M
- Filtros `VIEW` para APK, `image/*`, `video/*`, `audio/*`, `application/pdf`, e ampliar texto (`text/*`, xml, json, js) e compactados (bzip2, xz, cbz). Aceitar também `file://` só quando vier de fora, mantendo a regra anti-auto-abertura.
- Tela "estação de transferência" para `*/*` e APK: cartão (ícone, nome, tamanho, versão e se está instalado) com Instalar/Abrir, Compartilhar, Salvar em… (folder picker) e Detalhes.
- Texto: suporte a `EDIT` e gravar de volta no `content://` quando ele for gravável, em vez de só "Salvar cópia".
- Compactado recebido: perguntar onde extrair (hoje vai sempre para Download).
- Vídeo e áudio: tocar direto do URI, sem copiar arquivos grandes; `http(s)` e m3u8.
- Interruptor "Mostrar a estação de transferência" nas Configurações.

### Lote 3: Nexa como seletor de arquivos (`GET_CONTENT` / `OPEN_DOCUMENT`): M
- Activity ou modo de seleção para `GET_CONTENT` (com `type` e `EXTRA_ALLOW_MULTIPLE`), reusando `pickFiles`/navegador e devolvendo `content://` do FileProvider com permissão de leitura e `ClipData`.
- Ampliar `file_paths.xml` para todos os volumes.
- Extensão opcional (L, à parte): DocumentsProvider para `OPEN_DOCUMENT`, `CREATE_DOCUMENT` e `OPEN_DOCUMENT_TREE`, expondo também os servidores salvos.

### Lote 4: Compartilhar para o Remetente do próprio Nexa: S
- Segundo alvo de `SEND`, "Enviar com Nexa (aparelho próximo)", que abre `NearbyPage(paths:)` com os arquivos recebidos.
- "Enviar para aparelho" também no menu de um item (`showEntryMenu`).
- Compartilhar pastas: expandir em arquivos, com limite e aviso, no `shareEntries`.

### Lote 5: Notificações e mídia em segundo plano: L
- Notificação de progresso das tarefas (copiar, mover, extrair, baixar, enviar), com Cancelar, e serviço em primeiro plano para cópias longas.
- MediaSession para o áudio: notificação, tela de bloqueio, botões do fone, mini-player no app.
- Notificação do servidor FTP ligado, com Desligar.

### Lote 6: Player de música completo: M
- Repetir, aleatório, fila global ("Tocar" e "Adicionar à fila" no menu de seleção).
- Playlists salvas (criar, renomear, adicionar, remover); filtro de tamanho mínimo.
- "Definir como toque, alarme ou notificação" (`RingtoneManager` + `WRITE_SETTINGS`).

### Lote 7: Visualizador de imagens e galeria: M
- No visualizador: girar e salvar, excluir (lixeira), detalhes/EXIF, "Definir como", slideshow com intervalo, tira de miniaturas.
- Fotos e Vídeos agrupados por pasta (álbuns).

### Lote 8: Visualizador de compactados: M
- Navegação por pastas dentro do arquivo, seleção com "Extrair selecionados para…", abrir um item sem extrair tudo, charset dos nomes.
- "Ver conteúdo" do APK.
- Leitura de .bz2/.xz soltos, zst, multivolume; criação de tar.gz.

### Lote 9: Seleção, renomear e organização: S
- Inverter seleção.
- Renomear em lote: token "nome original", formato de zeros e troca de extensão.
- Favoritar arquivos (não só pastas); fixar pasta no topo.
- Histórico de pastas visitadas, com Limpar e "só pastas".
- Senha/biometria para "Itens ocultos".
- Janelas padrão ao iniciar.

### Lote 10: Editor de texto avançado: M
- Regex e palavra inteira em localizar/substituir; "Ir para a linha"; info do documento.
- Detectar e reabrir em outro encoding (Latin-1, UTF-16), preservando o encoding ao salvar.
- Auto-save, tamanho do tab / espaços, barra de símbolos.

### Lote 11: Clientes de rede: M
- FTPS (implícito e explícito), modo passivo/ativo e encoding no FTP.
- SFTP com chave privada.
- Domínio e anônimo no SMB.
- Renomear no servidor remoto (todos os backends).
- Servidor FTP: escolher a pasta raiz e modo só leitura.

### Lote 12: Nuvens adicionais: L
- OneDrive (Microsoft Graph) e Dropbox via OAuth, no mesmo `RemoteFs`.
- Link de compartilhamento (Drive, URL pré-assinada do S3).

### Lote 13: Remetente avançado: M
- Histórico de enviados e recebidos (abrir a pasta, apagar o registro).
- Hotspot local (`LocalOnlyHotspot`) com QR para quando não houver Wi-Fi em comum. **Adiado:** exige pedir NEARBY_WIFI_DEVICES (13+) ou localização ligada (até o 12) em tempo de execução, o SSID/senha são aleatórios e o hotspot só existe enquanto o app segura a reserva (sem internet para quem conecta); o hotspot do sistema já resolve (os dois aparelhos ficam na mesma rede e o Remetente funciona).
- "Compartilhar o Nexa": servir o próprio APK pela página Wi-Fi.

### Lote 14: Análise e limpeza extra: M
- Smart select dos duplicados com critério (mais novo, mais antigo, caminho curto ou longo).
- Imagens semelhantes (hash perceptual).
- Filtro por tipo e por pasta de origem em "Recentes"; interruptor para esconder Recentes na home.
- Apps: seleção múltipla (backup e desinstalação em lote) e aba "Backups".
- Receiver de pacote removido oferecendo limpar os restos.

### Lote 15: Vídeo extra: S
- "Importar legenda…" a partir de qualquer arquivo.
- Editor: remover trecho do meio e texto gravado no vídeo.

### Lote 16: Downloader: S
- Nome do arquivo antes de baixar, "Baixar de novo", copiar a URL de origem.

### Lote 17: Integração extra com o launcher e a TV: S
- Atalhos estáticos (Análise, Limpeza, Enviar, Receber).
- `LEANBACK_LAUNCHER` + banner (se a navegação por D-pad funcionar).
- `VIEW` de pasta (`resource/folder`).

### Lote 18: Personalização e idioma: L
- Internacionalização: inglês feito; falta espanhol.
- Cor das pastas.
- Motor de busca web configurável.
- Itens de baixo valor, só se pedirem: sidebar e toolbar configuráveis, .xlsx/.pptx em branco, extensões de documento configuráveis, gestos desenhados, Chromecast, receptor DLNA, ADB para Android TV, ad junk, permissões sensíveis, multithread, interceptador de downloads, uso do SD na barra de status.
