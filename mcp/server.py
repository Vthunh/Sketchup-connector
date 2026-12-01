"""MCP server: chuyển tool call của Claude sang SketchUp đang mở (extension SU Connector)."""

import base64
import json
import re
from pathlib import Path

from mcp.server.mcpserver import Image, MCPServer
from mcp.server.mcpserver.exceptions import ToolError

import su_client as su

mcp = MCPServer("sketchup")


@mcp.tool()
def list_sketchup() -> list[dict]:
    """Liệt kê các SketchUp đang mở có extension SU Connector: pid, phiên bản, model.
    Có nhiều instance thì truyền pid cho các tool khác."""
    keys = ("pid", "sketchup_version", "model_title", "model_path", "error")
    return [{k: i[k] for k in keys if k in i} for i in su.list_instances()]


@mcp.tool()
def get_model_info(limit: int = 50, pid: int | None = None) -> dict:
    """Tóm tắt model đang mở: tên/đường dẫn file, đã lưu chưa, đơn vị, kích thước tổng,
    số entity cấp ngoài cùng theo loại, component, tag, material, scene.
    Mỗi danh sách cắt ở `limit` mục, kèm `total` thật."""
    return su.call("get_model_info", {"limit": limit}, pid)


@mcp.tool()
def get_selection(limit: int = 50, pid: int | None = None) -> dict:
    """Các đối tượng đang chọn trong SketchUp (tối đa `limit`, kèm `total`): loại,
    persistent_id, tên, definition, tag, material, kích thước (rộng, sâu, cao) theo đơn vị model."""
    return su.call("get_selection", {"limit": limit}, pid)


@mcp.tool()
def screenshot(width: int = 1024, goc: str | None = None, zoom: str | int | None = None,
               pid: int | None = None) -> Image:
    """Chụp SketchUp, trả ảnh PNG. width tối đa 2048. Không truyền goc/zoom → góc nhìn hiện tại.
    goc: top, bottom, front, back, left, right (chiếu SONG SONG — dùng để kiểm kích thước, khe
    hở, căn hàng) hoặc iso (phối cảnh). front = đứng phía −Y nhìn về +Y (trục xanh lá).
    zoom: "model" (vừa toàn model, mặc định khi có goc), một persistent_id (từ get_selection hay
    kết quả vẽ; zoom đúng cả đồ nằm trong group), hoặc đường dẫn "id.id" khi gặp lỗi AMBIGUOUS
    (đồ nằm trong component đặt nhiều chỗ). Chụp xong góc nhìn của chủ được trả lại y như cũ."""
    args = {"width": width}
    if goc is not None:
        args["goc"] = goc
    if zoom is not None:
        args["zoom"] = zoom
    result = su.call("screenshot", args, pid)
    path = Path(result["path"])
    data = path.read_bytes()
    path.unlink(missing_ok=True)
    return Image(data=data, format="png")


@mcp.tool()
def eval_ruby(code: str, step: str | None = None, pid: int | None = None) -> dict:
    """Chạy đoạn Ruby trong SketchUp (Ruby API), trả `inspect` của giá trị cuối (cắt 20 000 ký tự).
    Mọi thay đổi gói trong MỘT operation: một Ctrl+Z hoàn tác trọn; lỗi thì model trở về như cũ.
    step: tên bước trong plan vẽ (vd "tuong bao"). Các lệnh liên tiếp cùng step gộp thành một
    Ctrl+Z (trừ khi chủ thao tác xen giữa); lỗi giữa bước thì CẢ BƯỚC bị hoàn tác, làm lại từ đầu.
    KHÔNG tự gọi start_operation/commit_operation (phá undo trọn gói), KHÔNG gọi model.save
    hay save_as (save_copy ra file khác thì được), KHÔNG mở hộp thoại (UI.messagebox...) —
    SketchUp đứng chờ tới khi đóng. Ưu tiên get_model_info / get_selection khi chúng đủ trả lời."""
    args = {"code": code} if step is None else {"code": code, "step": step}
    return su.call("eval_ruby", args, pid)


SNIPPETS_DIR = Path(__file__).resolve().parent.parent / "snippets"
SNIPPET_NAME = re.compile(r"[a-z0-9][a-z0-9-]*")


def snippet_header(path: Path) -> str:
    """Khối comment `#` đầu file: mô tả snippet và args của nó."""
    lines = []
    for line in path.read_text(encoding="utf-8").splitlines():
        if not line.startswith("#"):
            break
        lines.append(line.lstrip("# ").rstrip())
    return " ".join(lines)


def snippet_list() -> str:
    return "\n".join(f"- {p.stem}: {snippet_header(p)}" for p in sorted(SNIPPETS_DIR.glob("*.rb")))


def snippet_code(name: str, args: dict | None) -> str:
    """Code gửi cho eval_ruby: gán `args` rồi nội dung file, cùng một dòng để số dòng
    trong backtrace khớp file. args đi qua JSON + base64: không thể phá chuỗi Ruby."""
    path = SNIPPETS_DIR / f"{name}.rb"
    if not SNIPPET_NAME.fullmatch(name) or not path.is_file():
        raise ToolError(f"Không có snippet '{name}'. Hiện có:\n{snippet_list()}")
    payload = base64.b64encode(json.dumps(args or {}, ensure_ascii=True).encode()).decode()
    return f'args = JSON.parse("{payload}".unpack1("m")); ' + path.read_text(encoding="utf-8")


@mcp.tool(description=(
    "Chạy một đoạn Ruby lưu sẵn trong repo (snippets/, chủ đã duyệt), CHỈ ĐỌC model.\n"
    "Ưu tiên tool này hơn eval_ruby khi có snippet trả lời được câu hỏi. args: Hash tham số.\n"
    "Snippet hiện có:\n" + snippet_list()
))
def run_snippet(name: str, args: dict | None = None, pid: int | None = None) -> dict:
    return su.call("eval_ruby", {"code": snippet_code(name, args)}, pid)


if __name__ == "__main__":
    mcp.run()
