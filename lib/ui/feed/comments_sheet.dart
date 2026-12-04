import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/community.dart';
import '../../models/social.dart';
import '../../theme/app_theme.dart';
import '../profile/user_screen.dart';
import '../widgets/common.dart';

/// 댓글 시트: 목록 + 아래 입력창. 내 댓글·내 게시물의 댓글은 길게 눌러 삭제.
Future<void> commentsSheet(BuildContext context, Post post) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => _Comments(post: post),
  );
}

class _Comments extends StatefulWidget {
  final Post post;
  const _Comments({required this.post});
  @override
  State<_Comments> createState() => _CommentsState();
}

class _CommentsState extends State<_Comments> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  List<Comment>? _items;
  String? _error;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final l = await Community.I.commentsOf(widget.post.id);
      if (mounted) setState(() => _items = l);
    } catch (e) {
      if (mounted) setState(() => _error = '댓글을 불러오지 못했어요');
    }
  }

  Future<void> _send() async {
    final text = _input.text;
    if (text.trim().isEmpty || _sending) return;
    setState(() => _sending = true);
    final (c, err) = await Community.I.addComment(widget.post.id, text);
    if (!mounted) return;
    setState(() {
      _sending = false;
      if (c != null) {
        _items = [...?_items, c];
        _input.clear();
      }
    });
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    HapticFeedback.lightImpact();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  bool _canDelete(Comment c) => c.user.id == Community.I.uid || widget.post.user.id == Community.I.uid;

  Future<void> _delete(Comment c) async {
    HapticFeedback.mediumImpact();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: AppColors.surface2,
        title: const Text('댓글 삭제', style: AppText.h2),
        content: Text('이 댓글을 지울까요?', style: AppText.body.copyWith(color: AppColors.sub)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('취소', style: TextStyle(color: AppColors.sub))),
          TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('삭제', style: TextStyle(color: AppColors.fire, fontWeight: FontWeight.w800))),
        ],
      ),
    );
    if (ok != true) return;
    final err = await Community.I.deleteComment(c);
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    } else {
      setState(() => _items = _items?.where((x) => x.id != c.id).toList());
    }
  }

  String _ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return '방금';
    if (d.inHours < 1) return '${d.inMinutes}분';
    if (d.inDays < 1) return '${d.inHours}시간';
    if (d.inDays < 7) return '${d.inDays}일';
    return '${t.month}/${t.day}';
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    // 키보드가 올라와도 상태 표시줄 아래에서 멈추게
    final height = (mq.size.height * 0.72).clamp(0.0, mq.size.height - mq.viewInsets.bottom - mq.padding.top - 12);
    final items = _items;
    return Padding(
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: SizedBox(
        height: height,
        child: Column(children: [
          const SheetHandle(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Row(children: [
              const Text('댓글', style: AppText.h2),
              const SizedBox(width: 6),
              if (items != null) Text('${items.length}', style: AppText.num(16, color: AppColors.sub)),
            ]),
          ),
          const Divider(height: 1, color: AppColors.line),
          Expanded(
            child: items == null
                ? Center(child: _error != null ? Text(_error!, style: AppText.caption) : const CircularProgressIndicator(color: AppColors.lime))
                : items.isEmpty
                    ? const Center(
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Text('💬', style: TextStyle(fontSize: 32)),
                          SizedBox(height: 6),
                          Text('첫 댓글을 남겨 보세요', style: AppText.h3),
                          SizedBox(height: 2),
                          Text('응원 한마디가 다음 운동을 만들어요', style: AppText.caption),
                        ]),
                      )
                    : ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                        itemCount: items.length,
                        itemBuilder: (_, i) {
                          final c = items[i];
                          return GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onLongPress: _canDelete(c) ? () => _delete(c) : null,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                GestureDetector(
                                  onTap: () => Navigator.push(context, UserScreen.route(c.user)),
                                  child: GradientAvatar(c.user, size: 34),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Row(children: [
                                      Text(c.user.name, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
                                      if (c.user.id == widget.post.user.id) ...[
                                        const SizedBox(width: 4),
                                        const Text('작성자', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.lime)),
                                      ],
                                      const SizedBox(width: 6),
                                      Text(_ago(c.createdAt), style: AppText.caption.copyWith(fontSize: 12)),
                                    ]),
                                    const SizedBox(height: 2),
                                    Text(c.body, style: const TextStyle(fontSize: 14, height: 1.45)),
                                  ]),
                                ),
                              ]),
                            ),
                          );
                        },
                      ),
          ),
          const Divider(height: 1, color: AppColors.line),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    maxLength: 300,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    decoration: const InputDecoration(hintText: '응원 한마디…', counterText: '', isDense: true),
                  ),
                ),
                const SizedBox(width: 6),
                ListenableBuilder(
                  listenable: _input,
                  builder: (_, _) {
                    final on = _input.text.trim().isNotEmpty && !_sending;
                    return RoundIcon(Icons.arrow_upward_rounded, size: 42, bg: on ? AppColors.lime : AppColors.surface2, color: on ? Colors.black : AppColors.dim, onTap: on ? _send : null);
                  },
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
