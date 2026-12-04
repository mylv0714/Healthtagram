import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../coach/korean_count.dart';
import '../../data/app_store.dart';
import '../../data/body_store.dart';
import '../../models/body.dart';
import '../../theme/app_theme.dart';
import '../widgets/common.dart';
import 'body_photo.dart';

/// 같은 구도로 찍게 돕는 눈바디 카메라.
/// - 지난번 같은 자세 사진을 반투명하게 겹쳐 보여준다
/// - 셀프 타이머(3초/10초)는 코치 목소리로 "삼, 이, 일"
/// 찍은 사진의 임시 파일 경로를 돌려준다.
class BodyCameraScreen extends StatefulWidget {
  final BodyPose pose;
  const BodyCameraScreen({super.key, required this.pose});

  static Future<String?> open(BuildContext context, BodyPose pose) =>
      Navigator.push<String>(context, MaterialPageRoute(fullscreenDialog: true, builder: (_) => BodyCameraScreen(pose: pose)));

  @override
  State<BodyCameraScreen> createState() => _BodyCameraScreenState();
}

class _BodyCameraScreenState extends State<BodyCameraScreen> with WidgetsBindingObserver {
  List<CameraDescription> _cams = [];
  CameraController? _c;
  int _camIndex = 0;
  bool _ghost = true;
  int _timer = 0; // 0, 3, 10
  int? _countdown;
  bool _busy = false;
  String? _error;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _init();
  }

  Future<void> _init() async {
    try {
      _cams = await availableCameras();
      if (_cams.isEmpty) return setState(() => _error = '카메라를 찾을 수 없어요');
      final back = _cams.indexWhere((c) => c.lensDirection == CameraLensDirection.back);
      _camIndex = back < 0 ? 0 : back;
      await _open();
    } catch (e) {
      setState(() => _error = '카메라를 열 수 없어요. 카메라 권한을 확인해 주세요');
    }
  }

  Future<void> _open() async {
    final old = _c;
    _c = null;
    if (mounted) setState(() {});
    await old?.dispose();
    final c = CameraController(_cams[_camIndex], ResolutionPreset.high, enableAudio: false, imageFormatGroup: ImageFormatGroup.jpeg);
    try {
      await c.initialize();
      await c.lockCaptureOrientation(DeviceOrientation.portraitUp);
    } catch (e) {
      if (mounted) setState(() => _error = '카메라를 열 수 없어요. 카메라 권한을 확인해 주세요');
      return;
    }
    if (!mounted) {
      await c.dispose();
      return;
    }
    setState(() {
      _c = c;
      _error = null;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final c = _c;
    if (c == null || !c.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      c.dispose();
      _c = null;
    } else if (state == AppLifecycleState.resumed) {
      _open();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    _c?.dispose();
    super.dispose();
  }

  bool get _front => _cams.isNotEmpty && _cams[_camIndex].lensDirection == CameraLensDirection.front;

  void _shutter() {
    if (_busy || _countdown != null) return;
    if (_timer == 0) {
      _take();
      return;
    }
    setState(() => _countdown = _timer);
    AppStore.speaker.say(_timer <= 5 ? sinoCount(_timer) : '$_timer초');
    _tick = Timer.periodic(const Duration(seconds: 1), (t) {
      final n = (_countdown ?? 1) - 1;
      if (n <= 0) {
        t.cancel();
        setState(() => _countdown = null);
        _take();
      } else {
        setState(() => _countdown = n);
        if (n <= 3) AppStore.speaker.say(sinoCount(n));
      }
    });
  }

  Future<void> _take() async {
    final c = _c;
    if (c == null || !c.value.isInitialized || _busy) return;
    setState(() => _busy = true);
    HapticFeedback.mediumImpact();
    try {
      final x = await c.takePicture();
      if (mounted) Navigator.pop(context, x.path);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '사진을 찍지 못했어요';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = BodyStore.I.lastPhoto(widget.pose, before: DateTime.now());
    final lastLog = last == null ? null : BodyStore.I.logs.firstWhere((l) => l.photos.contains(last), orElse: () => BodyStore.I.logs.first);
    final c = _c;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Column(children: [
        // 상단 바
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Row(children: [
              RoundIcon(Icons.close_rounded, bg: Colors.white12, color: Colors.white, onTap: () => Navigator.pop(context)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${widget.pose.label} 사진', style: AppText.h3.copyWith(color: Colors.white)),
                  Text(last != null && _ghost ? '흐린 실루엣에 몸을 맞춰 주세요' : widget.pose.guide,
                      style: const TextStyle(fontSize: 12, color: Colors.white70, fontWeight: FontWeight.w600)),
                ]),
              ),
              if (last != null)
                _chip(_ghost ? '겹치기 켬' : '겹치기 끔', Icons.layers_rounded, _ghost, () => setState(() => _ghost = !_ghost)),
            ]),
          ),
        ),
        // 미리보기 (세로 3:4) + 지난 사진 겹치기 + 구도선 + 타이머 숫자
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: 3 / 4,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Stack(fit: StackFit.expand, children: [
                  if (c != null && c.value.isInitialized)
                    FittedBox(
                      fit: BoxFit.cover,
                      child: SizedBox(
                        width: c.value.previewSize?.height ?? 1080,
                        height: c.value.previewSize?.width ?? 1440,
                        child: CameraPreview(c),
                      ),
                    )
                  else
                    ColoredBox(
                      color: AppColors.surface,
                      child: Center(
                        child: _error != null
                            ? Padding(padding: const EdgeInsets.all(30), child: Text(_error!, textAlign: TextAlign.center, style: AppText.body))
                            : const CircularProgressIndicator(color: AppColors.lime),
                      ),
                    ),
                  if (_ghost && last != null && lastLog != null)
                    IgnorePointer(
                      child: Opacity(
                        opacity: 0.32,
                        child: Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.diagonal3Values(_front ? -1 : 1, 1, 1),
                          child: BodyPhotoView(lastLog, last, placeholder: const SizedBox()),
                        ),
                      ),
                    ),
                  IgnorePointer(child: CustomPaint(painter: _GuidePainter())),
                  if (_countdown != null)
                    Center(child: Text('$_countdown', style: AppText.num(140, weight: FontWeight.w900, color: Colors.white.withValues(alpha: 0.9)))),
                ]),
              ),
            ),
          ),
        ),
        // 하단 조작
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 14),
            child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (final t in const [0, 3, 10]) ...[
                  _chip(t == 0 ? '타이머 끔' : '$t초', Icons.timer_rounded, _timer == t, () => setState(() => _timer = t)),
                  if (t != 10) const SizedBox(width: 8),
                ],
              ]),
              const SizedBox(height: 16),
              Row(children: [
                const SizedBox(width: 56),
                const Spacer(),
                Pressable(
                  onTap: _shutter,
                  child: Container(
                    width: 78,
                    height: 78,
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 4)),
                    child: Container(decoration: BoxDecoration(shape: BoxShape.circle, color: _busy ? AppColors.dim : AppColors.lime)),
                  ),
                ),
                const Spacer(),
                if (_cams.length > 1)
                  RoundIcon(Icons.cameraswitch_rounded, size: 56, bg: Colors.white12, color: Colors.white, onTap: () {
                    _camIndex = (_camIndex + 1) % _cams.length;
                    _open();
                  })
                else
                  const SizedBox(width: 56),
              ]),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _chip(String t, IconData icon, bool on, VoidCallback onTap) => Pressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: on ? AppColors.lime : Colors.white12, borderRadius: BorderRadius.circular(100)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 15, color: on ? Colors.black : Colors.white),
            const SizedBox(width: 4),
            Text(t, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: on ? Colors.black : Colors.white)),
          ]),
        ),
      );
}

class _GuidePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..strokeWidth = 1.2;
    // 가운데 세로선
    _dashed(canvas, Offset(size.width / 2, 0), Offset(size.width / 2, size.height), p);
    // 머리 위·발 아래 기준선
    for (final y in [size.height * 0.08, size.height * 0.94]) {
      _dashed(canvas, Offset(size.width * 0.2, y), Offset(size.width * 0.8, y), p);
    }
  }

  void _dashed(Canvas c, Offset a, Offset b, Paint p) {
    const dash = 8.0, gap = 6.0;
    final total = (b - a).distance;
    final dir = (b - a) / total;
    for (var d = 0.0; d < total; d += dash + gap) {
      c.drawLine(a + dir * d, a + dir * (d + dash).clamp(0, total), p);
    }
  }

  @override
  bool shouldRepaint(_GuidePainter old) => false;
}
