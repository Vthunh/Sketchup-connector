"""MCP server: chuyển tool call của Claude sang SketchUp đang mở (extension SU Connector)."""

from pathlib import Path

from mcp.server.mcpserver import Image, MCPServer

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
def screenshot(width: int = 1024, pid: int | None = None) -> Image:
    """Chụp góc nhìn hiện tại của SketchUp, trả ảnh PNG. width tối đa 2048."""
    result = su.call("screenshot", {"width": width}, pid)
    path = Path(result["path"])
    data = path.read_bytes()
    path.unlink(missing_ok=True)
    return Image(data=data, format="png")


@mcp.tool()
def eval_ruby(code: str, pid: int | None = None) -> dict:
    """Chạy đoạn Ruby trong SketchUp (Ruby API), trả `inspect` của giá trị cuối (cắt 20 000 ký tự).
    Mọi thay đổi gói trong MỘT operation: một Ctrl+Z hoàn tác trọn; lỗi thì model trở về như cũ.
    KHÔNG tự gọi start_operation/commit_operation (phá undo trọn gói), KHÔNG gọi model.save
    hay save_as, KHÔNG mở hộp thoại (UI.messagebox...) — SketchUp đứng chờ tới khi đóng.
    Ưu tiên get_model_info / get_selection khi chúng đủ trả lời."""
    return su.call("eval_ruby", {"code": code}, pid)


if __name__ == "__main__":
    mcp.run()
