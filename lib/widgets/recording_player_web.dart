import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

/// Web media player using browser Blob URLs + HTML5 Audio/Video elements.
class RecordingMediaPlayer {
  web.HTMLMediaElement? _activeElement;
  String? _objectUrl;
  static int _viewSeq = 0;

  Future<Widget?> play({
    required Uint8List bytes,
    required bool isVideo,
    VoidCallback? onEnded,
  }) async {
    stop();
    final blob = web.Blob(
      [bytes.toJS].toJS,
      web.BlobPropertyBag(type: isVideo ? 'video/mp4' : 'audio/webm'),
    );
    final url = web.URL.createObjectURL(blob);
    _objectUrl = url;

    if (isVideo) {
      final video = web.document.createElement('video') as web.HTMLVideoElement
        ..src = url
        ..controls = true
        ..autoplay = true
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.backgroundColor = 'black';
      if (onEnded != null) {
        video.onended = ((web.Event _) => onEnded()).toJS;
      }
      _activeElement = video;
      final viewType = 'eg-rec-video-${_viewSeq++}';
      ui_web.platformViewRegistry.registerViewFactory(viewType, (int _) => video);
      return SizedBox(
        height: 180,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: HtmlElementView(viewType: viewType),
        ),
      );
    } else {
      final audio = web.document.createElement('audio') as web.HTMLAudioElement
        ..src = url
        ..autoplay = true;
      if (onEnded != null) {
        audio.onended = ((web.Event _) => onEnded()).toJS;
      }
      _activeElement = audio;
      await audio.play().toDart;
      return null;
    }
  }

  void stop() {
    _activeElement?.pause();
    _activeElement = null;
    if (_objectUrl != null) {
      web.URL.revokeObjectURL(_objectUrl!);
      _objectUrl = null;
    }
  }

  void dispose() {
    stop();
  }
}
