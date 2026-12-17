<p align="center">
  <img src="assets/icon/icon.png" width="112" alt="Ícone do Nexa Files">
</p>

<h1 align="center">Nexa Files</h1>

<p align="center">
  Gerenciador de arquivos moderno para <b>Android</b> e <b>Windows</b> — navegação, análise de espaço,
  limpeza, ZIP, visualizadores e transferência pela rede. 100% offline, sem anúncios nem rastreamento. Código-fonte disponível para consulta (uso comercial proibido — veja Licença).
</p>

---

## Recursos

**Página inicial (estilo ES File Explorer)**
- Biblioteca (Fotos, Vídeos, Documentos, Música, Apps), cartões de armazenamento e análise
- Grade de ferramentas: Limpeza, Nuvem, ZIP, Enviar, Editor, Lixeira, Downloader, Ver no PC, Cofre e Todas
- Recentes em linha do tempo agrupados por pasta, Favoritos e menu lateral (Locais, Biblioteca, Rede, Ferramentas)
- Downloader: baixa de um link para Downloads com progresso

**Arquivos**
- Navegação com abas, trilha de pastas clicável, lista ou grade com miniaturas
- Copiar, recortar, colar (com escolha em conflitos: manter os dois, substituir ou pular), renomear, excluir
- Progresso em segundo plano com cancelamento; mover entre volumes (interno ↔ cartão SD) copia e apaga com segurança
- Lixeira própria: tudo que é excluído pode ser restaurado
- **Comparar pastas** (ex.: fotos do celular × backup no cartão SD ou no PC): o que só existe de cada lado, o que mudou e, se quiser, conferência byte a byte; copia o que falta sem substituir nem apagar nada
- Busca na pasta (instantânea) e em todas as subpastas
- Favoritos, acesso rápido (Downloads, Câmera, Documentos…), arquivos ocultos opcionais
- Compartilhar, abrir com outro app, detalhes (tamanho de pastas calculado)

**Análise e limpeza**
- Mapa de espaço (treemap): blocos proporcionais ao tamanho, coloridos por tipo; toque para entrar nas pastas
- Categorias: imagens, vídeos, áudio, documentos, APKs, compactados
- Arquivos grandes e duplicados (SHA-256). A remoção de duplicados mantém sempre a cópia mais antiga
  e nunca toca em pastas de projeto (`.git`, `node_modules`…)
- Limpeza: miniaturas em cache, temporários/logs e instaladores APK, com revisão antes de apagar

**Apps (Android)**
- Gerenciador de apps: busca, ordenação por nome/tamanho/atualização, apps do sistema opcionais
- Backup do APK para `Download/Nexa Files Apps` (apps divididos viram `.apks`, instaláveis com SAI)
- Compartilhar APK, abrir, desinstalar e atalho para os detalhes do app no sistema

**Recentes**
- Arquivos alterados nos últimos 7 dias, sem o ruído de pastas ocultas e dados internos de apps

**Visualizadores**
- Galeria com zoom e deslize entre as fotos da pasta
- Editor de texto (até 2 MB) com aviso de alterações não salvas
- **Player de vídeo estilo MX Player** (Android): arrastar para avançar/voltar, brilho (lado esquerdo) e volume (lado direito), toque duplo ±10 s, pinça para zoom, velocidade 0,5×–3×, travar controles, modos Ajustar/Preencher/Esticar, legendas .srt/.vtt automáticas, continua de onde parou, próximo vídeo da pasta, giro automático e **janela flutuante** (também ao apertar Home)
- **Stream por link**: MP4, HLS (.m3u8/IPTV), DASH e rádios online (Ferramentas › Stream)
- Player de música com playlist da pasta, anterior/próxima e reprodução em segundo plano
- Tema **preto puro (OLED)** para economizar bateria
- **7z, RAR, TAR e GZ**: criar 7z (LZMA2, AES-256) e TAR, abrir/extrair 7z, RAR, TAR, .tar.gz e GZ
- **Verificar integridade**: MD5, SHA-1 e SHA-256 nos detalhes do arquivo, com comparação de hash colado
- **Editor de código**: destaque de sintaxe (~30 linguagens), números de linha, localizar/substituir, desfazer/refazer
- **Markdown** com pré-visualização
- **Editor de imagem**: cortar, girar, ajustes, filtros, desfoque, desenho, texto e emojis
- **Foto com IA**: tirar o fundo (transparente, cor, desfocado ou outra foto) e apagar objetos, tudo no aparelho; opcional, baixado só por quem usar e removível depois
- **Fundo verde** no editor com linha do tempo (Android): acha a cor sozinho e põe cor, foto ou vídeo atrás, com prévia ao vivo
- **Criar vídeo com linha do tempo** (Android): vários vídeos e fotos, dividir, aparar, reordenar arrastando, velocidade, volume, 11 transições, texto/desenho/emoji por trecho, músicas que abaixam quando há som no vídeo, formatos 9:16, 16:9, 1:1 e 4:5, desfazer/refazer
- **Editor de vídeo**: cortar trecho, silenciar, cortar/girar, ajustes, filtros, texto/desenho por cima, velocidade 0,5×–2× na exportação
- **PDF**: leitor com busca e modo noturno; juntar PDFs, extrair páginas e criar PDF a partir de fotos
- **Player com motor próprio (fvp/FFmpeg)**: MKV, AVI, áudio AC3/DTS, escolha de **faixa de áudio e de legenda embutida**; vídeo também no Windows
- **Renomear em lote**: numerar ("Viagem 01, 02…") ou localizar/substituir, com prévia e sem sobrescrever nada
- **Cofre com digital**: opcional; a chave fica no Keystore do Android e vale só para aquele cofre
- **Cofre criptografado**: selecione arquivos ou pastas › Mais › Mover para o cofre. AES-256 (CTR + HMAC-SHA256) com chave protegida por PBKDF2; tranca ao sair do app. Sem a senha não há recuperação
- ZIP: ver o conteúdo, extrair e compactar

