import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Loads and caches [BitmapDescriptor] icons generated from `assets/map_logo.svg`.
class MapMarkerIconHelper {
  MapMarkerIconHelper._();

  static const String assetPath = 'assets/map_logo.svg';

  static final Map<String, BitmapDescriptor> _cache = {};
  static final Map<String, Future<BitmapDescriptor>> _inFlight = {};

  static Future<BitmapDescriptor> getPropertyMarkerIcon({
    bool selected = false,
    double size = 96,
  }) {
    final double effectiveSize = selected ? (size * 1.18) : size;
    final key = '${effectiveSize.round()}_$selected';

    final cached = _cache[key];
    if (cached != null) return Future.value(cached);

    return _inFlight[key] ??= _buildIcon(effectiveSize, selected).then((icon) {
      _cache[key] = icon;
      _inFlight.remove(key);
      return icon;
    }).catchError((_) {
      _inFlight.remove(key);
      return BitmapDescriptor.defaultMarkerWithHue(
        selected ? BitmapDescriptor.hueAzure : BitmapDescriptor.hueGreen,
      );
    });
  }

  static Future<BitmapDescriptor> _buildIcon(
    double targetSize,
    bool selected,
  ) async {
    final ui.Image? decoded = await _loadSvgAsImage(targetSize.round());
    if (decoded == null) {
      return BitmapDescriptor.defaultMarkerWithHue(
        selected ? BitmapDescriptor.hueAzure : BitmapDescriptor.hueGreen,
      );
    }

    final double aspect = decoded.width / decoded.height;
    final double imgHeight = targetSize;
    final double imgWidth = imgHeight * aspect;
    final double pad = selected ? 10.0 : 4.0;
    final double canvasW = imgWidth + pad * 2;
    final double canvasH = imgHeight + pad * 2;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    if (selected) {
      final center = Offset(canvasW / 2, canvasH / 2);
      final glowRadius = (imgWidth > imgHeight ? imgWidth : imgHeight) / 2 + 4;
      canvas.drawCircle(
        center,
        glowRadius,
        Paint()
          ..color = const Color(0xFF0A5C4A).withValues(alpha: 0.25)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
    }

    final src = Rect.fromLTWH(
      0,
      0,
      decoded.width.toDouble(),
      decoded.height.toDouble(),
    );
    final dst = Rect.fromLTWH(pad, pad, imgWidth, imgHeight);
    canvas.drawImageRect(
      decoded,
      src,
      dst,
      Paint()..filterQuality = FilterQuality.high,
    );

    final picture = recorder.endRecording();
    final finalImg = await picture.toImage(canvasW.ceil(), canvasH.ceil());
    final byteData = await finalImg.toByteData(format: ui.ImageByteFormat.png);
    decoded.dispose();
    finalImg.dispose();

    if (byteData == null) {
      return BitmapDescriptor.defaultMarkerWithHue(
        selected ? BitmapDescriptor.hueAzure : BitmapDescriptor.hueGreen,
      );
    }
    return BitmapDescriptor.bytes(byteData.buffer.asUint8List());
  }

  static Future<ui.Image?> _loadSvgAsImage(int targetHeight) async {
    try {
      final svgText = await rootBundle.loadString(assetPath);
      final match = RegExp(
        r'data:image/[^;]+;base64,([A-Za-z0-9+/=\r\n]+)',
      ).firstMatch(svgText);
      if (match != null) {
        final cleanBase64 = match.group(1)!.replaceAll(RegExp(r'\s+'), '');
        final Uint8List bytes = base64Decode(cleanBase64);
        final codec = await ui.instantiateImageCodec(
          bytes,
          targetHeight: targetHeight,
        );
        final frame = await codec.getNextFrame();
        codec.dispose();
        return frame.image;
      }
    } catch (_) {
      // Fallback to vector SVG rendering below
    }

    try {
      final PictureInfo pictureInfo =
          await vg.loadPicture(const SvgAssetLoader(assetPath), null);
      final double srcW = pictureInfo.size.width > 0 ? pictureInfo.size.width : 100;
      final double srcH = pictureInfo.size.height > 0 ? pictureInfo.size.height : 100;
      final double scale = targetHeight / srcH;
      final int outW = (srcW * scale).ceil().clamp(1, 512);
      final int outH = targetHeight.clamp(1, 512);

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.scale(scale, scale);
      canvas.drawPicture(pictureInfo.picture);
      final pic = recorder.endRecording();
      final img = await pic.toImage(outW, outH);
      pictureInfo.picture.dispose();
      return img;
    } catch (_) {
      return null;
    }
  }
}
