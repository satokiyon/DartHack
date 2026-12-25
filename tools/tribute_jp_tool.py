# Modified by NetHackJP contributor @satokiyon; latest change date: 2026-12-25.
#!/usr/bin/env python3
"""
NetHackJP dat/tribute_jp 品質検証・抽出・安全適用・自動整形ツール

使い方:
  python tools/tribute_jp_tool.py audit
  python tools/tribute_jp_tool.py validate [--strict]
  python tools/tribute_jp_tool.py extract --books 1-4 --out <path.json>
  python tools/tribute_jp_tool.py extract --books death --out <path.json>
  python tools/tribute_jp_tool.py apply --in <path.json> [--dry-run]
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
import unicodedata
from dataclasses import dataclass, field
from pathlib import Path
from typing import Dict, List, Optional, Tuple

REPO_ROOT = Path(__file__).resolve().parent.parent
EN_PATH = REPO_ROOT / "dat" / "tribute"
JP_PATH = REPO_ROOT / "dat" / "tribute_jp"
DO_NAME_PATH = REPO_ROOT / "src" / "do_name.c"

# 表示幅設定（80桁TTYのメニューウィンドウに余裕を持って収まる幅）
TARGET_WIDTH = 72
MAX_WIDTH = 74
DEATH_MAX_BYTES = 240  # src/files.c の BUFSZ=256 に対する安全マージン

# 日本語禁則文字
LINE_START_FORBIDDEN = set(
    "、。，．・：；？！゛゜´｀¨＾￣＿ヽヾゝゞ〃仝々〆〇ー―‐／"
    "’”）〕］｝〉》」』】°′″℃％‰"
    "ぁぃぅぇぉっゃゅょゎァィゥェォッャュョヮヵヶ"
    ",.!?:;)]}"
)
LINE_END_FORBIDDEN = set("（〔［｛〈《「『【‘“([{" )

# 誤訳・表記ブレ検出用の非推奨パターン（--strict / audit で警告）
# (regex, 説明)
DEPRECATED_PATTERNS: List[Tuple[str, str]] = [
    (r"素顔の時は", "sober の誤訳疑い（正: シラフの時は）"),
    (r"アストラル体", "astral plane の誤訳疑い（正: アストラル界）"),
    (r"／[^／\s]+／", "スラッシュ強調の残存（日本語として自然な表現へ）"),
    (r"魔法の色』", "タイトル表記ブレ（統一タイトルを確認）"),
    (r"ライト・ファンタスティック", "タイトル表記ブレ（統一タイトルを確認）"),
    (r"ザ・ラスト・ヒーロー", "タイトル表記ブレ（統一タイトルを確認）"),
]


def char_display_width(ch: str) -> int:
    """NetHackJP の tty_utf8_char_width() 相当の東アジア文字幅を返す。"""
    if ch == "\t":
        return 8
    cp = ord(ch)
    if cp < 0x20 or cp == 0x7F:
        return 0
    if cp < 0x80:
        return 1
    eaw = unicodedata.east_asian_width(ch)
    if eaw in ("F", "W"):
        return 2
    # NetHackJP の端末表示で全角扱いとなる曖昧幅記号（ダッシュ・三点リーダー・矢印等）
    if eaw == "A" and ch in "―…‥‘’“”※§¶†‡°′″℃←↑→↓↔⇒⇔∀∃∠⊥⌒∂∇≡≒≪≫√∽∝∵∫∬Å‰♯♭♪☆★○●◎◇◆□■△▲▽▼〒":
        return 2
    return 1


def str_display_width(text: str) -> int:
    """文字列の表示幅（半角換算桁数）を返す。"""
    return sum(char_display_width(ch) for ch in text)


def load_novel_titles() -> Tuple[List[str], Dict[str, str]]:
    """src/do_name.c から英語タイトル一覧と日英タイトル対応表を読み込む。"""
    content = DO_NAME_PATH.read_text(encoding="utf-8")

    def extract_array(array_name: str) -> List[str]:
        pattern = rf"static const char \*const {re.escape(array_name)}\[\]\s*=\s*\{{(.*?)\}};"
        m = re.search(pattern, content, re.DOTALL)
        if not m:
            raise RuntimeError(f"{DO_NAME_PATH} から {array_name}[] を抽出できませんでした")
        return re.findall(r'"((?:[^"\\]|\\.)*)"', m.group(1))

    en_titles = extract_array("sir_Terry_novels")
    jp_titles = extract_array("jp_sir_Terry_novels")
    if len(en_titles) != len(jp_titles):
        raise RuntimeError(
            f"sir_Terry_novels ({len(en_titles)}) と jp_sir_Terry_novels ({len(jp_titles)}) の要素数が一致しません"
        )
    mapping = {en.lower(): jp for en, jp in zip(en_titles, jp_titles)}
    return en_titles, mapping


def parse_title_directive(line: str) -> Tuple[str, int]:
    """'%title The Colour of Magic  (14)' -> ('The Colour of Magic', 14)"""
    rest = line[len("%title ") :].strip()
    m = re.match(r"^(.*?)\s*\((\d+)\)\s*$", rest)
    if not m:
        return rest, 0
    return re.sub(r"\s+", " ", m.group(1)).strip(), int(m.group(2))


@dataclass
class PassageRecord:
    global_id: int
    section: str  # "books" or "Death"
    book_index: int  # 1..41 (books), 42 (Death)
    title_en: str
    title_declared_count: int
    passage_num: int
    start_line_idx: int  # 0-based index of '%passage N' line
    body_start_idx: int  # 0-based index of first body line (after '%passage N')
    body_end_idx: int  # 0-based exclusive index of body lines (before next directive)
    leading_comments: List[str] = field(default_factory=list)
    inline_comments: List[Tuple[int, str]] = field(default_factory=list)
    raw_body_lines: List[str] = field(default_factory=list)  # 非コメント行のみ


def parse_tribute_file(path: Path) -> Tuple[List[str], List[PassageRecord]]:
    """tribute / tribute_jp ファイルを構造を保ったままパースする。"""
    lines = path.read_text(encoding="utf-8").splitlines()
    records: List[PassageRecord] = []

    section = ""
    title_en = ""
    title_count = 0
    book_index = 0
    pending_comments: List[str] = []

    i = 0
    n = len(lines)
    global_id = 0

    while i < n:
        line = lines[i]
        if line.startswith("%section "):
            section = line[len("%section ") :].strip()
            pending_comments = []
            i += 1
        elif line.startswith("%title "):
            title_en, title_count = parse_title_directive(line)
            book_index += 1
            pending_comments = []
            i += 1
        elif line.startswith("%passage "):
            global_id += 1
            p_num_str = line[len("%passage ") :].strip()
            p_num = int(p_num_str.split()[0])
            start_idx = i
            body_start = i + 1
            i += 1
            raw_body: List[str] = []
            inline_comments: List[Tuple[int, str]] = []
            while i < n:
                cur = lines[i]
                if cur.startswith("%"):
                    break
                if cur.startswith("#"):
                    # パッセージ内のコメント（Death section 等）は位置を記録して保持
                    inline_comments.append((i - body_start, cur))
                else:
                    raw_body.append(cur)
                i += 1
            # 末尾に付いた次パッセージ用のコメント（Death section で %e が省略されたケース）を分離
            body_end = i
            while body_end > body_start and lines[body_end - 1].startswith("#"):
                body_end -= 1
            # body_end 以降のコメントは inline_comments から除き、次の pending_comments に回す
            kept_inline: List[Tuple[int, str]] = []
            trailing_comments: List[str] = []
            for rel_idx, ctext in inline_comments:
                if body_start + rel_idx < body_end:
                    kept_inline.append((rel_idx, ctext))
                else:
                    trailing_comments.append(ctext)

            records.append(
                PassageRecord(
                    global_id=global_id,
                    section=section,
                    book_index=book_index,
                    title_en=title_en,
                    title_declared_count=title_count,
                    passage_num=p_num,
                    start_line_idx=start_idx,
                    body_start_idx=body_start,
                    body_end_idx=body_end,
                    leading_comments=pending_comments,
                    inline_comments=kept_inline,
                    raw_body_lines=raw_body,
                )
            )
            pending_comments = trailing_comments
        elif line.startswith("#"):
            pending_comments.append(line)
            i += 1
        else:
            # %e やその他行
            if line.startswith("%e"):
                pending_comments = []
            i += 1

    return lines, records


def split_attribution(body_lines: List[str]) -> Tuple[List[str], Optional[str]]:
    """小説パッセージの本文行と末尾の出典行（'  [...]'）を分離する。"""
    # 末尾の空行を除いて最後の非空行を確認
    idx = len(body_lines) - 1
    while idx >= 0 and body_lines[idx].strip() == "":
        idx -= 1
    if idx >= 0 and re.match(r"^\s*\[.*(?:テリー・プラチェット|Terry Pratchett).*\]\s*$", body_lines[idx]):
        attr = body_lines[idx]
        content = body_lines[:idx]
        while content and content[-1].strip() == "":
            content.pop()
        return content, attr
    return list(body_lines), None


def format_attribution(jp_title: str) -> str:
    """統一フォーマットの出典行を返す。"""
    return f"  [『{jp_title}』、テリー・プラチェット 著]"


def wrap_japanese_paragraph(text: str, target_width: int = TARGET_WIDTH, max_width: int = MAX_WIDTH) -> List[str]:
    """
    日本語段落を表示幅 target_width（上限 max_width）＋行頭/行末禁則処理付きで折り返す。
    先頭インデント（半角スペース）がある場合は維持する。
    """
    if not text:
        return [""]

    # 先頭インデントの保持（例: 引用や詩の字下げ）
    m = re.match(r"^( +)", text)
    indent = m.group(1) if m else ""
    body = text[len(indent) :]
    if not body:
        return [indent]

    lines: List[str] = []
    cur = indent
    cur_w = str_display_width(indent)

    i = 0
    n = len(body)
    while i < n:
        ch = body[i]
        ch_w = char_display_width(ch)

        # 英単語や連続ASCII語（[...] 含む）が途中で分断されないよう簡易トークン化
        if ch.isascii() and not ch.isspace() and ch not in ",.!?:;)]}":
            j = i + 1
            while j < n and body[j].isascii() and not body[j].isspace():
                j += 1
            token = body[i:j]
            tok_w = str_display_width(token)
            if cur.strip() and cur_w + tok_w > target_width and tok_w <= target_width - len(indent):
                lines.append(cur.rstrip())
                cur = indent + token
                cur_w = str_display_width(cur)
                i = j
                continue
            # そのまま追加
            cur += token
            cur_w += tok_w
            i = j
            continue

        # 連続する分離禁止文字（―― や ……）は 1 トークンとして扱う
        if ch in ("―", "…") and i + 1 < n and body[i + 1] == ch:
            j = i + 1
            while j < n and body[j] == ch:
                j += 1
            token = body[i:j]
            tok_w = str_display_width(token)
            if cur_w + tok_w <= target_width:
                cur += token
                cur_w += tok_w
                i = j
                continue
            # 収まらない場合は次行の先頭へ（―― は行頭 OK）
            if cur.strip():
                lines.append(cur.rstrip())
                cur = indent + token
                cur_w = str_display_width(cur)
                i = j
                continue

        # 通常の1文字追加判定
        if cur_w + ch_w <= target_width:
            cur += ch
            cur_w += ch_w
            i += 1
            continue

        # target_width を超える場合：行頭禁則文字なら上限 max_width までぶら下げ（追い込み）
        if ch in LINE_START_FORBIDDEN:
            # 連続する行頭禁則文字をまとめて取得
            j = i
            cluster = ""
            cluster_w = 0
            while j < n and body[j] in LINE_START_FORBIDDEN and not (
                body[j] in ("―", "…") and j + 1 < n and body[j + 1] == body[j]
            ):
                cluster += body[j]
                cluster_w += char_display_width(body[j])
                j += 1
            if cur_w + cluster_w <= max_width:
                cur += cluster
                cur_w += cluster_w
                i = j
                if i < n:
                    lines.append(cur.rstrip())
                    cur = indent
                    cur_w = str_display_width(indent)
                continue
            # ぶら下げできない場合は、直前の非禁則文字1文字（＋直前の行末禁則文字）ごと次行へ追い出す
            pushed = ""
            while len(cur) > len(indent) + 1 and cur[-1] in LINE_START_FORBIDDEN:
                pushed = cur[-1] + pushed
                cur = cur[:-1]
            if len(cur) > len(indent) + 1:
                pushed = cur[-1] + pushed
                cur = cur[:-1]
            while len(cur) > len(indent) and cur[-1] in LINE_END_FORBIDDEN:
                pushed = cur[-1] + pushed
                cur = cur[:-1]
            lines.append(cur.rstrip())
            cur = indent + pushed + cluster
            cur_w = str_display_width(cur)
            i = j
            continue

        # 行末禁則文字（開き括弧等）が末尾にある場合は次の行へ追い出す
        pushed = ""
        while len(cur) > len(indent) and cur[-1] in LINE_END_FORBIDDEN:
            pushed = cur[-1] + pushed
            cur = cur[:-1]

        lines.append(cur.rstrip())
        cur = indent + pushed + ("" if (not pushed and ch == " ") else ch)
        cur_w = str_display_width(cur)
        i += 1

    if cur.strip() or not lines:
        lines.append(cur.rstrip())
    return lines


def format_passage_body(
    paragraphs: List[str],
    section: str,
    jp_title: Optional[str],
    preserve_breaks: bool = False,
) -> List[str]:
    """パッセージ本文（段落リスト）を最終出力行リストへ整形する。"""
    if section.lower() == "death":
        # Death Quotes は必ず 1 行
        joined = "".join(p.strip() for p in paragraphs if p.strip())
        return [joined]

    out: List[str] = []
    for idx, para in enumerate(paragraphs):
        if para == "":
            out.append("")
            continue
        if preserve_breaks:
            for raw_line in para.splitlines():
                out.append(raw_line.rstrip())
        else:
            # 段落内の明示的改行をスペースでなくそのまま結合（日本語段落）
            wrapped = wrap_japanese_paragraph(para.strip() if not para.startswith("  ") else para.rstrip())
            out.extend(wrapped)
        if idx < len(paragraphs) - 1 and para != "" and paragraphs[idx + 1] != "":
            # paragraphs に空文字が含まれていない場合でも段落区切りを明示的に入れる仕様にはせず、
            # 呼び出し側が空行 "" を要素として渡すか、段落間に自動空行を入れる。
            pass

    # 末尾の余分な空行を整理し、出典行を付与
    while out and out[-1].strip() == "":
        out.pop()
    if jp_title is not None:
        out.append("")
        out.append(format_attribution(jp_title))
    return out


def parse_book_selector(selector: str) -> List[int]:
    """'1-4', '1,3,5', 'death', 'all' を book_index リスト (1..42) へ変換する。"""
    s = selector.strip().lower()
    if s == "all":
        return list(range(1, 43))
    if s == "death":
        return [42]
    result: List[int] = []
    for part in s.split(","):
        part = part.strip()
        if not part:
            continue
        if part == "death":
            result.append(42)
        elif "-" in part:
            a, b = part.split("-", 1)
            result.extend(range(int(a), int(b) + 1))
        else:
            result.append(int(part))
    return sorted(set(result))


def cmd_extract(args: argparse.Namespace) -> int:
    _, title_map = load_novel_titles()
    _, en_recs = parse_tribute_file(EN_PATH)
    _, jp_recs = parse_tribute_file(JP_PATH)

    if len(en_recs) != len(jp_recs):
        print(f"ERROR: パッセージ数不一致 EN={len(en_recs)}, JP={len(jp_recs)}", file=sys.stderr)
        return 1

    target_books = set(parse_book_selector(args.books))
    items = []
    for en_r, jp_r in zip(en_recs, jp_recs):
        if en_r.book_index not in target_books:
            continue
        en_content, _ = split_attribution(en_r.raw_body_lines)
        jp_content, jp_attr = split_attribution(jp_r.raw_body_lines)
        jp_title = title_map.get(en_r.title_en.lower())
        items.append(
            {
                "global_id": en_r.global_id,
                "section": en_r.section,
                "book_index": en_r.book_index,
                "title_en": en_r.title_en,
                "title_jp": jp_title,
                "passage_num": en_r.passage_num,
                "comments": en_r.leading_comments,
                "en_text": "\n".join(en_content),
                "current_jp_lines": jp_content,
                "current_attribution": jp_attr,
                "preserve_breaks": False,
                "revised_paragraphs": None,
            }
        )

    out_path = Path(args.out)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(json.dumps(items, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"抽出完了: {len(items)} 節 -> {out_path}")
    return 0


def cmd_apply(args: argparse.Namespace) -> int:
    _, title_map = load_novel_titles()
    jp_lines, jp_recs = parse_tribute_file(JP_PATH)
    rec_by_id: Dict[int, PassageRecord] = {r.global_id: r for r in jp_recs}

    in_path = Path(args.input)
    items = json.loads(in_path.read_text(encoding="utf-8"))

    # 適用対象を後ろの行から差し替える（行番号ズレ防止）
    replacements: List[Tuple[int, int, List[str], int]] = []
    for item in items:
        gid = int(item["global_id"])
        revised = item.get("revised_paragraphs")
        if revised is None:
            continue
        if gid not in rec_by_id:
            print(f"ERROR: global_id={gid} が見つかりません", file=sys.stderr)
            return 1
        rec = rec_by_id[gid]
        preserve = bool(item.get("preserve_breaks", False))

        # 文字列が渡された場合は空行区切りの段落配列に変換
        if isinstance(revised, str):
            raw_paras = revised.split("\n\n")
            paragraphs: List[str] = []
            for idx, p in enumerate(raw_paras):
                if idx > 0:
                    paragraphs.append("")
                paragraphs.append(p)
        else:
            # リストの場合は要素間に空行が無いならそのまま使う（空文字 "" を段落区切りとして扱う）
            paragraphs = list(revised)

        jp_title = title_map.get(rec.title_en.lower()) if rec.section.lower() == "books" else None
        new_body = format_passage_body(paragraphs, rec.section, jp_title, preserve_breaks=preserve)

        # パッセージ先頭にインラインコメント（Death section の # コメント）があれば維持
        if rec.inline_comments:
            prefix_comments = [ctext for rel_idx, ctext in rec.inline_comments if rel_idx == 0 or rel_idx < len(rec.inline_comments)]
            new_body = prefix_comments + new_body

        replacements.append((rec.body_start_idx, rec.body_end_idx, new_body, gid))

    replacements.sort(key=lambda x: x[0], reverse=True)
    updated_lines = list(jp_lines)
    for start_idx, end_idx, new_body, gid in replacements:
        updated_lines[start_idx:end_idx] = new_body

    if args.dry_run:
        print(f"[DRY-RUN] {len(replacements)} 節の更新をシミュレートしました（ファイル未変更）。")
        return 0

    JP_PATH.write_text("\n".join(updated_lines) + "\n", encoding="utf-8", newline="\n")
    print(f"適用完了: {len(replacements)} 節を {JP_PATH} に反映しました。")
    return 0


def run_checks(strict: bool = False) -> Tuple[List[str], List[str], Dict[str, int]]:
    """全 561 節に対する構造・表示幅・バイト長・出典・用語チェックを実行する。"""
    errors: List[str] = []
    warnings: List[str] = []
    stats: Dict[str, int] = {
        "total_passages": 0,
        "death_multiline": 0,
        "death_over_bytes": 0,
        "width_over": 0,
        "attr_mismatch": 0,
        "kinsoku_violations": 0,
        "halfwidth_punct": 0,
        "deprecated_hits": 0,
    }

    _, title_map = load_novel_titles()
    _, en_recs = parse_tribute_file(EN_PATH)
    _, jp_recs = parse_tribute_file(JP_PATH)

    stats["total_passages"] = len(jp_recs)

    if len(en_recs) != len(jp_recs):
        errors.append(f"パッセージ総数が不一致: EN={len(en_recs)}, JP={len(jp_recs)}")
        return errors, warnings, stats

    for en_r, jp_r in zip(en_recs, jp_recs):
        loc = f"ID={jp_r.global_id} ({jp_r.title_en} #{jp_r.passage_num})"
        if (
            en_r.section.lower() != jp_r.section.lower()
            or en_r.title_en.lower() != jp_r.title_en.lower()
            or en_r.passage_num != jp_r.passage_num
        ):
            errors.append(
                f"[構造不一致] {loc}: EN=({en_r.section}, {en_r.title_en}, {en_r.passage_num}) "
                f"vs JP=({jp_r.section}, {jp_r.title_en}, {jp_r.passage_num})"
            )

        non_empty = [l for l in jp_r.raw_body_lines if l.strip()]
        if not non_empty:
            errors.append(f"[空パッセージ] {loc}")
            continue

        if jp_r.section.lower() == "death":
            if len(non_empty) > 1:
                stats["death_multiline"] += 1
                errors.append(f"[Death複数行] {loc}: {len(non_empty)} 行あります（1行必須）")
            first_line = non_empty[0]
            b_len = len(first_line.encode("utf-8"))
            if b_len >= DEATH_MAX_BYTES:
                stats["death_over_bytes"] += 1
                errors.append(f"[Deathバイト超過] {loc}: {b_len} bytes (上限 < {DEATH_MAX_BYTES})")
        else:
            content_lines, attr = split_attribution(jp_r.raw_body_lines)
            expected_title = title_map.get(jp_r.title_en.lower())
            if expected_title:
                expected_attr = format_attribution(expected_title)
                if attr != expected_attr:
                    stats["attr_mismatch"] += 1
                    errors.append(f"[出典不一致] {loc}: 実際={attr!r} / 期待={expected_attr!r}")

            for l_idx, line in enumerate(content_lines, 1):
                if not line.strip():
                    continue
                w = str_display_width(line)
                if w > MAX_WIDTH:
                    stats["width_over"] += 1
                    errors.append(f"[幅超過] {loc} L{l_idx}: width={w} > {MAX_WIDTH}: {line}")

                stripped = line.lstrip()
                if stripped and stripped[0] in LINE_START_FORBIDDEN and not stripped.startswith("――"):
                    stats["kinsoku_violations"] += 1
                    msg = f"[行頭禁則] {loc} L{l_idx}: {line}"
                    if strict:
                        errors.append(msg)
                    else:
                        warnings.append(msg)

                # 半角句読点チェック（[...] や ... や英数字中のピリオドは除外）
                cleaned = re.sub(r"\.\.\.", "", line)
                cleaned = re.sub(r"[A-Za-z0-9]\.[A-Za-z0-9]", "", cleaned)
                if re.search(r"[!?]", cleaned) or re.search(r"[^\x00-\x7F]\.", cleaned):
                    stats["halfwidth_punct"] += 1
                    msg = f"[半角句読点] {loc} L{l_idx}: {line}"
                    if strict:
                        errors.append(msg)
                    else:
                        warnings.append(msg)

        full_text = "\n".join(jp_r.raw_body_lines)
        for pat, desc in DEPRECATED_PATTERNS:
            if re.search(pat, full_text):
                stats["deprecated_hits"] += 1
                msg = f"[非推奨表現] {loc}: {desc}"
                if strict:
                    errors.append(msg)
                else:
                    warnings.append(msg)

    return errors, warnings, stats


def cmd_audit(args: argparse.Namespace) -> int:
    errors, warnings, stats = run_checks(strict=False)
    print("=== dat/tribute_jp 品質監査レポート ===")
    for k, v in stats.items():
        print(f"  {k}: {v}")
    print(f"\nエラー件数: {len(errors)} / 警告件数: {len(warnings)}")
    if errors:
        print("\n--- エラー（先頭30件） ---")
        for e in errors[:30]:
            print(" ", e)
    if warnings:
        print("\n--- 警告（先頭30件） ---")
        for w in warnings[:30]:
            print(" ", w)
    return 0


def cmd_validate(args: argparse.Namespace) -> int:
    errors, warnings, stats = run_checks(strict=args.strict)
    if errors:
        print(f"VALIDATION FAILED: {len(errors)} errors, {len(warnings)} warnings")
        for e in errors[:50]:
            print("  ERROR:", e)
        if len(errors) > 50:
            print(f"  ... 他 {len(errors) - 50} 件")
        return 1
    print(
        f"VALIDATION OK: {stats['total_passages']} passages checked "
        f"(warnings={len(warnings)}, strict={args.strict})"
    )
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="NetHackJP dat/tribute_jp 管理ツール")
    sub = parser.add_subparsers(dest="command", required=True)

    sub.add_parser("audit", help="現状の品質問題を集計・表示する")

    p_val = sub.add_parser("validate", help="構造・表示幅・出典・Death Quotes を検証する")
    p_val.add_argument("--strict", action="store_true", help="禁則・半角句読点・非推奨表現もエラー扱いとする")

    p_ext = sub.add_parser("extract", help="指定フェーズのパッセージを JSON に抽出する")
    p_ext.add_argument("--books", required=True, help="抽出範囲（例: 1-4, 5-8, death, all）")
    p_ext.add_argument("--out", required=True, help="出力 JSON パス")

    p_app = sub.add_parser("apply", help="改訂済み JSON を dat/tribute_jp に安全適用する")
    p_app.add_argument("--in", dest="input", required=True, help="入力 JSON パス")
    p_app.add_argument("--dry-run", action="store_true", help="ファイルを変更せず検証のみ行う")

    args = parser.parse_args()
    if args.command == "audit":
        return cmd_audit(args)
    if args.command == "validate":
        return cmd_validate(args)
    if args.command == "extract":
        return cmd_extract(args)
    if args.command == "apply":
        return cmd_apply(args)
    return 1


if __name__ == "__main__":
    sys.exit(main())