**Rede**
- **Enviar e receber por código curto**, mesmo longe e em redes diferentes, cifrado de ponta a ponta (protocolo do Magic Wormhole)
- Vídeos, músicas e imagens da nuvem e dos servidores **abrem sem baixar**
- Transferir por Wi-Fi: abra o endereço/QR code no navegador do PC para baixar e enviar arquivos.
- Servidor FTP no celular: acesse as pastas pelo Explorador do Windows ou FileZilla (senha nova a cada início; use só em rede confiável).
  O endereço tem um código aleatório novo a cada início e o servidor desliga ao sair da tela
- **SFTP** (com verificação da identidade do servidor, como o OpenSSH; abre na pasta do usuário), **WebDAV** (Nextcloud, ownCloud, Yandex Disk, pCloud, Koofr, 4shared), **S3** (Amazon S3, Cloudflare R2, Backblaze B2, Wasabi, MinIO), **Google Drive** (login com a conta Google; Documentos, Planilhas e Apresentações baixam como Office), FTP e SMB (**experimental**). A senha fica no cofre criptografado do sistema, nunca no arquivo de configurações
- **Procurar na rede**: acha PCs, NAS e servidores (SMB, SFTP, FTP) e cadastra com um toque
- **Sincronizar pastas** com o servidor (enviar, baixar ou os dois): copia só o que falta, nunca apaga nem sobrescreve
- **Backup automático**: pastas do aparelho enviadas sozinhas a cada 6 h, diário ou semanal, opcionalmente só no Wi-Fi
- **Enviar para aparelho**: celular ↔ celular ou celular ↔ PC com o Nexa na mesma rede; quem recebe confirma cada envio
- **Transmitir para TV** (DLNA): vídeos, músicas e fotos para Samsung, LG, Sony e outras, com controle remoto na tela

**Mais recursos**
- **Navegação como no ZArchiver**: `..` no topo e seletor de caminho; sobe até `/storage/emulated` (pastas 0 e 999 dos apps duplicados da Xiaomi)
- **Pastas com emblema** (câmera no DCIM, nota em Música…) e ícone do app nas pastas de apps; lista, lista compacta, grade e grade grande
- **Análise completa** pelo "%" ao lado do caminho: rosca por tipo, recentes, lixo, duplicados, grandes, redundantes, pastas de apps e lixeira
- **Miniaturas** de vídeo, capa de música e ícone de APK (com versão e se já está instalado); barra de "já assistido" nos vídeos
- **Janelas** (abas) com prévia, reabertas ao iniciar; **Copiar/Mover para…**, **Selecionar intervalo**, **Abrir como…**, **Atalho na tela inicial**
- **Player no nível do MX**: sincronizar legenda e áudio, estilo da legenda, equalizador e volume até 200%, cores do vídeo, timer, repetir trecho A-B, capturar quadro, tocar em segundo plano, decodificador HW/SW
- **Vídeo para GIF**, juntar vídeos e música de fundo, editor de documentos do Word (.docx)
- **Caixa de ferramentas** por categoria com "Minhas ferramentas" editáveis
- **Limpeza automática** (cache, miniaturas, lixeira antiga) e restos de apps desinstalados
- **Bloquear o app** com digital/PIN e **backup das configurações**

**Visual**
- Material 3 com cores do papel de parede (Material You, Android 12+), tema claro/escuro
- Layout adaptável: barra inferior no celular, trilho lateral em telas largas e no Windows

## Instalação

Baixe na aba **[Releases](../../releases)**:

