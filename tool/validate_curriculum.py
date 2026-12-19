"""Valida o catálogo, compila os exemplos e compara os resultados em JDK 21."""

from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass
from pathlib import Path
from tempfile import TemporaryDirectory
import json
import re
import subprocess
import sys

from jsonschema import Draft202012Validator, FormatChecker

ROOT = Path(__file__).resolve().parents[1]
WORLD_PHASES = {"fundamentos": 5, "controle": 5, "poo": 5, "estaticas": 5, "ed1": 6}
LEGACY_ED1 = {"pilhas", "5-2", "5-3", "5-4"}
VARIABLE_PHASES = {"1-2", "1-3", "2-1", "2-2", "2-3", "3-1", "3-2", "4-2"}
REFERENCE_PHASES = {"3-3"}
ARRAY_PHASES = {"4-1", "4-3"}
SIMULATOR_APIS = {
    "stack": ("bottom_to_top", "push", {"push": "push", "peek": "peek", "pop": "pop"}),
    "queue": ("front_to_back", "offer", {"enqueue": "offer", "peek": "peek", "dequeue": "poll"}),
    "linked_list": (
        "head_to_tail", "addLast",
        {"inserirInicio": "addFirst", "inserirFim": "addLast", "removerInicio": "pollFirst", "peek": "peekFirst"},
    ),
    "call_stack": ("bottom_to_top", "push", {"call": "push", "return": "pop"}),
}


@dataclass(frozen=True)
class Scenario:
    label: str
    body: str
    stdout: str | None
    exception: str | None = None
    fault_line: int | None = None
    setup: dict | None = None


def unique_index(entries):
    indexed = {entry["id"]: entry for entry in entries}
    if len(indexed) != len(entries):
        raise ValueError("IDs repetidos")
    return indexed


def literal(value):
    return "null" if value is None else str(value)


def memory_scenario(exercise):
    scene, answer = exercise["scene"], exercise["answer"]
    structure = scene["structure"]
    orientation, initialize, methods = SIMULATOR_APIS[structure]
    assert scene["orientation"] == orientation
    if "capacity" in scene:
        assert 0 <= scene.get("initialHead", 0) < scene["capacity"]
        assert len(scene["initialValues"]) <= scene["capacity"]
    assert "finalHead" not in answer or "capacity" in scene
    actions = unique_index(scene["actions"])
    assert len(answer["operations"]) == len(answer["returns"])
    operations = [actions[key] for key in answer["operations"]]
    if "nodes" in scene:
        assert structure == "linked_list"
        assert {action["op"] for action in actions.values()} <= {
            "setNext", "setHead", "startCursor", "advanceCursor",
        }
        return linked_memory_scenario(exercise["id"], scene, answer, operations)
    assert {action["op"] for action in actions.values()} <= methods.keys()
    if scene.get("function") == "fatorial":
        return factorial_memory_scenario(exercise["id"], answer, operations)
    if "capacity" in scene:
        return circular_memory_scenario(exercise["id"], scene, answer, operations)
    collection = "LinkedList" if structure == "linked_list" else "ArrayDeque"
    lines = [f"Deque<Integer> data = new {collection}<>();"]
    lines += [f"data.{initialize}({value});" for value in scene["initialValues"]]
    for key in answer["operations"]:
        action = actions[key]
        method = methods[action["op"]]
        if "value" in action:
            lines.extend([f"data.{method}({action['value']});", 'System.out.println("null");'])
        else:
            lines.append(f"System.out.println(data.{method}());")
    final_values = list(answer["finalValues"])
    if orientation == "bottom_to_top":
        final_values.reverse()
    lines.append("System.out.println(data);")
    expected = [literal(value) for value in answer["returns"]]
    expected.append(str(final_values))
    return Scenario(
        exercise["id"], "\n".join(lines), "\n".join(expected) + "\n",
        setup={"imports": ["import java.util.*;"], "body": ""},
    )


