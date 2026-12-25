import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final phoneProvider = Provider((ref) => const Phone());

/// Ciò che si chiede ad Android. Vedi `MainActivity.kt`.
class Phone {
  const Phone();

  static const _channel = MethodChannel('defpresenter/android');

  /// Il nome che si vede sul PC.
  Future<String> name() async =>
      await _channel.invokeMethod<String>('deviceName') ?? 'Telefono';

  Future<void> keepScreenOn(bool on) =>
      _channel.invokeMethod('keepScreenOn', on);

  /// Il permesso di parlare con il PC in Wi-Fi. Serve da Android 17: senza,
  /// collegarsi non dà un errore ma aspetta e basta.
  Future<bool> hasLocalNetwork() async =>
      await _channel.invokeMethod<bool>('hasLocalNetwork') ?? false;

  Future<bool> askLocalNetwork() async =>
      await _channel.invokeMethod<bool>('askLocalNetwork') ?? false;

  Future<void> openAppSettings() => _channel.invokeMethod('openAppSettings');

  /// Dove scaricare un aggiornamento: è l'unica cartella che Android può
  /// leggere per installarlo.
  Future<Directory> updateFolder() async =>
      Directory((await _channel.invokeMethod<String>('updateFolder'))!);

  /// Dove tenere gli sfondi che arrivano dal PC.
  Future<Directory> mediaFolder() async =>
      Directory((await _channel.invokeMethod<String>('mediaFolder'))!);

  /// Apre l'installazione di Android, che chiede conferma.
  Future<void> installUpdate(File file) =>
      _channel.invokeMethod('installUpdate', file.path);
}
