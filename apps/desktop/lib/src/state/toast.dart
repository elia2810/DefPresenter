import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Un avviso in basso.
@immutable
class ToastMessage {
  const ToastMessage(
    this.title,
    this.detail, {
    this.tag,
    this.stays = false,
    this.action,
    this.onAction,
  });

  final String title;
  final String? detail;

  /// Di cosa parla, per toglierlo quando il problema è risolto.
  final String? tag;

  /// Resta finché non lo si chiude.
  final bool stays;
  final String? action;
  final VoidCallback? onAction;
}

final toastProvider = NotifierProvider<ToastController, ToastMessage?>(
  ToastController.new,
);

class ToastController extends Notifier<ToastMessage?> {
  Timer? _timer;

  static const _duration = Duration(seconds: 7);

  @override
  ToastMessage? build() {
    ref.onDispose(() => _timer?.cancel());
    return null;
  }

  void show(String title, [String? detail]) =>
      display(ToastMessage(title, detail));

  void display(ToastMessage message) {
    _timer?.cancel();
    _timer = message.stays ? null : Timer(_duration, close);
    state = message;
  }

  void closeTagged(String tag) {
    if (state?.tag == tag) close();
  }

  void close() {
    _timer?.cancel();
    state = null;
  }

  /// Fa qualcosa e, se non riesce, lo dice. Restituisce `null` se è fallito.
  Future<T?> guard<T>(String failure, Future<T> Function() action) async {
    try {
      return await action();
    } on Object catch (error, stack) {
      debugPrintStack(label: '$failure: $error', stackTrace: stack);
      show(failure, '$error');
      return null;
    }
  }
}
