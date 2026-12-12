import 'package:re_highlight/languages/bash.dart';
import 'package:re_highlight/languages/c.dart';
import 'package:re_highlight/languages/cpp.dart';
import 'package:re_highlight/languages/csharp.dart';
import 'package:re_highlight/languages/css.dart';
import 'package:re_highlight/languages/dart.dart';
import 'package:re_highlight/languages/dockerfile.dart';
import 'package:re_highlight/languages/dos.dart';
import 'package:re_highlight/languages/go.dart';
import 'package:re_highlight/languages/gradle.dart';
import 'package:re_highlight/languages/ini.dart';
import 'package:re_highlight/languages/java.dart';
import 'package:re_highlight/languages/javascript.dart';
import 'package:re_highlight/languages/json.dart';
import 'package:re_highlight/languages/kotlin.dart';
import 'package:re_highlight/languages/lua.dart';
import 'package:re_highlight/languages/markdown.dart';
import 'package:re_highlight/languages/php.dart';
import 'package:re_highlight/languages/powershell.dart';
import 'package:re_highlight/languages/properties.dart';
import 'package:re_highlight/languages/python.dart';
import 'package:re_highlight/languages/ruby.dart';
import 'package:re_highlight/languages/rust.dart';
import 'package:re_highlight/languages/scss.dart';
import 'package:re_highlight/languages/smali.dart';
import 'package:re_highlight/languages/sql.dart';
import 'package:re_highlight/languages/swift.dart';
import 'package:re_highlight/languages/typescript.dart';
import 'package:re_highlight/languages/xml.dart';
import 'package:re_highlight/languages/yaml.dart';
import 'package:re_highlight/re_highlight.dart';

/// Linguagem para destacar a sintaxe, pela extensão. null = texto puro (sem custo de análise).
/// shortcut: ~30 linguagens comuns importadas uma a uma (importar todas as 197 pesaria no APK).
(String, Mode)? languageFor(String ext) => switch (ext) {
  'dart' => ('Dart', langDart),
  'json' || 'jsonc' || 'arb' => ('JSON', langJson),
  'py' || 'pyw' => ('Python', langPython),
  'js' || 'mjs' || 'cjs' || 'jsx' => ('JavaScript', langJavascript),
  'ts' || 'tsx' => ('TypeScript', langTypescript),
  'kt' || 'kts' => ('Kotlin', langKotlin),
  'java' => ('Java', langJava),
  'html' || 'htm' || 'xml' || 'svg' || 'xaml' || 'plist' => ('XML/HTML', langXml),
  'css' => ('CSS', langCss),
  'scss' || 'sass' => ('SCSS', langScss),
  'c' || 'h' => ('C', langC),
  'cpp' || 'cc' || 'cxx' || 'hpp' || 'ino' => ('C++', langCpp),
  'cs' => ('C#', langCsharp),
  'go' => ('Go', langGo),
  'rs' => ('Rust', langRust),
  'php' => ('PHP', langPhp),
  'rb' => ('Ruby', langRuby),
  'swift' => ('Swift', langSwift),
  'sql' => ('SQL', langSql),
  'yaml' || 'yml' => ('YAML', langYaml),
  'md' || 'markdown' => ('Markdown', langMarkdown),
  'sh' || 'bash' || 'zsh' => ('Shell', langBash),
  'ini' || 'toml' || 'cfg' || 'conf' => ('INI/TOML', langIni),
  'properties' || 'env' => ('Properties', langProperties),
  'dockerfile' => ('Dockerfile', langDockerfile),
  'lua' => ('Lua', langLua),
  'ps1' || 'psm1' => ('PowerShell', langPowershell),
  'gradle' => ('Gradle', langGradle),
  'bat' || 'cmd' => ('Batch', langDos),
  'smali' => ('Smali', langSmali),
  _ => null,
};
