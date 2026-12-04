import 'dart:io';

import 'package:flutter/material.dart';

import '../../data/cloud_sync.dart';
import '../../models/body.dart';
import '../../theme/app_theme.dart';

/// 눈바디 사진 1장. 기기에 없으면 백업에서 내려받아 보여준다.
class BodyPhotoView extends StatelessWidget {
  final BodyLog log;
  final BodyPhoto? photo;
  final BoxFit fit;
  final int? cacheWidth;
  final Widget? placeholder;
  const BodyPhotoView(this.log, this.photo, {super.key, this.fit = BoxFit.cover, this.cacheWidth, this.placeholder});

  @override
  Widget build(BuildContext context) {
    final ph = photo;
    final empty = placeholder ?? const ColoredBox(color: AppColors.surface2, child: Center(child: Icon(Icons.accessibility_new_rounded, color: AppColors.dim)));
    if (ph == null) return empty;
    if (ph.local != null && File(ph.local!).existsSync()) {
      return Image.file(File(ph.local!), fit: fit, cacheWidth: cacheWidth, gaplessPlayback: true, errorBuilder: (_, _, _) => empty);
    }
    return FutureBuilder<File?>(
      future: CloudSync.I.ensureLocal(log, ph),
      builder: (_, snap) {
        final f = snap.data;
        if (f == null) {
          return snap.connectionState == ConnectionState.done
              ? empty
              : const ColoredBox(color: AppColors.surface2, child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.dim))));
        }
        return Image.file(f, fit: fit, cacheWidth: cacheWidth, gaplessPlayback: true);
      },
    );
  }
}
