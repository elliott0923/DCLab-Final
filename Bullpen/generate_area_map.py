import argparse
import random
import time
from collections import deque


N = 10
AREAS = 10
TARGET = 2
TOTAL = N * N


def rc_to_idx(r, c):
    return r * N + c


def idx_to_rc(idx):
    return divmod(idx, N)


NEIGHBORS4 = [[] for _ in range(TOTAL)]
NEIGHBORS8_PREV = [[] for _ in range(TOTAL)]
ROW_PAIRS = [
    (a, b)
    for a in range(N)
    for b in range(a + 1, N)
    if b - a > 1
]
BASE_SOLUTIONS_CACHE = [None]

for _idx in range(TOTAL):
    _r, _c = idx_to_rc(_idx)
    for _dr, _dc in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        _nr, _nc = _r + _dr, _c + _dc
        if 0 <= _nr < N and 0 <= _nc < N:
            NEIGHBORS4[_idx].append(rc_to_idx(_nr, _nc))

    # The row-major DFS only needs to inspect previous cells.
    for _dr, _dc in ((-1, -1), (-1, 0), (-1, 1), (0, -1)):
        _nr, _nc = _r + _dr, _c + _dc
        if 0 <= _nr < N and 0 <= _nc < N:
            NEIGHBORS8_PREV[_idx].append(rc_to_idx(_nr, _nc))


def generate_connected_area_map(rng):
    """Return a random connected 10-region partition of the 10x10 board."""
    area = [-1] * TOTAL
    seeds = rng.sample(range(TOTAL), AREAS)

    frontiers = [set() for _ in range(AREAS)]
    sizes = [0] * AREAS

    for a, seed in enumerate(seeds):
        area[seed] = a
        sizes[a] = 1
        for nb in NEIGHBORS4[seed]:
            if area[nb] == -1:
                frontiers[a].add(nb)

    unfilled = TOTAL - AREAS
    while unfilled:
        expandable = [a for a in range(AREAS) if frontiers[a]]
        if not expandable:
            return None

        min_size = min(sizes[a] for a in expandable)
        candidates = [a for a in expandable if sizes[a] <= min_size + 2]
        a = rng.choice(candidates)
        cell = rng.choice(tuple(frontiers[a]))

        area[cell] = a
        sizes[a] += 1
        unfilled -= 1

        for frontier in frontiers:
            frontier.discard(cell)
        for nb in NEIGHBORS4[cell]:
            if area[nb] == -1:
                frontiers[a].add(nb)

    return [area[r * N:(r + 1) * N] for r in range(N)]


def generate_solution_board(rng, max_backtrack=200000):
    """Generate a random board satisfying row/col count and no-touch rules."""
    col_cnt = [0] * N
    rows = [None] * N
    nodes = [0]
    result = [None]

    def dfs(r):
        nodes[0] += 1
        if nodes[0] > max_backtrack:
            return False
        if r == N:
            if all(value == TARGET for value in col_cnt):
                board = [0] * TOTAL
                for rr, pair in enumerate(rows):
                    for cc in pair:
                        board[rc_to_idx(rr, cc)] = 1
                result[0] = board
                return True
            return False

        pairs = ROW_PAIRS[:]
        rng.shuffle(pairs)
        prev = rows[r - 1] if r > 0 else ()

        for c1, c2 in pairs:
            if col_cnt[c1] >= TARGET or col_cnt[c2] >= TARGET:
                continue
            if any(abs(c1 - pc) <= 1 or abs(c2 - pc) <= 1 for pc in prev):
                continue

            remaining_rows = N - r - 1
            ok = True
            for c in range(N):
                add = (1 if c == c1 else 0) + (1 if c == c2 else 0)
                if col_cnt[c] + add > TARGET:
                    ok = False
                    break
                if col_cnt[c] + add + remaining_rows < TARGET:
                    ok = False
                    break
            if not ok:
                continue

            rows[r] = (c1, c2)
            col_cnt[c1] += 1
            col_cnt[c2] += 1
            if dfs(r + 1):
                return True
            col_cnt[c2] -= 1
            col_cnt[c1] -= 1
            rows[r] = None

        return False

    if dfs(0):
        return result[0]
    return None


