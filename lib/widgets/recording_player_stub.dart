import 'dart:typed_data';
import 'package:flutter/material.dart';

/// Platform-agnostic controller for playing recorded node audio/video bytes.
class RecordingMediaPlayer {
  Future<Widget?> play({
    required Uint8List bytes,
    required bool isVideo,
    VoidCallback? onEnded,
  }) async {
    return null;
  }

  void stop() {}
  void dispose() {}
}
