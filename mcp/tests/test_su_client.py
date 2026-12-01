import json
import socket
import socketserver
import threading

import pytest

import server
import su_client as su


class FakeSketchUp:
    """Nói giao thức của extension. replies: cmd -> result dict, hoặc ("ERR", code, msg)."""

    def __init__(self, registry, pid, protocol=1, replies=None, silent=False):
        self.requests = []
        fake = self

        class Handler(socketserver.StreamRequestHandler):
            def handle(self):
                for line in self.rfile:
                    req = json.loads(line)
                    fake.requests.append(req)
                    if fake.silent:
                        threading.Event().wait(2)
                        return
                    if req["token"] != "tok":
                        resp = {"id": req["id"], "ok": False, "error": {"code": "BAD_TOKEN", "message": "x"}}
                    elif req["cmd"] == "hello":
                        resp = {"id": req["id"], "ok": True, "result": {"protocol": fake.protocol}}
                    else:
                        r = fake.replies.get(req["cmd"], {})
                        if isinstance(r, tuple):
                            resp = {"id": req["id"], "ok": False, "error": {"code": r[1], "message": r[2]}}
                        else:
                            resp = {"id": req["id"], "ok": True, "result": r}
                    self.wfile.write((json.dumps(resp) + "\n").encode())

        self.protocol, self.replies, self.silent = protocol, replies or {}, silent
        self.srv = socketserver.ThreadingTCPServer(("127.0.0.1", 0), Handler)
        self.srv.daemon_threads = True
        threading.Thread(target=self.srv.serve_forever, daemon=True).start()
        self.file = registry / f"{pid}.json"
        self.file.write_text(json.dumps({
            "pid": pid, "port": self.srv.server_address[1], "token": "tok",
            "protocol": 1, "sketchup_version": "26.2.243", "model_title": f"m{pid}",
        }), encoding="utf-8")

    def close(self):
        self.srv.shutdown()
        self.srv.server_close()


@pytest.fixture
def registry(tmp_path):
    return tmp_path


@pytest.fixture
def fakes():
    made = []
    yield made
    for f in made:
        f.close()


def add(fakes, *args, **kw):
    f = FakeSketchUp(*args, **kw)
    fakes.append(f)
    return f


def test_call_sends_hello_then_command_with_token(registry, fakes):
    f = add(fakes, registry, 100, replies={"get_selection": {"total": 0, "items": []}})
    assert su.call("get_selection", {"limit": 5}, registry_dir=registry) == {"total": 0, "items": []}
    cmds = [r["cmd"] for r in f.requests]
    assert cmds[-2:] == ["hello", "get_selection"]
    assert f.requests[-1]["args"] == {"limit": 5}
    assert all(r["token"] == "tok" for r in f.requests)


def test_no_instance(registry):
    with pytest.raises(su.SketchUpError) as e:
        su.call("hello", registry_dir=registry)
    assert e.value.code == "NO_INSTANCE"


def test_many_instances_need_pid(registry, fakes):
    add(fakes, registry, 100)
    add(fakes, registry, 200, replies={"get_model_info": {"title": "m200"}})
    with pytest.raises(su.SketchUpError) as e:
        su.call("get_model_info", registry_dir=registry)
    assert e.value.code == "MANY_INSTANCES"
    assert "pid 100" in str(e.value) and "pid 200" in str(e.value)
    assert su.call("get_model_info", pid=200, registry_dir=registry) == {"title": "m200"}


def test_unknown_pid_lists_running(registry, fakes):
    add(fakes, registry, 100)
    with pytest.raises(su.SketchUpError) as e:
        su.call("hello", pid=999, registry_dir=registry)
    assert e.value.code == "NO_INSTANCE" and "pid 100" in str(e.value)


def test_dead_instance_file_removed(registry):
    with socket.socket() as s:  # lấy một cổng chắc chắn không ai nghe
        s.bind(("127.0.0.1", 0))
        port = s.getsockname()[1]
    dead = registry / "300.json"
    dead.write_text(json.dumps({"pid": 300, "port": port, "token": "tok"}), encoding="utf-8")
    assert su.list_instances(registry) == []
    assert not dead.exists()


def test_busy_instance_kept_with_error(registry, fakes):
    f = add(fakes, registry, 100, silent=True)
    found = su.list_instances(registry, timeout=0.5)
    assert found[0]["error"].startswith("BUSY")
    assert f.file.exists()
    with pytest.raises(su.SketchUpError) as e:
        su.pick(found)
    assert e.value.code == "INSTANCE_ERROR"


def test_protocol_mismatch_is_reported_not_deleted(registry, fakes):
    f = add(fakes, registry, 100, protocol=2)
    with pytest.raises(su.SketchUpError) as e:
        su.call("get_selection", registry_dir=registry)
    assert "PROTOCOL_MISMATCH" in str(e.value)
    assert f.file.exists()


def test_command_error_passthrough(registry, fakes):
    add(fakes, registry, 100, replies={"eval_ruby": ("ERR", "RUBY_ERROR", "NameError: x")})
    with pytest.raises(su.SketchUpError) as e:
        su.call("eval_ruby", {"code": "x"}, registry_dir=registry)
    assert e.value.code == "RUBY_ERROR" and "NameError" in str(e.value)


