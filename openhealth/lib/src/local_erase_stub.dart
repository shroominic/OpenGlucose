Future<bool> finishPendingLocalErase() async => false;

Future<void> requestLocalErase() =>
    throw UnsupportedError('Local erase requires an installed app.');
