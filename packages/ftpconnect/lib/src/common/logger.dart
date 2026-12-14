class Logger {
  final bool isEnabled;

  const Logger({this.isEnabled = false});

  void log(String pMessage) {
    if (isEnabled) _printLog(pMessage);
  }

  void _printLog(String pMessage) {
    // ignore: avoid_print
    print('[${DateTime.now().toString()}] $pMessage');
  }
}
