// Serviço de linguagem do TypeScript para um arquivo só, como o Acode: erros, avisos e sugestões.
(function () {
  var current = '/a.js', text = '', version = 0;
  var options = {
    allowJs: true, checkJs: true, noEmit: true, strict: false,
    target: ts.ScriptTarget.ES2024, module: ts.ModuleKind.ESNext, moduleResolution: ts.ModuleResolutionKind.Bundler,
    jsx: ts.JsxEmit.Preserve,
  };
  function lib(name) { return TS_LIBS[name.slice(1)]; }
  var host = {
    getCompilationSettings: function () { return options; },
    getScriptFileNames: function () { return [current]; },
    getScriptVersion: function (n) { return n === current ? String(version) : '1'; },
    getScriptSnapshot: function (n) {
      var t = n === current ? text : lib(n);
      return t === undefined ? undefined : ts.ScriptSnapshot.fromString(t);
    },
    getCurrentDirectory: function () { return '/'; },
    getDefaultLibFileName: function () { return '/lib.es2024.full.d.ts'; },
    fileExists: function (n) { return n === current || lib(n) !== undefined; },
    readFile: function (n) { return n === current ? text : lib(n); },
  };
  var service = ts.createLanguageService(host, ts.createDocumentRegistry());
  // Sem node_modules: "módulo não encontrado" seria falso alarme.
  var ignore = { 2307: 1, 2792: 1, 7016: 1 };

  window.tsCheck = function (name, source) {
    current = '/' + String(name).replace(/^.*[\\/]/, '');
    text = source;
    version++;
    var all = service.getSyntacticDiagnostics(current)
      .concat(service.getSemanticDiagnostics(current), service.getSuggestionDiagnostics(current));
    var file = service.getProgram().getSourceFile(current);
    var out = [];
    for (var i = 0; i < all.length && out.length < 200; i++) {
      var d = all[i];
      if (ignore[d.code]) continue;
      var pos = file.getLineAndCharacterOfPosition(d.start || 0);
      out.push({
        line: pos.line, col: pos.character, code: d.code, cat: d.category,
        msg: ts.flattenDiagnosticMessageText(d.messageText, '\n'),
      });
    }
    return out;
  };
})();
