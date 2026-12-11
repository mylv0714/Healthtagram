import 'package:flutter_test/flutter_test.dart';
import 'package:healthtagram/models/social.dart';

Map<String, dynamic> meetupRow(DateTime at, {int joined = 1, int cap = 4}) => {
      'id': 'm1',
      'crew_id': null,
      'host': 'u1',
      'host_nickname': '짐친구',
      'host_palette': 2,
      'title': '하체 번개',
      'place': '강남',
      'starts_at': at.toUtc().toIso8601String(),
      'capacity': cap,
      'note': '',
      'joined_count': joined,
      'joined': false,
    };

void main() {
  test('번개 시각 표시: 오늘/내일/모레/날짜', () {
    final now = DateTime.now();
    DateTime at(int days) => DateTime(now.year, now.month, now.day + days, 19, 30);
    expect(Meetup.fromRow(meetupRow(at(0))).whenLabel, '오늘 19:30');
    expect(Meetup.fromRow(meetupRow(at(1))).whenLabel, '내일 19:30');
    expect(Meetup.fromRow(meetupRow(at(2))).whenLabel, '모레 19:30');
    expect(Meetup.fromRow(meetupRow(at(5))).whenLabel, matches(RegExp(r'^\d+/\d+ \([월화수목금토일]\) 19:30$')));
  });

  test('번개 정원·남은 자리', () {
    final soon = DateTime.now().add(const Duration(hours: 2));
    final m = Meetup.fromRow(meetupRow(soon, joined: 3, cap: 4));
    expect(m.full, isFalse);
    expect(m.left, 1);
    expect(m.started, isFalse);
    expect(Meetup.fromRow(meetupRow(soon, joined: 4, cap: 4)).full, isTrue);
  });

  test('번개 출석 인원', () {
    final m = Meetup.fromRow({...meetupRow(DateTime.now().subtract(const Duration(minutes: 10)), joined: 3), 'attended_count': 2});
    expect(m.started, isTrue);
    expect(m.attendedCount, 2);
    expect(Meetup.fromRow(meetupRow(DateTime.now())).attendedCount, 0);
  });

  test('알림 문장과 종류', () {
    Notice n(String kind, String body) => Notice.fromRow({
          'id': 'n1',
          'kind': kind,
          'actor': 'u2',
          'profiles': {'nickname': '짐친구', 'palette': 1},
          'body': body,
          'read': false,
          'created_at': DateTime.now().toUtc().toIso8601String(),
        });
    expect(n('comment', '폼 좋다').text, '님이 댓글을 남겼어요: 폼 좋다');
    expect(n('reaction', 'muscle').text, contains('💪'));
    expect(n('meetup_join', '하체 번개').kind, NoticeKind.meetupJoin);
    expect(n('meetup_new', '하체 번개').text, contains('하체 번개'));
    expect(n('follow', '').actor!.name, '짐친구');
  });
}