def linked_memory_scenario(label, scene, answer, operations):
    nodes = unique_index(scene["nodes"])
    names = {"null": "null", **{key: f"node_{i}" for i, key in enumerate(nodes)}}
    assert "null" not in nodes
    for action in scene["actions"]:
        assert action.get("node", "null") in names, label
        assert action.get("target", "null") in names, label
    lines = [f"No {names[key]} = new No({node['value']});" for key, node in nodes.items()]
    lines += [f"{names[key]}.prox = {names[node['next']]};" for key, node in nodes.items()]
    lines += [
        f"No head = {names[scene['head']]}, atual = null;",
        'System.out.println(percurso(head));',
    ]
    for action in operations:
        operation = action["op"]
        if operation == "setNext":
            lines += [f"{names[action['node']]}.prox = {names[action['target']]};",
                      'System.out.println("null");']
        elif operation == "setHead":
            lines += [f"head = {names[action['target']]};", 'System.out.println("null");']
        elif operation == "startCursor":
            lines += ["atual = head;", "System.out.println(valor(atual));"]
        elif operation == "advanceCursor":
            lines += ["if (atual != null) atual = atual.prox;", "System.out.println(valor(atual));"]
    lines.append("System.out.println(percurso(head));")
    outputs = [str(scene["initialValues"]), *map(literal, answer["returns"]), str(answer["finalValues"])]
    return Scenario(
        label, "\n".join(lines), "\n".join(outputs) + "\n",
        setup={"imports": ["import java.util.*;"], "body": "", "members": """
static class No {
    final int dado;
    No prox;
    No(int dado) { this.dado = dado; }
}
static Integer valor(No no) { return no == null ? null : no.dado; }
static List<Integer> percurso(No head) {
    List<Integer> resultado = new ArrayList<>();
    Set<No> visitados = Collections.newSetFromMap(new IdentityHashMap<>());
    for (No atual = head; atual != null; atual = atual.prox) {
        if (!visitados.add(atual)) throw new IllegalStateException("Ciclo");
        resultado.add(atual.dado);
    }
    return resultado;
}"""},
    )


def factorial_memory_scenario(label, answer, operations):
    assert operations and operations[0]["op"] == "call", label
    assert answer["finalValues"] == [], label
    assert all(1 <= action["value"] <= 12 for action in operations if action["op"] == "call")
    outputs = [
        f"call:{action['value']}" if action["op"] == "call" else f"return:{value}"
        for action, value in zip(operations, answer["returns"], strict=True)
    ]
    assert all(
        value is None if action["op"] == "call" else value is not None
        for action, value in zip(operations, answer["returns"], strict=True)
    ), label
    return Scenario(
        label, f"fatorial({operations[0]['value']});", "\n".join(outputs) + "\n",
        setup={"imports": [], "body": "", "members": """
static int fatorial(int n) {
    System.out.println("call:" + n);
    int resultado = n == 1 ? 1 : n * fatorial(n - 1);
    System.out.println("return:" + resultado);
    return resultado;
}"""},
    )


def circular_memory_scenario(label, scene, answer, operations):
    capacity = scene["capacity"]
    lines = [f"Fila fila = new Fila({capacity}, {scene.get('initialHead', 0)});"]
    lines += [f"fila.enqueue({value});" for value in scene["initialValues"]]
    for action in operations:
        operation = action["op"]
        if operation == "enqueue":
            lines += [f"fila.enqueue({action['value']});", 'System.out.println("null");']
        else:
            lines.append(f"System.out.println(fila.{operation}());")
    lines.append("System.out.println(fila.ordem());")
    outputs = [*map(literal, answer["returns"]), str(answer["finalValues"])]
    if "finalHead" in answer:
        assert 0 <= answer["finalHead"] < capacity, label
        lines.append("System.out.println(fila.inicio);")
        outputs.append(str(answer["finalHead"]))
    return Scenario(
        label, "\n".join(lines), "\n".join(outputs) + "\n",
        setup={"imports": ["import java.util.*;"], "body": "", "members": """
static class Fila {
    final int[] slots;
    int inicio, fim, tamanho;
    Fila(int capacidade, int indice) {
        slots = new int[capacidade];
        inicio = fim = indice;
    }
    void enqueue(int valor) {
        if (tamanho == slots.length) throw new IllegalStateException("Fila cheia");
        slots[fim] = valor;
        fim = (fim + 1) % slots.length;
        tamanho++;
    }
    Integer dequeue() {
        if (tamanho == 0) return null;
        int valor = slots[inicio];
        inicio = (inicio + 1) % slots.length;
        tamanho--;
        return valor;
    }
    Integer peek() { return tamanho == 0 ? null : slots[inicio]; }
    List<Integer> ordem() {
        List<Integer> ordem = new ArrayList<>();
        for (int i = 0; i < tamanho; i++) ordem.add(slots[(inicio + i) % slots.length]);
        return ordem;
    }
}"""},
    )


