"""一行の文を、今日の日付つきで memo.md の末尾に足す道具。

使い方: python3 tools/memo.py 文   (Windows は python tools\\memo.py 文)
"""

import sys
from datetime import date
from pathlib import Path

# どこから実行しても、tools の一つ上にある memo.md に書く
MEMO = Path(__file__).resolve().parent.parent / "memo.md"


def main():
    # 空白で分かれた言葉や改行は、一行にまとめる
    text = " ".join(" ".join(sys.argv[1:]).split())
    if not text:
        sys.exit("メモする文を書いてください。例: python3 tools/memo.py 牛乳を買う")

    line = f"- {date.today().isoformat()} {text}\n"
    with MEMO.open("a+b") as f:
        # 前の行が改行で終わっていなければ、改行を補う
        f.seek(0, 2)
        if f.tell() > 0:
            f.seek(-1, 2)
            if f.read(1) != b"\n":
                f.write(b"\n")
        f.write(line.encode("utf-8"))
    print(f"{MEMO.name} に足しました: {line.strip()}")


if __name__ == "__main__":
    main()
