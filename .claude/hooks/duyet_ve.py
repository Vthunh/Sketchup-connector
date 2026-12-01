"""Hook C03: duyệt plan vẽ một lần, eval_ruby không hỏi trong 30 phút / 30 lệnh.

  prompt  (UserPromptSubmit): tin nhắn của chủ đúng bằng `ok vẽ` → mở cờ; tin khác → xoá cờ.
  tool    (PreToolUse, mcp__sketchup__eval_ruby): cờ hợp lệ → allow và đếm; còn lại → ask.

Chế độ tool lỗi bất kỳ (exception, thiếu Python) → lệnh `|| printf` trong settings.json in
`ask`: hook văng mà không có nó thì auto mode cho chạy không hỏi (đo ở spec C03).
Chỉ thư viện chuẩn, chạy được trên Python 3.10 (python hệ thống). Duyệt như code.
"""

import json
import os
import sys
import time
import unicodedata
from pathlib import Path

CAU_DUYET = unicodedata.normalize("NFC", "ok vẽ")
TOI_DA = 30
HAN_GIAY = 30 * 60


def co_path() -> Path:
    if os.environ.get("SU_DUYET_VE_FILE"):
        return Path(os.environ["SU_DUYET_VE_FILE"])
    base = os.environ.get("LOCALAPPDATA") or str(Path.home())
    return Path(base) / "su-connector" / "duyet-ve.json"


def xu_ly_prompt(prompt, session_id, now):
    """Cờ mới nếu tin nhắn là câu duyệt, None (xoá cờ) nếu không."""
    # NFC: bộ gõ tiếng Việt có thể gửi «ẽ» dạng tổ hợp (e + dấu ngã)
    if unicodedata.normalize("NFC", prompt or "").strip().lower() == CAU_DUYET:
        return {"session_id": session_id, "mo_luc": now, "da_dung": 0}
    return None


def quyet_dinh(co, session_id, now):
    """(allow|ask, lý do, cờ mới hoặc None)."""
    chua_duyet = "Chưa duyệt plan vẽ: đọc plan rồi gõ đúng `ok vẽ`."
    if not isinstance(co, dict):
        return "ask", chua_duyet, None
    mo, dung = co.get("mo_luc"), co.get("da_dung")
    if co.get("session_id") != session_id or not isinstance(mo, (int, float)) or not isinstance(dung, int):
        return "ask", chua_duyet, None
    if now - mo > HAN_GIAY:
        return "ask", f"Lần duyệt plan vẽ đã quá {HAN_GIAY // 60} phút: duyệt lại bằng `ok vẽ`.", None
    if dung >= TOI_DA:
        return "ask", f"Đã dùng {dung}/{TOI_DA} lệnh của lần duyệt: duyệt tiếp bằng `ok vẽ`.", None
    return "allow", f"Plan vẽ đã duyệt: lệnh {dung + 1}/{TOI_DA}.", {**co, "da_dung": dung + 1}


def main():
    mode = sys.argv[1]
    data = json.loads(sys.stdin.buffer.read().decode("utf-8"))
    path, now = co_path(), time.time()

    if mode == "prompt":
        co = xu_ly_prompt(data.get("prompt"), data.get("session_id"), now)
        if co:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(json.dumps(co), encoding="utf-8")
        else:
            path.unlink(missing_ok=True)
        return

    try:
        co = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        co = None
    d, ly_do, moi = quyet_dinh(co, data.get("session_id"), now)
    if moi:
        path.write_text(json.dumps(moi), encoding="utf-8")
    # in một lần, ở cuối: không có trường hợp in allow rồi mới văng
    print(json.dumps({"hookSpecificOutput": {
        "hookEventName": "PreToolUse", "permissionDecision": d, "permissionDecisionReason": ly_do}}))


if __name__ == "__main__":
    main()