def array_scenario(exercise):
    label = exercise["id"]
    values = list(exercise["initial"])
    steps, answer = exercise["steps"], exercise["answer"]
    assert len(steps) == len(answer), label
    outputs = []
    for step, indices in zip(steps, answer, strict=True):
        action = step["action"]
        count = 1 if action == "inspect" else 2
        lower, upper = step.get("range", (0, len(values) - 1))
        assert 0 <= lower <= upper < len(values), label
        assert len(indices) == len(set(indices)) == count, label
        assert all(lower <= i <= upper for i in indices), label
        if action == "swap":
            first, second = indices
            values[first], values[second] = values[second], values[first]
        outputs.append(",".join(map(str, indices)))
    assert values == exercise["finalValues"], label
    outputs.append(str(values))
    return Scenario(label, exercise["code"], "\n".join(outputs) + "\n")


def exercise_scenario(exercise):
    label, kind, answer = exercise["id"], exercise["type"], exercise["answer"]
    if kind == "memory_sim":
        return memory_scenario(exercise)
    if kind == "variable_sim":
        steps = exercise["steps"]
        assert len(steps) == len(answer), label
        assert all(value in step["choices"] for step, value in zip(steps, answer)), label
        return Scenario(label, exercise["code"], "\n".join(answer) + "\n")
    if kind == "reference_sim":
        targets = unique_index(exercise["objects"])
        assert len(targets) == len({entry["label"] for entry in targets.values()}), label
        assert len(exercise["steps"]) == len(answer), label
        assert set(answer) <= targets.keys() | {"null"}, label
        return Scenario(label, exercise["code"], "\n".join(answer) + "\n")
    if kind == "array_sim":
        return array_scenario(exercise)
    if kind == "trace":
        options = unique_index(exercise["options"])
        assert len({entry["text"] for entry in options.values()}) == 3
        return Scenario(label, exercise["code"], options[answer]["text"].rstrip("\n") + "\n")
    if kind == "parsons":
        blocks = unique_index(exercise["blocks"])
        assert len({entry["text"] for entry in blocks.values()}) == len(blocks)
        assert set(answer) == blocks.keys() and len(answer) == len(blocks), exercise["id"]
        return Scenario(label, "\n".join(blocks[key]["text"] for key in answer), exercise["stdout"])
    if kind == "fill_blank":
        code = exercise["code"]
        markers = re.findall(r"\{\{([a-z][a-z0-9_-]*)\}\}", code)
        assert sorted(markers) == sorted(exercise["slots"]) == sorted(answer.keys())
        assert len(answer.values()) == len(set(answer.values()))
        tokens = unique_index(exercise["tokens"])
        assert len({entry["text"] for entry in tokens.values()}) == len(tokens)
        body = re.sub(r"\{\{([a-z][a-z0-9_-]*)\}\}", lambda item: tokens[answer[item[1]]]["text"], code)
        return Scenario(label, body, exercise["stdout"])
    lines = exercise["lines"]
    unique_index(lines)
    fault = next(i for i, line in enumerate(lines, 1) if line["id"] == answer)
    return Scenario(label, "\n".join(line["text"] for line in lines), None, exercise["exception"], fault)


