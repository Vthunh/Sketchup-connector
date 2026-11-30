"""Tìm SketchUp đang chạy (file registry do extension ghi) và gửi lệnh qua 127.0.0.1."""

import json
import os
import socket
import tempfile
from pathlib import Path

from mcp.server.mcpserver.exceptions import ToolError

PROTOCOL_VERSION = 1  # phải khớp PROTOCOL_VERSION ở extension/su_connector/version.rb
REGISTRY_DIR = Path(os.environ.get("LOCALAPPDATA", tempfile.gettempdir())) / "su-connector" / "instances"
TIMEOUT = 30


class SketchUpError(ToolError):  # ToolError: SDK mới chuyển nguyên văn lỗi cho Claude
    def __init__(self, code: str, message: str):
        super().__init__(f"{code}: {message}")
        self.code = code


def _request(inst: dict, cmd: str, args: dict, timeout: float) -> dict:
    """Một kết nối: hello (kiểm giao thức) rồi lệnh."""
    with socket.create_connection(("127.0.0.1", inst["port"]), timeout=timeout) as sock:
        f = sock.makefile("rwb")

        def send(req_id: int, name: str, payload: dict) -> dict:
            msg = {"id": req_id, "token": inst["token"], "cmd": name, "args": payload}
            f.write((json.dumps(msg) + "\n").encode("utf-8"))
            f.flush()
            line = f.readline()
            if not line:
                raise SketchUpError("NO_RESPONSE", "SketchUp đóng kết nối không trả lời")
            resp = json.loads(line)
            if not resp.get("ok"):
                raise SketchUpError(resp["error"]["code"], resp["error"]["message"])
            return resp["result"]

        hello = send(1, "hello", {})
        if hello.get("protocol") != PROTOCOL_VERSION:
            raise SketchUpError(
                "PROTOCOL_MISMATCH",
                f"extension dùng giao thức {hello.get('protocol')}, MCP server dùng {PROTOCOL_VERSION}: "
                "cập nhật extension và mcp/ về cùng phiên bản",
            )
        return hello if cmd == "hello" else send(2, cmd, args)


def list_instances(registry_dir=None, timeout: float = 3) -> list[dict]:
    """Mọi instance trong registry. Instance lỗi vẫn liệt kê kèm 'error'; file của
    SketchUp đã chết (cổng từ chối kết nối) thì xoá."""
    folder = Path(registry_dir or REGISTRY_DIR)
    found = []
    for path in sorted(folder.glob("*.json")) if folder.exists() else []:
        try:
            inst = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            continue
        try:
            inst["hello"] = _request(inst, "hello", {}, timeout)
        except ConnectionRefusedError:
            path.unlink(missing_ok=True)  # SketchUp crash, không kịp xoá file
            continue
        except (TimeoutError, socket.timeout):
            inst["error"] = "BUSY: SketchUp không phản hồi (đang chạy lệnh dài hoặc hộp thoại đang mở)"
        except SketchUpError as e:
            inst["error"] = str(e)
        found.append(inst)
    return found


def describe(inst: dict) -> str:
    model = inst.get("model_title") or "(chưa đặt tên)"
    text = f"pid {inst['pid']}: SketchUp {inst.get('sketchup_version')}, model {model}"
    return f"{text} [{inst['error']}]" if "error" in inst else text


def pick(instances: list[dict], pid=None) -> dict:
    if pid is not None:
        chosen = next((i for i in instances if i["pid"] == pid), None)
        if chosen is None:
            listing = "; ".join(map(describe, instances)) or "không có"
            raise SketchUpError("NO_INSTANCE", f"Không có SketchUp pid {pid}. Đang chạy: {listing}")
    elif not instances:
        raise SketchUpError("NO_INSTANCE", "Chưa mở SketchUp, hoặc extension SU Connector chưa nạp")
    elif len(instances) > 1:
        listing = "; ".join(map(describe, instances))
        raise SketchUpError("MANY_INSTANCES", f"Có {len(instances)} SketchUp đang mở, truyền pid: {listing}")
    else:
        chosen = instances[0]
    if "error" in chosen:
        raise SketchUpError("INSTANCE_ERROR", describe(chosen))
    return chosen


def call(cmd: str, args=None, pid=None, registry_dir=None, timeout: float = TIMEOUT) -> dict:
    return _request(pick(list_instances(registry_dir), pid), cmd, args or {}, timeout)
