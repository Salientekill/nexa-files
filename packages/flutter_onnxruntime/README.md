Cópia de [flutter_onnxruntime 1.10.0](https://pub.dev/packages/flutter_onnxruntime) (MIT, MASIC AI), só Android, Windows e Linux.

Mudança em relação ao original: no Android o ONNX Runtime é carregado no primeiro uso, e não ao abrir o app. Assim o
`libonnxruntime.so` (28 MB) fica fora do APK e é baixado só por quem usar a foto com IA (`lib/core/photo_ai.dart`).

Ao trocar a versão do ONNX Runtime em `android/build.gradle`, atualize também `_engines` em `photo_ai.dart`.
