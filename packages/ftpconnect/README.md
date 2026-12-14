Cópia de [ftpconnect 3.0.0](https://pub.dev/packages/ftpconnect) (MIT, Salim Lachdhaf), só a parte de FTP.

Mudanças em relação ao original:

- `onBadCertificate`: o original aceita qualquer certificado no FTPS/FTPES; aqui quem usa decide, e o padrão é recusar.
- comandos com quebra de linha são recusados; apagar uma pasta não entra em links; nomes com `;` e `=` são lidos certo.
- sem o cliente SFTP (e sem a dependência dartssh2).

Voltar para o pacote do pub.dev quando ele permitir conferir o certificado.
