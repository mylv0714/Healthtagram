/// 카운트용 고유어 수사 (하나, 둘, 셋 …)
String nativeCount(int n) {
  if (n <= 0) return '영';
  if (n >= 100) return '$n';
  const ones = ['', '하나', '둘', '셋', '넷', '다섯', '여섯', '일곱', '여덟', '아홉'];
  const tens = ['', '열', '스물', '서른', '마흔', '쉰', '예순', '일흔', '여든', '아흔'];
  final t = n ~/ 10, o = n % 10;
  if (t == 2 && o == 0) return '스물';
  return '${tens[t]}${ones[o]}';
}

/// "세 개", "두 개" 처럼 단위 앞에 오는 관형형
String nativeCountAdj(int n) {
  const m = {1: '한', 2: '두', 3: '세', 4: '네', 20: '스무'};
  if (m.containsKey(n)) return m[n]!;
  if (n > 10 && n < 100 && m.containsKey(n % 10)) {
    return nativeCount(n - n % 10) + m[n % 10]!;
  }
  return nativeCount(n);
}

String kgText(double kg) => kg == kg.roundToDouble() ? kg.toInt().toString() : kg.toStringAsFixed(1);

/// 카운트다운용 한자어 수사 (삼, 이, 일) — 횟수(하나, 둘)와 헷갈리지 않게
String sinoCount(int n) => const {1: '일', 2: '이', 3: '삼', 4: '사', 5: '오'}[n] ?? '$n';