def validate_catalog(paths, require_complete):
    schema = json.loads((ROOT / "licao.schema.json").read_text())
    Draft202012Validator.check_schema(schema)
    validator = Draft202012Validator(schema, format_checker=FormatChecker())
    lessons = []
    for path in paths:
        lesson = json.loads(path.read_text())
        for error in validator.iter_errors(lesson):
            raise ValueError(f"{path.name} {error.json_path}: {error.message}")
        key = lesson["phaseId"]
        card = lesson.get("pocketCard", {})
        assert card.get("unlockAfterPhaseId") == key, path
        assert {"article", "video"} == {link["type"] for link in card.get("recursos_extras", [])}, path
        assert len(lesson["cards"]) > 0
        exercises = unique_index(lesson["exercises"])
        kinds = Counter(item["type"] for item in exercises.values())
        assert set(kinds) >= {"trace", "parsons", "fill_blank", "spot_error"}, path
        if path.stem in LEGACY_ED1:
            assert kinds["memory_sim"] == 1, path
        for variant, phases in (
            ("variable_sim", VARIABLE_PHASES),
            ("reference_sim", REFERENCE_PHASES),
            ("array_sim", ARRAY_PHASES),
        ):
            if path.stem in phases:
                assert kinds[variant] == 1, path
        if path.stem in VARIABLE_PHASES | REFERENCE_PHASES | ARRAY_PHASES:
            assert len(lesson["cards"]) == 3 and "code" in card, path
        scenarios = [
            Scenario(f"card-{i}", item["code"], item["stdout"])
            for i, item in enumerate(lesson["cards"], 1)
        ]
        scenarios.extend(exercise_scenario(item) for item in exercises.values())
        for item in exercises.values():
            coaching = item.get("coaching")
            if require_complete:
                assert coaching and "transfer" in coaching, (path, item["id"])
            if coaching:
                scenarios.append(Scenario(
                    f'{item["id"]}-revisao', coaching["code"], coaching["output"]
                ))
        if "code" in card:
            scenarios.append(Scenario("cartao-de-bolso", card["code"], card["stdout"]))
        lessons.append((lesson, scenarios))
    assert len({item["id"] for item, _ in lessons}) == len(lessons)
    assert len({item["phaseId"] for item, _ in lessons}) == len(lessons)
    if require_complete:
        assert Counter(item["worldId"] for item, _ in lessons) == WORLD_PHASES
    return lessons


def java_sources(lessons, root):
    cases = []
    for lesson, scenarios in lessons:
        for scenario in scenarios:
            package = f"case_{len(cases)}"
            folder = root / package
            folder.mkdir()
            path = folder / "Main.java"
            setup = scenario.setup or lesson["setup"]
            prefix = [
                f"package {package};",
                *setup["imports"],
                "class Main {",
                *setup.get("members", "").splitlines(),
                "public static void main(String[] args) {",
                *setup["body"].splitlines(),
            ]
            path.write_text("\n".join([*prefix, scenario.body, "}", "}", ""]))
            line = len(prefix) + (scenario.fault_line or 0)
            cases.append((lesson["id"], scenario, package, path, setup.get("stdin", ""), line))
    return cases


def check_case(root, case):
    lesson, scenario, package, _, stdin, line = case
    execution = subprocess.run(
        ["java", "-XX:MaxJavaStackTraceDepth=0", "-cp", str(root), f"{package}.Main"], input=stdin,
        text=True, capture_output=True, timeout=10, check=False,
    )
    if scenario.exception:
        success = (
            execution.returncode != 0
            and "java." in execution.stderr
            and scenario.exception in execution.stderr
            and f".Main.main(Main.java:{line})" in execution.stderr
        )
    else:
        success = (
            execution.returncode == 0
            and execution.stdout.removesuffix("\n") == scenario.stdout.removesuffix("\n")
        )
    if not success:
        return (
            f"{lesson}/{scenario.label}, esperado {scenario.exception or scenario.stdout!r}, "
            f"resultado {execution.stdout[:300]!r} {execution.stderr[:300]!r}"
        )


def main():
    paths = [Path(arg) for arg in sys.argv[1:]]
    require_complete = not paths
    if require_complete:
        paths = [ROOT / "pilhas.json", *sorted((ROOT / "curriculum").glob("*.json"))]
    lessons = validate_catalog(paths, require_complete)
    with TemporaryDirectory(prefix="java-course-") as tmp:
        root = Path(tmp)
        cases = java_sources(lessons, root)
        compilation = subprocess.run(
            ["javac", "--release", "21", "-d", tmp, *(str(case[3]) for case in cases)],
            text=True, capture_output=True, check=False,
        )
        if compilation.returncode:
            errors = compilation.stderr
            for lesson, scenario, _, path, _, _ in cases:
                errors = errors.replace(str(path), f"{lesson}/{scenario.label}")
            raise SystemExit(errors)
        with ThreadPoolExecutor(max_workers=4) as pool:
            failures = [error for error in pool.map(lambda case: check_case(root, case), cases) if error]
        if failures:
            raise SystemExit("\n".join(failures))
    print(f"{len(lessons)} lições validadas pelo schema. {len(cases)} cenários conferidos em Java 21.")


if __name__ == "__main__":
    main()
