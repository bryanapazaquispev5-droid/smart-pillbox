import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa_onnx;

/// Offline neural Spanish voice powered by sherpa_onnx (Piper es_MX-claude-high).
class OfflineVoiceService {
  OfflineVoiceService._();
  static final instance = OfflineVoiceService._();

  final AudioPlayer _player = AudioPlayer();
  sherpa_onnx.OfflineTts? _tts;
  Future<void>? _initFuture;
  bool get isReady => _tts != null;

  Future<void> initialize() => _initFuture ??= _doInitialize();

  Future<void> _doInitialize() async {
    try {
      sherpa_onnx.initBindings();
      final docsDir = await getApplicationDocumentsDirectory();
      final ttsRoot = Directory('${docsDir.path}/tts_v1');

      final modelPath = await _ensureAssetCopied(
        'assets/tts/es_MX-claude-high.onnx',
        '${ttsRoot.path}/es_MX-claude-high.onnx',
      );
      final tokensPath = await _ensureAssetCopied(
        'assets/tts/tokens.txt',
        '${ttsRoot.path}/tokens.txt',
      );
      final dataDir = await _ensureEspeakDataCopied(ttsRoot.path);

      final config = sherpa_onnx.OfflineTtsConfig(
        model: sherpa_onnx.OfflineTtsModelConfig(
          vits: sherpa_onnx.OfflineTtsVitsModelConfig(
            model: modelPath,
            tokens: tokensPath,
            dataDir: dataDir,
          ),
          numThreads: 2,
          provider: 'cpu',
        ),
      );
      _tts = sherpa_onnx.OfflineTts(config);
    } catch (error) {
      debugPrint('OfflineVoiceService init failed: $error');
    }
  }

  Future<String> _ensureAssetCopied(String assetKey, String destPath) async {
    final file = File(destPath);
    if (await file.exists()) return destPath;
    await file.parent.create(recursive: true);
    final data = await rootBundle.load(assetKey);
    await file.writeAsBytes(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      flush: true,
    );
    return destPath;
  }

  Future<String> _ensureEspeakDataCopied(String rootPath) async {
    final dataDir = '$rootPath/espeak-ng-data';
    final marker = File('$dataDir/.ready');
    if (await marker.exists()) return dataDir;

    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    const prefix = 'assets/tts/espeak-ng-data/';
    final keys = manifest.listAssets().where((k) => k.startsWith(prefix));
    for (final key in keys) {
      final rel = key.substring(prefix.length);
      await _ensureAssetCopied(key, '$dataDir/$rel');
    }
    await marker.parent.create(recursive: true);
    await marker.writeAsString('ok');
    return dataDir;
  }

  Future<bool> speak(
    String text, {
    required VoidCallback onStart,
    required VoidCallback onDone,
  }) async {
    await initialize();
    final tts = _tts;
    if (tts == null) return false;

    try {
      await _player.stop();
      final audio = tts.generate(text: text, sid: 0, speed: 1.02);
      if (audio.samples.isEmpty) return false;

      final tmpDir = await getTemporaryDirectory();
      final wavFile = File('${tmpDir.path}/lia_voice.wav');
      await wavFile.writeAsBytes(
        _encodeWavPcm16(audio.samples, audio.sampleRate),
        flush: true,
      );

      onStart();
      unawaited(
        _player.onPlayerComplete.first.then((_) => onDone()).catchError((_) {
          onDone();
        }),
      );
      await _player.play(DeviceFileSource(wavFile.path));
      return true;
    } catch (error) {
      debugPrint('OfflineVoiceService speak failed: $error');
      onDone();
      return false;
    }
  }

  Future<void> stop() async {
    try {
      await _player.stop();
    } catch (_) {}
  }

  Uint8List _encodeWavPcm16(Float32List samples, int sampleRate) {
    final dataSize = samples.length * 2;
    final bytes = ByteData(44 + dataSize);
    bytes.setUint32(0, 0x52494646, Endian.big); // RIFF
    bytes.setUint32(4, 36 + dataSize, Endian.little);
    bytes.setUint32(8, 0x57415645, Endian.big); // WAVE
    bytes.setUint32(12, 0x666d7420, Endian.big); // fmt
    bytes.setUint32(16, 16, Endian.little);
    bytes.setUint16(20, 1, Endian.little); // PCM
    bytes.setUint16(22, 1, Endian.little); // mono
    bytes.setUint32(24, sampleRate, Endian.little);
    bytes.setUint32(28, sampleRate * 2, Endian.little);
    bytes.setUint16(32, 2, Endian.little);
    bytes.setUint16(34, 16, Endian.little);
    bytes.setUint32(36, 0x64617461, Endian.big); // data
    bytes.setUint32(40, dataSize, Endian.little);
    for (var i = 0; i < samples.length; i++) {
      final s = (samples[i].clamp(-1.0, 1.0) * 32767.0).round();
      bytes.setInt16(44 + i * 2, s, Endian.little);
    }
    return bytes.buffer.asUint8List();
  }
}
