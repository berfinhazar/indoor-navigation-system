"""Nonnegative weighted, undirected navigation graphs (pixel distances)."""
import heapq
import math


def dijkstra(graph, start, goal, *, allowed_statuses=('plan_reviewed',)):
    nodes = {node['id'] for node in graph['nodes']}
    if start not in nodes or goal not in nodes:
        raise ValueError('Unknown start or goal')
    adjacency = {node: [] for node in nodes}
    for edge in graph['edges']:
        weight = edge['weight']
        if not math.isfinite(weight) or weight < 0:
            raise ValueError('Weights must be finite and nonnegative')
        if edge['source'] not in nodes or edge['target'] not in nodes:
            raise ValueError('Unknown edge endpoint')
        if edge.get('status') not in allowed_statuses:
            continue
        adjacency[edge['source']].append((edge['target'], weight))
        adjacency[edge['target']].append((edge['source'], weight))
    queue, distances, previous = [(0, start)], {start: 0}, {}
    while queue:
        distance, node = heapq.heappop(queue)
        if distance != distances[node]:
            continue
        if node == goal:
            path = [goal]
            while path[-1] != start:
                path.append(previous[path[-1]])
            return list(reversed(path)), distance
        for neighbor, weight in adjacency[node]:
            candidate = distance + weight
            if candidate < distances.get(neighbor, math.inf):
                distances[neighbor], previous[neighbor] = candidate, node
                heapq.heappush(queue, (candidate, neighbor))
    raise ValueError('No reviewed route between endpoints')