| Arquivo | Para |
|---|---|
| `NexaFiles-arm64.apk` | Celulares Android dos últimos ~8 anos (recomendado) |
| `NexaFiles-arm32.apk` | Celulares Android antigos |
| `NexaFiles-universal.apk` | Se não souber qual escolher (celulares e tablets ARM) |
| `NexaFiles-x86_64.apk` | Chromebooks e emuladores com processador Intel/AMD |
| `NexaFiles-Linux-x64.tar.gz` | Linux 64 bits (experimental) — extraia e rode `./nexa_files`; precisa de GTK 3, libsecret e GStreamer |
| `NexaFiles-Windows-x64.zip` | Windows 10/11 — extraia e rode `nexa_files.exe` |

No Android, permita "instalar apps desconhecidos" para o navegador/gerenciador que abriu o APK.
Na primeira abertura o app pede **Acesso a todos os arquivos**, necessário para um gerenciador de arquivos
funcionar em todas as pastas.

## Compilar

Requisitos: [Flutter](https://docs.flutter.dev/get-started/install) 3.50+, JDK 17, Android SDK; para Windows,
Visual Studio com "Desenvolvimento para desktop com C++" e o **Modo de Desenvolvedor** do Windows ligado.

```bash
flutter pub get
flutter test
flutter build apk --release            # build/app/outputs/flutter-apk/app-release.apk
flutter build windows --release        # build/windows/x64/runner/Release/
```

### Assinatura do APK

Para que cada versão nova instale **por cima** da anterior, todas precisam ser assinadas com a mesma chave.

- **Local:** crie `android/key.properties` (já ignorado pelo git):
  ```properties
  storeFile=C:/caminho/para/nexa-files-release.jks
  storePassword=...
  keyAlias=nexa
  keyPassword=...
  ```
- **GitHub Actions:** cadastre em *Settings → Secrets and variables → Actions*:
  - `ANDROID_KEYSTORE_BASE64` — o `.jks` em base64 (`base64 -w0 nexa-files-release.jks`)
  - `ANDROID_KEYSTORE_PASSWORD` — a senha

Sem a chave, o APK é assinado com a chave de debug: instala normalmente, mas não atualiza uma versão anterior.

### Publicar uma versão

```bash
bash release.sh          # 1.10.0 -> 1.11.0
bash release.sh --major  # 1.10.0 -> 2.0.0
bash release.sh --fix    # 1.10.0 -> 1.10.1
bash release.sh --dry    # só mostra o que faria (combina com os outros)
```

As notas saem dos commits `feat:` e `fix:`; para escrever à mão, crie `notas/vX.Y.Z.md` antes. A tag só é criada se
`.github/workflows/build.yml` passar no `main`; depois ele compila os pacotes e cria a Release.

## Estrutura

```
lib/
  core/       lógica sem interface: arquivos, cópia/movimentação, lixeira, análise, ZIP, configurações
  network/    servidores Wi-Fi e FTP, clientes SFTP/WebDAV/FTP/SMB
  ui/         telas (início, arquivos, análise, rede, visualizadores, configurações)
android/      código nativo mínimo (volumes, espaço livre, reindexação de mídia)
test/         testes do núcleo
legacy/       app Python original (Storage Analyzer PRO), mantido como referência
```

## Privacidade

O Nexa Files não tem anúncios nem rastreamento, e nada sai do aparelho sem você pedir:
só há rede no que você inicia (transferência por Wi-Fi, servidor FTP, enviar para aparelho,
enviar por código, baixar o modelo da foto com IA, transmitir para TV, servidores SFTP/WebDAV/S3/FTP/SMB, Google Drive, backup automático, pesquisa na web e o Downloader).
A exceção é a busca por versão nova no GitHub ao abrir o app, que dá para desligar nas Configurações.
Detalhes na [Política de Privacidade](https://salientekill.github.io/nexa-files/privacidade.html).

---

Inspirado na experiência de gerenciadores clássicos como o ES File Explorer. Projeto independente,
sem relação com os donos dessa marca.

## Licença

Copyright (c) 2026 Salientekill. O código é distribuído sob a
[PolyForm Noncommercial 1.0.0](LICENSE.md): você pode ler, estudar, compilar e modificar para uso
**pessoal e não comercial**. É proibido qualquer uso comercial — vender, cobrar, exibir anúncios,
publicar em lojas para lucrar ou incluir em produto/serviço pago — sem autorização por escrito do autor.

O nome "Nexa Files", o ícone e a identidade visual não estão incluídos na licença: veja
[TRADEMARKS.md](TRADEMARKS.md). Cópias e versões modificadas não podem ser publicadas em lojas de
aplicativos com esse nome ou ícone.

As bibliotecas de terceiros usadas pelo app continuam sob as licenças delas.