def enumerate_base_solutions(max_solutions=None):
    """Enumerate boards satisfying row/column count and no-touch rules."""
    col_cnt = [0] * N
    rows = [None] * N
    solutions = []

    def dfs(r):
        if max_solutions is not None and len(solutions) >= max_solutions:
            return
        if r == N:
            if all(value == TARGET for value in col_cnt):
                board = [0] * TOTAL
                for rr, pair in enumerate(rows):
                    for cc in pair:
                        board[rc_to_idx(rr, cc)] = 1
                solutions.append(board)
            return

        prev = rows[r - 1] if r > 0 else ()
        for c1, c2 in ROW_PAIRS:
            if col_cnt[c1] >= TARGET or col_cnt[c2] >= TARGET:
                continue
            if any(abs(c1 - pc) <= 1 or abs(c2 - pc) <= 1 for pc in prev):
                continue

            remaining_rows = N - r - 1
            ok = True
            for c in range(N):
                add = (1 if c == c1 else 0) + (1 if c == c2 else 0)
                if col_cnt[c] + add > TARGET:
                    ok = False
                    break
                if col_cnt[c] + add + remaining_rows < TARGET:
                    ok = False
                    break
            if not ok:
                continue

            rows[r] = (c1, c2)
            col_cnt[c1] += 1
            col_cnt[c2] += 1
            dfs(r + 1)
            col_cnt[c2] -= 1
            col_cnt[c1] -= 1
            rows[r] = None

    dfs(0)
    return solutions


def get_base_solutions():
    if BASE_SOLUTIONS_CACHE[0] is None:
        BASE_SOLUTIONS_CACHE[0] = enumerate_base_solutions()
    return BASE_SOLUTIONS_CACHE[0]


def count_solutions_from_base(area_map, limit=2):
    """Fast exact count using precomputed row/column/no-touch boards."""
    flat = [cell for row in area_map for cell in row]
    count = 0
    first_solution = None
    checked = 0

    for board in get_base_solutions():
        checked += 1
        area_cnt = [0] * AREAS
        ok = True
        for idx, value in enumerate(board):
            if value:
                a = flat[idx]
                area_cnt[a] += 1
                if area_cnt[a] > TARGET:
                    ok = False
                    break
        if ok and all(value == TARGET for value in area_cnt):
            count += 1
            if first_solution is None:
                first_solution = board
            if count >= limit:
                break

    return count, first_solution, checked


def full_count_solutions_from_base(area_map):
    """Exact full count using precomputed base solutions."""
    flat = [cell for row in area_map for cell in row]
    count = 0
    first_solution = None
    checked = 0

    for board in get_base_solutions():
        checked += 1
        area_cnt = [0] * AREAS
        ok = True
        for idx, value in enumerate(board):
            if value:
                a = flat[idx]
                area_cnt[a] += 1
                if area_cnt[a] > TARGET:
                    ok = False
                    break
        if ok and all(value == TARGET for value in area_cnt):
            count += 1
            if first_solution is None:
                first_solution = board

    return count, first_solution, checked


def list_solutions_from_base(area_map, limit=10):
    flat = [cell for row in area_map for cell in row]
    solutions = []
    for board in get_base_solutions():
        area_cnt = [0] * AREAS
        ok = True
        for idx, value in enumerate(board):
            if value:
                a = flat[idx]
                area_cnt[a] += 1
                if area_cnt[a] > TARGET:
                    ok = False
                    break
        if ok and all(value == TARGET for value in area_cnt):
            solutions.append(board)
            if len(solutions) >= limit:
                break
    return solutions


