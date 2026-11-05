/// 非同期の処理を同時に1つだけ走らせる門番
///
/// 保存の途中で次の操作を受け付けると、古い状態をもとに二重に書き込んでしまいます。
/// 走っている間に来た [run] は、待たせずに捨てます。
class SingleFlight {
  bool _running = false;

  Future<void> run(Future<void> Function() action) async {
    if (_running) return;
    _running = true;
    try {
      await action();
    } finally {
      _running = false;
    }
  }
}
