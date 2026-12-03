import 'package:flutter/material.dart';

import '../../data/backend.dart';
import '../../data/checkins.dart';
import '../../data/cloud_sync.dart';
import '../../data/community.dart';
import '../../models/social.dart';
import '../../theme/app_theme.dart';
import '../widgets/common.dart';

/// 로그인 / 가입. 성공하면 true 를 반환하며 닫힌다.
class AuthScreen extends StatefulWidget {
  final bool startWithSignUp;
  const AuthScreen({super.key, this.startWithSignUp = true});

  static Route<bool> route({bool signUp = true}) => MaterialPageRoute(builder: (_) => AuthScreen(startWithSignUp: signUp));

  /// 로그인돼 있으면 바로 true, 아니면 로그인 화면을 띄운다
  static Future<bool> ensure(BuildContext context) async {
    if (Backend.I.signedIn) return true;
    final ok = await Navigator.push(context, route(signUp: !Backend.I.needsProfile));
    return ok == true;
  }

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  late bool _signUp = widget.startWithSignUp;
  final _email = TextEditingController();
  final _pw = TextEditingController();
  final _nick = TextEditingController();
  bool _busy = false;
  bool _showPw = false;
  String? _error;

  bool get _profileOnly => Backend.I.needsProfile;

  @override
  void dispose() {
    _email.dispose();
    _pw.dispose();
    _nick.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final b = Backend.I;
    String? err;
    if (_profileOnly) {
      err = await b.createProfile(_nick.text);
    } else if (_signUp) {
      if (!_email.text.contains('@')) {
        err = '이메일을 확인해 주세요';
      } else if (_pw.text.length < 6) {
        err = '비밀번호는 6자 이상으로 정해 주세요';
      } else {
        err = await b.signUp(_email.text, _pw.text, _nick.text);
      }
    } else {
      err = await b.signIn(_email.text, _pw.text);
    }
    if (!mounted) return;
    if (err == null && b.signedIn) {
      // 로그인 후: 서버 데이터 불러오기 + 출석 기록 합치기
      Community.I.refresh();
      CheckIns.I.syncWithServer();
      final messenger = ScaffoldMessenger.of(context);
      CloudSync.I.syncAll().then((r) {
        if (r != null && (r.downloaded > 0 || r.libraryRestored)) {
          messenger.showSnackBar(SnackBar(
            content: Text(r.downloaded > 0 ? '백업해 둔 운동 기록 ${r.downloaded}개를 불러왔어요' : '백업해 둔 종목·루틴·설정을 불러왔어요'),
          ));
        }
      });
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _busy = false;
      _error = err ?? (b.needsProfile ? null : '로그인하지 못했어요');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(leading: IconButton(onPressed: () => Navigator.pop(context, false), icon: const Icon(Icons.close_rounded))),
      body: ListenableBuilder(
        listenable: Backend.I,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
          children: [
            Row(children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(gradient: AppGradients.lime, borderRadius: BorderRadius.circular(13)),
                child: const Icon(Icons.bolt_rounded, color: Colors.black, size: 30),
              ),
              const SizedBox(width: 10),
              RichText(
                text: const TextSpan(
                  style: TextStyle(fontFamily: 'Pretendard', fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: -1.2, color: AppColors.text),
                  children: [TextSpan(text: 'health'), TextSpan(text: 'tagram', style: TextStyle(color: AppColors.lime))],
                ),
              ),
            ]),
            const SizedBox(height: 22),
            Text(
              _profileOnly ? '닉네임을 정해 주세요' : (_signUp ? '같이 운동할 사람들이\n기다리고 있어요' : '다시 만나서 반가워요'),
              style: AppText.h1,
            ),
            const SizedBox(height: 8),
            Text(
              _profileOnly ? '피드와 크루에서 이 이름으로 보여요' : '오운완을 자랑하고, 크루와 출석을 인증해요.\n운동 기록은 로그인하지 않아도 기기에 저장돼요.',
              style: AppText.body.copyWith(color: AppColors.sub),
            ),
            const SizedBox(height: 28),
            if (!_profileOnly) ...[
              _field(_email, '이메일', Icons.alternate_email_rounded, keyboard: TextInputType.emailAddress),
              const SizedBox(height: 12),
              _field(
                _pw,
                '비밀번호 (6자 이상)',
                Icons.lock_outline_rounded,
                obscure: !_showPw,
                suffix: IconButton(
                  onPressed: () => setState(() => _showPw = !_showPw),
                  icon: Icon(_showPw ? Icons.visibility_off_rounded : Icons.visibility_rounded, color: AppColors.dim, size: 20),
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (_signUp || _profileOnly) _field(_nick, '닉네임 (2~16자)', Icons.badge_outlined),
            AnimatedSize(
              duration: const Duration(milliseconds: 180),
              child: _error == null
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Row(children: [
                        const Icon(Icons.error_outline_rounded, color: AppColors.fire, size: 18),
                        const SizedBox(width: 6),
                        Expanded(child: Text(_error!, style: const TextStyle(color: AppColors.fire, fontWeight: FontWeight.w600, fontSize: 13.5))),
                      ]),
                    ),
            ),
            const SizedBox(height: 24),
            PrimaryButton(
              _busy ? '잠시만요…' : (_profileOnly ? '시작하기' : (_signUp ? '가입하고 시작하기' : '로그인')),
              icon: _busy ? null : Icons.arrow_forward_rounded,
              gradient: AppGradients.lime,
              onTap: _busy ? null : _submit,
            ),
            if (!_profileOnly) ...[
              const SizedBox(height: 14),
              Center(
                child: TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                            _signUp = !_signUp;
                            _error = null;
                          }),
                  child: Text(
                    _signUp ? '이미 계정이 있어요 · 로그인' : '처음이에요 · 가입하기',
                    style: const TextStyle(color: AppColors.sub, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ] else ...[
              const SizedBox(height: 14),
              Center(
                child: TextButton(
                  onPressed: () async {
                    await Backend.I.signOut();
                    if (context.mounted) Navigator.pop(context, false);
                  },
                  child: const Text('다른 계정으로 로그인', style: TextStyle(color: AppColors.sub, fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _field(TextEditingController c, String hint, IconData icon, {bool obscure = false, TextInputType? keyboard, Widget? suffix}) {
    return TextField(
      controller: c,
      obscureText: obscure,
      keyboardType: keyboard,
      autocorrect: false,
      onChanged: (_) => _error == null ? null : setState(() => _error = null),
      onSubmitted: (_) => _submit(),
      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: AppColors.dim, fontWeight: FontWeight.w600),
        prefixIcon: Icon(icon, color: AppColors.sub, size: 20),
        suffixIcon: suffix,
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(vertical: 18),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      ),
    );
  }
}

/// 로그인하지 않았을 때 커뮤니티 탭에 보여주는 안내
class SignInPrompt extends StatelessWidget {
  final String title;
  final String desc;
  final String emoji;
  const SignInPrompt({super.key, required this.title, required this.desc, this.emoji = '👋'});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Card2(
        padding: const EdgeInsets.fromLTRB(22, 28, 22, 22),
        child: Column(children: [
          Text(emoji, style: const TextStyle(fontSize: 44)),
          const SizedBox(height: 12),
          Text(title, style: AppText.h2, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(desc, style: AppText.caption.copyWith(height: 1.5, fontSize: 13), textAlign: TextAlign.center),
          const SizedBox(height: 20),
          PrimaryButton(
            Backend.I.needsProfile ? '닉네임 정하기' : '가입하고 시작하기',
            icon: Icons.arrow_forward_rounded,
            height: 52,
            gradient: AppGradients.lime,
            onTap: () => AuthScreen.ensure(context),
          ),
          if (!Backend.I.needsProfile)
            TextButton(
              onPressed: () => Navigator.push(context, AuthScreen.route(signUp: false)),
              child: const Text('이미 계정이 있어요 · 로그인', style: TextStyle(color: AppColors.sub, fontWeight: FontWeight.w700)),
            ),
        ]),
      ),
    );
  }
}

/// 아바타 색 고르기 (프로필 편집)
class PalettePicker extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  const PalettePicker({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      for (var i = 0; i < avatarPalettes.length; i++) ...[
        Pressable(
          onTap: () => onChanged(i),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: avatarPalettes[i], begin: Alignment.topLeft, end: Alignment.bottomRight),
              border: Border.all(color: value == i ? AppColors.text : Colors.transparent, width: 2.5),
            ),
          ),
        ),
        const SizedBox(width: 10),
      ],
    ]);
  }
}