def generate_area_map_from_solution(solution, rng):
    """Grow connected areas, each containing exactly two planted bulls."""
    area = [-1] * TOTAL
    area_bulls = [0] * AREAS
    frontiers = [set() for _ in range(AREAS)]

    bull_cells = [idx for idx, value in enumerate(solution) if value]
    seeds = rng.sample(bull_cells, AREAS)

    for a, seed in enumerate(seeds):
        area[seed] = a
        area_bulls[a] = 1
        for nb in NEIGHBORS4[seed]:
            if area[nb] == -1:
                frontiers[a].add(nb)

    unfilled = TOTAL - AREAS
    while unfilled:
        expandable = []
        for a in range(AREAS):
            valid_cells = [
                cell for cell in frontiers[a]
                if area[cell] == -1 and (not solution[cell] or area_bulls[a] < TARGET)
            ]
            if valid_cells:
                expandable.append((a, valid_cells))

        if not expandable:
            return None

        need_bull = [item for item in expandable if area_bulls[item[0]] < TARGET]
        touching_bull = [
            item for item in need_bull
            if any(solution[cell] for cell in item[1])
        ]

        if touching_bull and rng.random() < 0.70:
            a, valid_cells = rng.choice(touching_bull)
            bull_options = [cell for cell in valid_cells if solution[cell]]
            cell = rng.choice(bull_options)
        else:
            a, valid_cells = rng.choice(expandable)
            cell = rng.choice(valid_cells)

        area[cell] = a
        if solution[cell]:
            area_bulls[a] += 1
        unfilled -= 1

        for frontier in frontiers:
            frontier.discard(cell)
        for nb in NEIGHBORS4[cell]:
            if area[nb] == -1:
                frontiers[a].add(nb)

    if any(value != TARGET for value in area_bulls):
        return None

    area_map = [area[r * N:(r + 1) * N] for r in range(N)]
    if not is_connected_area_map(area_map):
        return None
    return area_map


def is_connected_area_map(area_map):
    flat = [cell for row in area_map for cell in row]
    for a in range(AREAS):
        cells = [idx for idx, value in enumerate(flat) if value == a]
        if not cells:
            return False

        seen = {cells[0]}
        q = deque([cells[0]])
        while q:
            cur = q.popleft()
            for nb in NEIGHBORS4[cur]:
                if flat[nb] == a and nb not in seen:
                    seen.add(nb)
                    q.append(nb)

        if len(seen) != len(cells):
            return False
    return True


def area_cells_from_flat(flat, area_id):
    return [idx for idx, value in enumerate(flat) if value == area_id]


def cells_connected(cells):
    if not cells:
        return False
    cell_set = set(cells)
    seen = {cells[0]}
    q = deque([cells[0]])
    while q:
        cur = q.popleft()
        for nb in NEIGHBORS4[cur]:
            if nb in cell_set and nb not in seen:
                seen.add(nb)
                q.append(nb)
    return len(seen) == len(cells)


def can_move_cell(flat, cell, src, dst):
    if flat[cell] != src:
        return False
    if not any(flat[nb] == dst for nb in NEIGHBORS4[cell]):
        return False

    src_cells = [idx for idx, value in enumerate(flat) if value == src and idx != cell]
    if not cells_connected(src_cells):
        return False

    dst_cells = [idx for idx, value in enumerate(flat) if value == dst]
    return bool(dst_cells)


def hill_climb_unique(area_map, rng, locked_board, steps=2000):
    """Try local non-bull cell moves that preserve connected areas."""
    flat = [cell for row in area_map for cell in row]
    best_count, best_solution, checked = full_count_solutions_from_base(area_map)
    best_flat = flat[:]

    temperature = 4.0
    for step in range(steps):
        boundary = [
            idx for idx in range(TOTAL)
            if not locked_board[idx] and any(flat[nb] != flat[idx] for nb in NEIGHBORS4[idx])
        ]
        if not boundary:
            break

        cell = rng.choice(boundary)
        src = flat[cell]
        dst_options = list(set(flat[nb] for nb in NEIGHBORS4[cell] if flat[nb] != src))
        rng.shuffle(dst_options)

        moved = False
        for dst in dst_options:
            if can_move_cell(flat, cell, src, dst):
                flat[cell] = dst
                moved = True
                break
        if not moved:
            continue

        candidate = [flat[r * N:(r + 1) * N] for r in range(N)]
        count, solution, checked = full_count_solutions_from_base(candidate)

        accept = count <= best_count
        if not accept and temperature > 0.01:
            accept = rng.random() < (temperature / (temperature + count - best_count))

        if accept:
            if count < best_count:
                best_count = count
                best_solution = solution
                best_flat = flat[:]
                if best_count == 1:
                    return [best_flat[r * N:(r + 1) * N] for r in range(N)], best_count, best_solution
        else:
            flat[cell] = src

        temperature *= 0.995

    return [best_flat[r * N:(r + 1) * N] for r in range(N)], best_count, best_solution


