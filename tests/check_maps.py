"""四邻格最短路。危险带按格心到巡逻线段的欧氏距离计算，不扣除视线遮挡。"""
import json
from collections import deque
from pathlib import Path

DATA = Path(__file__).resolve().parents[1] / "data"
RADIUS = 8
COUNTS = (1, 1, 2, 2, 3, 3, 3, 4)


def neighbors(point):
    x, y = point
    return ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))


def distances(start, floor):
    if start not in floor:
        return {}
    steps = {start: 0}
    queue = deque([start])
    while queue:
        point = queue.popleft()
        for other in neighbors(point):
            if other in floor and other not in steps:
                steps[other] = steps[point] + 1
                queue.append(other)
    return steps


def in_band(point, a, b):
    x, y = point[0] - a[0], point[1] - a[1]
    dx, dy = b[0] - a[0], b[1] - a[1]
    length_sq = dx * dx + dy * dy
    t = min(1, max(0, (x * dx + y * dy) / length_sq)) if length_sq else 0
    return (x - t * dx) ** 2 + (y - t * dy) ** 2 <= RADIUS ** 2


def audit(number):
    data = json.loads((DATA / f"map_{number:02}.json").read_text(encoding="utf-8"))
    width, height = data["size"]["w"], data["size"]["h"]
    board = {(x, y) for x in range(width) for y in range(height)}
    walls = {(i, j) for x, y, w, h in data["walls"]
             for i in range(x, x + w) for j in range(y, y + h)}
    assert walls <= board, "墙体越界"
    floor = board - walls
    start = data["spawn"]["x"], data["spawn"]["y"]
    goal = data["goal"]["x"], data["goal"]["y"]
    steps = distances(start, floor)
    assert goal in steps and len(steps) == len(floor), "出口不可达或存在孤立地面"
    stops = [start, *map(tuple, data["checkpoints"]), goal]
    assert len(set(stops)) == 4 and set(stops) <= floor, "检查点无效"
    archive = tuple(data["archive"])
    assert archive in floor and archive not in stops, "档案位置无效"
    detour = steps[archive] + distances(archive, floor)[goal]
    assert detour > steps[goal], "档案应当位于支路上"
    via = sum(distances(a, floor)[b] for a, b in zip(stops, stops[1:]))

    assert len(data["guards"]) == COUNTS[number - 1], "巡逻单位数量不符"
    segments = []
    for guard in data["guards"]:
        points = list(map(tuple, guard["waypoints"]))
        assert set(points) <= floor and len(points) == len(guard["dwell"]), "路点无效"
        if guard.get("sentry", False):
            assert len(points) == 1 and "facing" in guard and guard["sweep"] > 0, "岗哨参数无效"
            assert sum(p in floor for p in neighbors(points[0])) >= 3, "岗哨周围过窄"
            segments.append((points[0], points[0]))
            continue
        assert len(points) >= 2, "巡逻点不足"
        for a, b in zip(points, points[1:]):
            dx, dy = b[0] - a[0], b[1] - a[1]
            samples = 2 * max(abs(dx), abs(dy))
            assert samples, "相邻巡逻点重复"
            # 每隔不超过半格采样，偶数等分确保包含中点。
            for i in range(samples + 1):
                p = (int(a[0] + 0.5 + dx * i / samples), int(a[1] + 0.5 + dy * i / samples))
                assert p in floor, f"巡逻线 {a} 到 {b} 穿墙"
            segments.append((a, b))

    hazard = {p for p in floor if any(in_band(p, a, b) for a, b in segments)}
    safe = goal in distances(start, floor - hazard)
    density = 100 * len(walls) / len(board)
    coverage = 100 * len(hazard) / len(floor)
    if number >= 3:
        low, high = (32, 36) if number <= 6 else (36, 40)
        assert low <= density <= high, f"墙体占比越界 {density:.2f}%"
    if number == 8:
        assert coverage >= 85, f"第八关覆盖不足 {coverage:.2f}%"
    return (f"{number:02} | {len(walls)} | {density:.2f}% | {len(floor)} | "
            f"{len(hazard)} | {coverage:.2f}% | {steps[goal]} | {via} | {detour} | {'有' if safe else '无'}")


if __name__ == "__main__":
    print("关卡 | 墙格 | 墙占比 | 可走格 | 危险格 | 危险带覆盖率 | 最短步数 | 依次经两检查点 | 经档案 | 纯安全路径")
    for level in range(1, len(COUNTS) + 1):
        print(audit(level))
