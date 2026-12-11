"""Healthtagram 보이스 팩 생성기.

edge-tts(신경망 음성)로 고정 문구를 녹음하고, ffmpeg로
무음 제거 → 저역 컷 → 발음 대역 강조 → 컴프레서 → 피크 정규화 후 ogg로 저장한다.
usage: python gen.py <out_dir(assets/voice)>
"""
import asyncio
import json
import os
import re
import subprocess
import sys
import tempfile

import edge_tts
import imageio_ffmpeg

FF = imageio_ffmpeg.get_ffmpeg_exe()
OUT = sys.argv[1]

ONES = ['', '하나', '둘', '셋', '넷', '다섯', '여섯', '일곱', '여덟', '아홉']
TENS = ['', '열', '스물', '서른', '마흔', '쉰', '예순']


def native(n):
    t, o = divmod(n, 10)
    if t == 2 and o == 0:
        return '스물'
    return TENS[t] + ONES[o]


def rest_text(s):
    if s >= 60 and s % 60 == 0:
        return f'{s // 60}분'
    if s > 60:
        return f'{s // 60}분 {s % 60}초'
    return f'{s}초'


phrases = []
phrases += [native(n) for n in range(1, 61)]
phrases += ['삼', '이', '일', '시작']
phrases += [f'휴식 {rest_text(s)}' for s in range(15, 301, 15)]
phrases += ['30초', '10초', '운동 끝', '휴식 끝', '일시정지', '계속', '휴식 30초 추가', '휴식 10초 감소']
phrases += [f'목표 {n}' for n in range(1, 61)]
phrases += [f'{n}세트' for n in range(1, 11)]
# 뒤에만 추가한다 (기존 클립 번호 유지)
phrases += ['신기록', '여유 몇 개였어요']
assert len(phrases) == len(set(phrases))

# 팩별 목소리/전달 스타일
PACKS = {
    # 묵직하고 힘 있는 남자 트레이너: 숫자를 끊어서 외침
    'power': dict(voice='ko-KR-InJoonNeural', rate='+6%', pitch='-6Hz', bang=True, presence=4),
    # 밝고 텐션 높은 여자 코치
    'hype': dict(voice='ko-KR-SunHiNeural', rate='+12%', pitch='+4Hz', bang=True, presence=3),
    # 차분하고 또렷한 남자 코치
    'calm': dict(voice='ko-KR-HyunsuMultilingualNeural', rate='-4%', pitch='-2Hz', bang=False, presence=2),
}

# 외침이 어색한 문장(설명형)은 마침표로
NO_BANG = re.compile(r'^(휴식|목표|일시정지|계속|운동 끝)')


def styled(text, bang):
    if text.endswith('요') and text.startswith('여유'):
        return text + '?'
    if not bang or NO_BANG.match(text):
        return text + '.'
    return text + '!'


def process(src, dst, presence):
    chain = ','.join([
        'silenceremove=start_periods=1:start_threshold=-42dB:start_silence=0.02',
        'areverse',
        'silenceremove=start_periods=1:start_threshold=-42dB:start_silence=0.06',
        'areverse',
        'highpass=f=90',
        f'equalizer=f=3200:t=q:w=1.2:g={presence}',
        'acompressor=threshold=-20dB:ratio=3.5:attack=4:release=60:makeup=2',
    ])
    tmp = dst + '.wav'
    subprocess.run([FF, '-y', '-v', 'error', '-i', src, '-af', chain, '-ac', '1', '-ar', '24000', tmp], check=True)
    # 피크 -1 dBFS 로 정규화
    r = subprocess.run([FF, '-i', tmp, '-af', 'volumedetect', '-f', 'null', '-'], capture_output=True, text=True)
    peak = float(re.search(r'max_volume: (-?[\d.]+) dB', r.stderr).group(1))
    gain = -1.0 - peak
    subprocess.run([FF, '-y', '-v', 'error', '-i', tmp, '-af', f'volume={gain}dB',
                    '-c:a', 'libvorbis', '-q:a', '4', dst], check=True)
    os.remove(tmp)


async def one(sem, pack, cfg, i, text, tmpdir):
    dst = os.path.join(OUT, pack, f'{i:03d}.ogg')
    if os.path.exists(dst):
        return
    async with sem:
        mp3 = os.path.join(tmpdir, f'{pack}_{i}.mp3')
        for attempt in range(4):
            try:
                await edge_tts.Communicate(styled(text, cfg['bang']), cfg['voice'], rate=cfg['rate'], pitch=cfg['pitch']).save(mp3)
                break
            except Exception as e:  # 네트워크 일시 오류 재시도
                if attempt == 3:
                    raise
                await asyncio.sleep(1.5)
        await asyncio.to_thread(process, mp3, dst, cfg['presence'])


async def main():
    sem = asyncio.Semaphore(6)
    with tempfile.TemporaryDirectory() as tmpdir:
        for pack, cfg in PACKS.items():
            os.makedirs(os.path.join(OUT, pack), exist_ok=True)
            await asyncio.gather(*[one(sem, pack, cfg, i, t, tmpdir) for i, t in enumerate(phrases)])
            print(pack, 'done')
    with open(os.path.join(OUT, 'manifest.json'), 'w', encoding='utf-8') as f:
        json.dump({'phrases': phrases, 'packs': list(PACKS)}, f, ensure_ascii=False)
    print(len(phrases), 'phrases')


asyncio.run(main())