def repair_against_alternates(area_map, locked_board, rng, passes=50):
    """Try boundary moves that preserve locked_board but break alternate solutions."""
    current = [cell for row in area_map for cell in row]
    best_map = area_map
    best_count, best_solution, checked = full_count_solutions_from_base(best_map)

    for _pass in range(passes):
        survivors = list_solutions_from_base(best_map, limit=20)
        alternates = [
            sol for sol in survivors
            if any(sol[idx] != locked_board[idx] for idx in range(TOTAL))
        ]
        rng.shuffle(alternates)

        improved = False
        for alt in alternates:
            cells = [
                idx for idx in range(TOTAL)
                if alt[idx] and not locked_board[idx]
            ]
            rng.shuffle(cells)
            for cell in cells:
                src = current[cell]
                dst_options = list(set(current[nb] for nb in NEIGHBORS4[cell] if current[nb] != src))
                rng.shuffle(dst_options)
                for dst in dst_options:
                    if not can_move_cell(current, cell, src, dst):
                        continue
                    current[cell] = dst
                    candidate = [current[r * N:(r + 1) * N] for r in range(N)]
                    count, solution, checked = full_count_solutions_from_base(candidate)
                    if count and count < best_count:
                        best_count = count
                        best_solution = solution
                        best_map = candidate
                        improved = True
                        if best_count == 1:
                            return best_map, best_count, best_solution
                        break
                    current[cell] = src
                if improved:
                    break
            if improved:
                break

        if not improved:
            break

    return best_map, best_count, best_solution


def count_solutions(area_map, limit=2, node_limit=2000000):
    """Count Bullpen solutions, stopping once count reaches limit."""
    flat = [cell for row in area_map for cell in row]
    area_total = [0] * AREAS
    for a in flat:
        area_total[a] += 1

    row_cnt = [0] * N
    col_cnt = [0] * N
    area_cnt = [0] * AREAS
    area_visited = [0] * AREAS
    board = [0] * TOTAL
    first_solution = [None]
    count = [0]
    nodes = [0]

    def dfs(idx):
        nodes[0] += 1
        if nodes[0] > node_limit:
            return
        if count[0] >= limit:
            return

        if idx == TOTAL:
            count[0] += 1
            if first_solution[0] is None:
                first_solution[0] = board[:]
            return

        r, c = idx_to_rc(idx)
        a = flat[idx]
        rem_r = N - 1 - c
        rem_c = N - 1 - r
        rem_a = area_total[a] - area_visited[a] - 1

        can_cow = (
            row_cnt[r] < TARGET
            and col_cnt[c] < TARGET
            and area_cnt[a] < TARGET
            and all(board[nb] == 0 for nb in NEIGHBORS8_PREV[idx])
        )

        if can_cow:
            board[idx] = 1
            row_cnt[r] += 1
            col_cnt[c] += 1
            area_cnt[a] += 1
            area_visited[a] += 1
            dfs(idx + 1)
            area_visited[a] -= 1
            area_cnt[a] -= 1
            col_cnt[c] -= 1
            row_cnt[r] -= 1
            board[idx] = 0

        can_empty = (
            row_cnt[r] + rem_r >= TARGET
            and col_cnt[c] + rem_c >= TARGET
            and area_cnt[a] + rem_a >= TARGET
        )

        if can_empty:
            area_visited[a] += 1
            dfs(idx + 1)
            area_visited[a] -= 1

    dfs(0)
    return count[0], first_solution[0], nodes[0]