def test_screenshot_tool_returns_png_and_deletes_file(registry, fakes, tmp_path, monkeypatch):
    png = tmp_path / "shot.png"
    png.write_bytes(b"\x89PNG\r\n\x1a\nfake")
    add(fakes, registry, 100, replies={"screenshot": {"path": str(png)}})
    monkeypatch.setattr(su, "REGISTRY_DIR", registry)
    img = server.screenshot(width=400)
    assert img.data.startswith(b"\x89PNG")
    assert not png.exists()


def test_tool_error_text_reaches_claude(registry, fakes, monkeypatch):
    # SDK mcp 2.x che mọi exception không phải ToolError thành «Error executing tool <tên>»
    import anyio
    from mcp.server.mcpserver.exceptions import ToolError, UnexpectedToolError

    add(fakes, registry, 100, replies={"eval_ruby": ("ERR", "RUBY_ERROR", "RuntimeError: loi co y")})
    monkeypatch.setattr(su, "REGISTRY_DIR", registry)
    with pytest.raises(ToolError) as e:
        anyio.run(server.mcp.call_tool, "eval_ruby", {"code": "raise"})
    assert not isinstance(e.value, UnexpectedToolError)
    assert "RUBY_ERROR" in str(e.value) and "loi co y" in str(e.value)


# --- C02 run_snippet ---------------------------------------------------------

import base64
import re

PREFIX = re.compile(r'^args = JSON\.parse\("([A-Za-z0-9+/=]*)"\.unpack1\("m"\)\); ')


@pytest.fixture
def snippets(tmp_path, monkeypatch):
    d = tmp_path / "snippets"
    d.mkdir()
    (d / "vi-du.rb").write_text("# Ví dụ.\n# args: limit\nargs['limit']\n", encoding="utf-8")
    monkeypatch.setattr(server, "SNIPPETS_DIR", d)
    return d


def decode_args(code: str) -> dict:
    m = PREFIX.match(code)
    assert m, code[:80]
    return json.loads(base64.b64decode(m.group(1)))


def test_snippet_code_prefix_then_file_on_same_line(snippets):
    code = server.snippet_code("vi-du", {"limit": 3})
    assert decode_args(code) == {"limit": 3}
    assert PREFIX.sub("", code) == (snippets / "vi-du.rb").read_text(encoding="utf-8")
    assert code.count("\n") == 3  # tiền tố không thêm dòng: backtrace khớp số dòng file


def test_snippet_code_args_cannot_break_out_of_ruby_string(snippets):
    nasty = {"s": "\"'\ #{system('x')}\n tiếng Việt", "n": None}
    assert decode_args(server.snippet_code("vi-du", nasty)) == nasty
    assert decode_args(server.snippet_code("vi-du", None)) == {}


@pytest.mark.parametrize("name", ["../vi-du", "a/b", "VI-DU", "vi-du.rb", "", "-x", "khong-co"])
def test_snippet_bad_name_lists_available(snippets, name):
    from mcp.server.mcpserver.exceptions import ToolError

    with pytest.raises(ToolError) as e:
        server.snippet_code(name, {})
    assert "vi-du" in str(e.value)


def test_run_snippet_sends_one_eval_ruby(registry, fakes, snippets, monkeypatch):
    f = add(fakes, registry, 100, replies={"eval_ruby": {"result": "3"}})
    monkeypatch.setattr(su, "REGISTRY_DIR", registry)
    assert server.run_snippet("vi-du", {"limit": 3}) == {"result": "3"}
    sent = [r for r in f.requests if r["cmd"] != "hello"]
    assert [r["cmd"] for r in sent] == ["eval_ruby"]
    assert sent[0]["args"]["code"] == server.snippet_code("vi-du", {"limit": 3})


def test_run_snippet_description_lists_repo_snippets():
    import anyio

    tools = {t.name: t for t in anyio.run(server.mcp.list_tools)}
    desc = tools["run_snippet"].description
    for path in sorted(server.SNIPPETS_DIR.glob("*.rb")):
        first = path.read_text(encoding="utf-8").splitlines()[0].lstrip("# ")
        assert path.stem in desc and first in desc
    assert "dem-theo-tag" in desc


# --- C03 eval_ruby step --------------------------------------------------------

def test_eval_ruby_step_sent_only_when_given(registry, fakes, monkeypatch):
    f = add(fakes, registry, 100, replies={"eval_ruby": {"result": "1"}})
    monkeypatch.setattr(su, "REGISTRY_DIR", registry)
    server.eval_ruby("1", step="tuong bao")
    server.eval_ruby("1")
    sent = [r["args"] for r in f.requests if r["cmd"] == "eval_ruby"]
    assert sent == [{"code": "1", "step": "tuong bao"}, {"code": "1"}]


# --- C05 screenshot goc / zoom ---------------------------------------------------

def test_screenshot_goc_zoom_sent_only_when_given(registry, fakes, tmp_path, monkeypatch):
    pngs = []
    for i in range(2):
        p = tmp_path / f"s{i}.png"
        p.write_bytes(b"\x89PNG\r\n\x1a\nfake")
        pngs.append(p)
    f = add(fakes, registry, 100, replies={"screenshot": {"path": str(pngs[0])}})
    monkeypatch.setattr(su, "REGISTRY_DIR", registry)
    server.screenshot(width=400, goc="top", zoom=123)
    f.replies["screenshot"] = {"path": str(pngs[1])}
    server.screenshot(width=400)
    sent = [r["args"] for r in f.requests if r["cmd"] == "screenshot"]
    assert sent == [{"width": 400, "goc": "top", "zoom": 123}, {"width": 400}]
