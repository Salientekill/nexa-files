<p align="center">
  <img src="assets/icon/icon.png" width="112" alt="Ícone do Nexa Files">
</p>

<h1 align="center">Nexa Files</h1>

<p align="center">
  Gerenciador de arquivos moderno para <b>Android</b> e <b>Windows</b> — navegação, análise de espaço,
  limpeza, ZIP, visualizadores e transferência pela rede. 100% offline e de código aberto.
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
- **Editor de vídeo**: cortar trecho, silenciar, cortar/girar, ajustes, filtros, texto/desenho por cima, velocidade 0,5×–2× na exportação
- **PDF**: leitor com busca e modo noturno; juntar PDFs, extrair páginas e criar PDF a partir de fotos
- **Player com motor próprio (fvp/FFmpeg)**: MKV, AVI, áudio AC3/DTS, escolha de **faixa de áudio e de legenda embutida**; vídeo também no Windows
- **Renomear em lote**: numerar ("Viagem 01, 02…") ou localizar/substituir, com prévia e sem sobrescrever nada
- **Cofre com digital**: opcional; a chave fica no Keystore do Android e vale só para aquele cofre
- **Cofre criptografado**: selecione arquivos ou pastas › Mais › Mover para o cofre. AES-256 (CTR + HMAC-SHA256) com chave protegida por PBKDF2; tranca ao sair do app. Sem a senha não há recuperação
- ZIP: ver o conteúdo, extrair e compactar

**Rede**
- Transferir por Wi-Fi: abra o endereço/QR code no navegador do PC para baixar e enviar arquivos.
- Servidor FTP no celular: acesse as pastas pelo Explorador do Windows ou FileZilla (senha nova a cada início; use só em rede confiável).
  O endereço tem um código aleatório novo a cada início e o servidor desliga ao sair da tela
- **SFTP** (com verificação da identidade do servidor, como o OpenSSH), **WebDAV** (Nextcloud, ownCloud, NAS), FTP e SMB (**experimental**). Senhas nunca são salvas

**Visual**
- Material 3 com cores do papel de parede (Material You, Android 12+), tema claro/escuro
- Layout adaptável: barra inferior no celular, trilho lateral em telas largas e no Windows

## Instalação

Baixe na aba **[Releases](../../releases)**:

| Arquivo | Para |
|---|---|
| `NexaFiles-arm64.apk` | Celulares Android dos últimos ~8 anos (recomendado) |
| `NexaFiles-arm32.apk` | Celulares Android antigos |
| `NexaFiles-universal.apk` | Se não souber qual escolher |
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
git tag v1.0.0
git push origin v1.0.0
```

O workflow `.github/workflows/build.yml` testa, compila APKs e o pacote do Windows e cria a Release.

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

O Nexa Files não tem anúncios, rastreamento nem acesso à internet além do que você inicia
(transferência por Wi-Fi, servidor FTP, conexões SFTP/WebDAV/FTP/SMB e o Downloader).

---

Inspirado na experiência de gerenciadores clássicos como o ES File Explorer. Projeto independente,
sem relação com os donos dessa marca.