def format_area_map(area_map):
    return "[\n" + ",\n".join(
        "    [" + ", ".join("{:1d}".format(value) for value in row) + "]"
        for row in area_map
    ) + "\n]"


def format_board(board):
    rows = []
    for r in range(N):
        values = board[r * N:(r + 1) * N]
        rows.append("    [" + ", ".join(str(value) for value in values) + "]")
    return "[\n" + ",\n".join(rows) + "\n]"


def write_batch(path, entries, seed):
    with open(path, "w") as f:
        f.write("# Generated by generate_area_map.py\n")
        f.write("# Each map is connected and has at least one Bullpen solution.\n")
        f.write("# solution_count is '1' for unique, or '2+' when more than one was found.\n")
        f.write("SEED = {!r}\n\n".format(seed))
        f.write("GENERATED_AREA_MAPS = [\n")
        for idx, entry in enumerate(entries):
            count, area_map, solution, nodes, attempt = entry
            shown_count = "1" if count == 1 else "2+"
            f.write("    {\n")
            f.write("        'id': {},\n".format(idx))
            f.write("        'attempt': {},\n".format(attempt))
            f.write("        'solution_count': {!r},\n".format(shown_count))
            f.write("        'solver_nodes': {},\n".format(nodes))
            f.write("        'area_map': {},\n".format(format_area_map(area_map).replace("\n", "\n        ")))
            f.write("        'one_solution': {},\n".format(format_board(solution).replace("\n", "\n        ")))
            f.write("    },\n")
        f.write("]\n")


def print_solution(area_map, solution):
    for r in range(N):
        row = []
        for c in range(N):
            idx = rc_to_idx(r, c)
            if solution and solution[idx]:
                row.append(" B")
            else:
                row.append(" {}".format(area_map[r][c]))
        print(" ".join(row))


