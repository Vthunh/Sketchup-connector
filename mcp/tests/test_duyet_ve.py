"""C03: hook duyệt plan vẽ (.claude/hooks/duyet_ve.py) và cấu hình trong .claude/settings.json."""

import importlib.util
import json
import subprocess
import sys
import unicodedata
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
HOOK = ROOT / ".claude" / "hooks" / "duyet_ve.py"
SETTINGS = ROOT / ".claude" / "settings.json"


def load_hook():
    spec = importlib.util.spec_from_file_location("duyet_ve", HOOK)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


@pytest.fixture
def dv():
    return load_hook()


T0 = 1_000_000.0


# --- tin nhắn của chủ -------------------------------------------------------

@pytest.mark.parametrize("text", ["ok vẽ", "  OK VẼ \n", "Ok Vẽ", unicodedata.normalize("NFD", "ok vẽ")])
def test_cau_duyet_mo_co(dv, text):
    assert dv.xu_ly_prompt(text, "s1", T0) == {"session_id": "s1", "mo_luc": T0, "da_dung": 0}


@pytest.mark.parametrize("text", ["ok ve", "ok vẽ.", "ok vẽ tiếp đi", "okvẽ", "", "dừng"])
def test_tin_khac_xoa_co(dv, text):
    assert dv.xu_ly_prompt(text, "s1", T0) is None


# --- mỗi lần gọi eval_ruby ---------------------------------------------------

def co(da_dung=0, mo_luc=T0, session="s1"):
    return {"session_id": session, "mo_luc": mo_luc, "da_dung": da_dung}


def test_khong_co_thi_hoi(dv):
    d, ly_do, moi = dv.quyet_dinh(None, "s1", T0)
    assert d == "ask" and ly_do and moi is None


def test_co_hop_le_thi_cho_va_dem(dv):
    d, _, moi = dv.quyet_dinh(co(0), "s1", T0 + 5)
    assert d == "allow" and moi["da_dung"] == 1


def test_lenh_30_cho_lenh_31_hoi(dv):
    assert dv.quyet_dinh(co(29), "s1", T0)[0] == "allow"
    d, ly_do, _ = dv.quyet_dinh(co(30), "s1", T0)
    assert d == "ask" and "30/30" in ly_do


def test_qua_30_phut_thi_hoi(dv):
    assert dv.quyet_dinh(co(0), "s1", T0 + 30 * 60 - 1)[0] == "allow"
    assert dv.quyet_dinh(co(0), "s1", T0 + 30 * 60 + 1)[0] == "ask"


def test_phien_khac_thi_hoi(dv):
    assert dv.quyet_dinh(co(0, session="s2"), "s1", T0)[0] == "ask"


@pytest.mark.parametrize("hong", [{"da_dung": 0}, {"session_id": "s1", "mo_luc": "x", "da_dung": 0}, [], "x"])
def test_co_hong_thi_hoi(dv, hong):
    assert dv.quyet_dinh(hong, "s1", T0)[0] == "ask"


# --- chạy như hook thật (subprocess, file cờ tạm) ---------------------------

def run(mode, payload, flag):
    env = {**__import__("os").environ, "SU_DUYET_VE_FILE": str(flag)}
    p = subprocess.run([sys.executable, str(HOOK), mode], input=json.dumps(payload),
                       capture_output=True, text=True, encoding="utf-8", env=env, timeout=30)
    return p


def decision(p):
    return json.loads(p.stdout)["hookSpecificOutput"]["permissionDecision"]


def test_hook_that_ok_ve_roi_eval_ruby(tmp_path):
    flag = tmp_path / "co.json"
    tool = {"session_id": "s1", "tool_name": "mcp__sketchup__eval_ruby"}
    assert decision(run("tool", tool, flag)) == "ask"
    assert run("prompt", {"session_id": "s1", "prompt": "ok vẽ"}, flag).returncode == 0
    assert decision(run("tool", tool, flag)) == "allow"
    assert json.loads(flag.read_text(encoding="utf-8"))["da_dung"] == 1
    run("prompt", {"session_id": "s1", "prompt": "dừng lại"}, flag)
    assert not flag.exists()
    assert decision(run("tool", tool, flag)) == "ask"


def test_hook_that_co_hong_in_ask(tmp_path):
    flag = tmp_path / "co.json"
    flag.write_text("{khong phai json", encoding="utf-8")
    p = run("tool", {"session_id": "s1", "tool_name": "mcp__sketchup__eval_ruby"}, flag)
    assert p.returncode == 0 and decision(p) == "ask"


# --- cấu hình ---------------------------------------------------------------

def settings():
    return json.loads(SETTINGS.read_text(encoding="utf-8"))


def test_eval_ruby_khong_con_luat_allow_ask():
    # luật `ask` thắng hook `allow` (đo ở spec C03) → eval_ruby phải để hook quyết
    perms = settings()["permissions"]
    for k in ("allow", "ask"):
        assert "mcp__sketchup__eval_ruby" not in perms.get(k, [])


def test_hook_eval_ruby_co_du_phong_ask():
    pre = settings()["hooks"]["PreToolUse"]
    cmds = [h["command"] for e in pre if e["matcher"] == "mcp__sketchup__eval_ruby" for h in e["hooks"]]
    assert len(cmds) == 1 and "duyet_ve.py" in cmds[0] and " tool " in cmds[0] + " "
    fallback = cmds[0].split("||", 1)[1].strip()
    assert fallback.startswith("printf '%s' '")
    out = json.loads(fallback[len("printf '%s' '"):-1])["hookSpecificOutput"]
    assert out["hookEventName"] == "PreToolUse" and out["permissionDecision"] == "ask"


def test_hook_prompt_duoc_gan():
    ups = settings()["hooks"]["UserPromptSubmit"]
    assert any("duyet_ve.py" in h["command"] and "prompt" in h["command"] for e in ups for h in e["hooks"])