def main():
    parser = argparse.ArgumentParser(
        description="Generate a connected Bullpen area_map and prefer maps with one unique solution."
    )
    parser.add_argument("--seed", type=int, default=None)
    parser.add_argument("--tries", type=int, default=1000)
    parser.add_argument("--count", type=int, default=1)
    parser.add_argument("--output", default=None)
    parser.add_argument("--node-limit", type=int, default=2000000)
    parser.add_argument("--print-every", type=int, default=25)
    parser.add_argument(
        "--base-count",
        action="store_true",
        help="Print the number of row/column/no-touch base solutions and exit.",
    )
    parser.add_argument(
        "--fast-count",
        action="store_true",
        help="Count candidate maps with precomputed base solutions instead of DFS.",
    )
    parser.add_argument(
        "--polish-steps",
        type=int,
        default=0,
        help="After building a solvable map, try this many local moves to reduce solution count.",
    )
    parser.add_argument(
        "--repair-passes",
        type=int,
        default=0,
        help="Try targeted moves that preserve the planted solution and remove alternates.",
    )
    parser.add_argument(
        "--unique-only",
        action="store_true",
        help="Collect only area maps with exactly one Bullpen solution.",
    )
    parser.add_argument(
        "--unplanted",
        action="store_true",
        help="Use fully random connected regions instead of planting a valid solution first.",
    )
    args = parser.parse_args()

    rng = random.Random(args.seed)
    started = time.time()
    best = None
    found_entries = []
    seen_maps = set()

    if args.base_count:
        solutions = get_base_solutions()
        print("base_solutions={}".format(len(solutions)))
        return

    for attempt in range(1, args.tries + 1):
        planted = None
        if args.unplanted:
            area_map = generate_connected_area_map(rng)
        else:
            planted = generate_solution_board(rng)
            area_map = generate_area_map_from_solution(planted, rng) if planted else None

        if area_map is None or not is_connected_area_map(area_map):
            if args.print_every and attempt % args.print_every == 0:
                print("attempt {}: failed to build candidate map".format(attempt))
            continue

        if args.polish_steps and planted:
            area_map, polished_count, polished_solution = hill_climb_unique(
                area_map,
                rng,
                planted,
                steps=args.polish_steps,
            )
            if args.repair_passes:
                area_map, polished_count, polished_solution = repair_against_alternates(
                    area_map,
                    planted,
                    rng,
                    passes=args.repair_passes,
                )
            if polished_count == 1:
                count, solution, nodes = polished_count, polished_solution, len(get_base_solutions())
            else:
                count, solution, nodes = polished_count, polished_solution, len(get_base_solutions())
                if count > 0 and (best is None or count < best[0]):
                    best = (count, area_map, solution, nodes, attempt)
                if args.unique_only:
                    if args.print_every and attempt % args.print_every == 0:
                        print("attempt {}: polished solution_count={}".format(attempt, count))
                    continue
                # Fall through to normal acceptance for non-unique batch mode.
                map_key = tuple(cell for row in area_map for cell in row)
                accepted = count == 1 if args.unique_only else count > 0
                if accepted and map_key not in seen_maps:
                    seen_maps.add(map_key)
                    found_entries.append((count, area_map, solution, nodes, attempt))
                    shown_count = "1" if count == 1 else "2+"
                    print("collected {}/{} at attempt {}: solution_count={}, nodes={}".format(
                        len(found_entries), args.count, attempt, shown_count, nodes
                    ))
                if len(found_entries) >= args.count:
                    elapsed = time.time() - started
                    print("Collected {} solvable area_map(s) in {:.2f}s".format(len(found_entries), elapsed))
                    if args.output:
                        write_batch(args.output, found_entries, args.seed)
                        print("Wrote {}".format(args.output))
                    return
                continue
        else:
            count = None

        if count is not None:
            pass
        elif args.fast_count:
            count, solution, nodes = count_solutions_from_base(area_map, limit=2)
        else:
            count, solution, nodes = count_solutions(
                area_map,
                limit=2,
                node_limit=args.node_limit,
            )

        if count > 0 and (best is None or count < best[0]):
            best = (count, area_map, solution, nodes, attempt)

        map_key = tuple(cell for row in area_map for cell in row)
        accepted = count == 1 if args.unique_only else count > 0
        if accepted and map_key not in seen_maps:
            seen_maps.add(map_key)
            found_entries.append((count, area_map, solution, nodes, attempt))
            shown_count = "1" if count == 1 else "2+"
            print("collected {}/{} at attempt {}: solution_count={}, nodes={}".format(
                len(found_entries), args.count, attempt, shown_count, nodes
            ))

        if len(found_entries) >= args.count:
            elapsed = time.time() - started
            print("Collected {} solvable area_map(s) in {:.2f}s".format(len(found_entries), elapsed))
            if args.output:
                write_batch(args.output, found_entries, args.seed)
                print("Wrote {}".format(args.output))
            elif args.count == 1:
                count, area_map, solution, nodes, attempt = found_entries[0]
                print("\narea_map = " + format_area_map(area_map))
                print("\nOne solution (B = bull/cow):")
                print_solution(area_map, solution)
            return

        if args.print_every and attempt % args.print_every == 0:
            shown_count = "2+" if count >= 2 else str(count)
            print("attempt {}: solution_count={}, nodes={}".format(attempt, shown_count, nodes))

    if found_entries and args.output:
        write_batch(args.output, found_entries, args.seed)
        print("Wrote {} partial map(s) to {}".format(len(found_entries), args.output))
        return

    print("Could not collect {} solvable map(s) in {} tries.".format(args.count, args.tries))
    if best is None:
        print("No solvable map was found either. Try increasing --tries or --node-limit.")
        return

    count, area_map, solution, nodes, attempt = best
    shown_count = "2+" if count >= 2 else str(count)
    print("\nBest solvable map found at attempt {}: solution_count={}, nodes={}".format(attempt, shown_count, nodes))
    print("\narea_map = " + format_area_map(area_map))
    print("\nOne solution (B = bull/cow):")
    print_solution(area_map, solution)


if __name__ == "__main__":
    main()
