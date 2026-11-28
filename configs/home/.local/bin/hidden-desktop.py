#!/usr/bin/env python3
"""Win+Shift+C: спрятать активное окно в special:magic / вернуть его обратно.

  * окно на обычном столе     -> уходит в скрытый (special:magic);
  * повторное нажатие         -> возвращается последнее спрятанное окно;
  * если скрытый стол открыт (Win+C) и в нём фокус -> возвращается то окно.

Hyprland 0.57: hyprctl dispatch больше не принимает строки вида
"movetoworkspace ...", вместо этого нужно вызвать hl.dispatch(диспетчер).
"""

import json
import pathlib
import subprocess

SPECIAL = "special:magic"
SPECIAL_NAME = "magic"
STATE = pathlib.Path.home() / ".cache" / "hypr-hidden-desktop.json"


def hyprctl(*args):
    result = subprocess.run(
        ["hyprctl", *args], capture_output=True, text=True, check=False
    )
    return result.stdout if result.returncode == 0 else ""


def json_cmd(*args):
    try:
        return json.loads(hyprctl(*args))
    except (json.JSONDecodeError, TypeError):
        return None


def lua_value(value):
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, (int, float)):
        return str(value)
    return json.dumps(value, ensure_ascii=False)


def lua_table(table):
    return "{" + ", ".join(f"{k} = {lua_value(v)}" for k, v in table.items()) + "}"


def dispatch(lua_dispatcher):
    return hyprctl("eval", f"hl.dispatch({lua_dispatcher})")


def move_window(address, workspace):
    # follow=false => movetoworkspacesilent: не переключаем стол/фокус.
    return dispatch(
        "hl.dsp.window.move("
        + lua_table(
            {"workspace": workspace, "window": f"address:{address}", "follow": False}
        )
        + ")"
    )


def focus_window(address):
    return dispatch("hl.dsp.focus(" + lua_table({"window": f"address:{address}"}) + ")")


def toggle_special():
    return dispatch(f"hl.dsp.workspace.toggle_special({json.dumps(SPECIAL_NAME)})")


def load_state():
    try:
        data = json.loads(STATE.read_text())
        if isinstance(data, dict) and isinstance(data.get("history"), list):
            return data
    except (OSError, json.JSONDecodeError):
        pass
    return {"history": []}


def save_state(state):
    STATE.parent.mkdir(parents=True, exist_ok=True)
    STATE.write_text(json.dumps(state, ensure_ascii=False, indent=2) + "\n")


def clients():
    return json_cmd("-j", "clients") or []


def monitors():
    return json_cmd("-j", "monitors") or []


def special_is_visible():
    return any(
        (m.get("specialWorkspace") or {}).get("name") == SPECIAL for m in monitors()
    )


def hide_special_if_empty():
    if not special_is_visible():
        return
    if any((c.get("workspace") or {}).get("name") == SPECIAL for c in clients()):
        return
    toggle_special()


def restore(address, state):
    client = next((c for c in clients() if c.get("address") == address), None)
    if not client:
        state["history"] = [e for e in state["history"] if e.get("address") != address]
        save_state(state)
        return

    entry = next((e for e in state["history"] if e.get("address") == address), None)
    workspace = entry.get("workspace") if entry else None

    # Окна, которые попали в скрытый стол до появления state-файла.
    if not workspace:
        for m in monitors():
            if m.get("id") == client.get("monitor"):
                active = m.get("activeWorkspace") or {}
                if active.get("type") == "normal" and active.get("name"):
                    workspace = active["name"]
                break
    if not workspace:
        workspace = "1"

    move_window(address, workspace)
    focus_window(address)
    state["history"] = [e for e in state["history"] if e.get("address") != address]
    save_state(state)
    hide_special_if_empty()


def hide(client, state):
    address = client.get("address")
    if not address:
        return
    workspace = client.get("workspace") or {}
    if workspace.get("type") == "special":
        return

    state["history"] = [e for e in state["history"] if e.get("address") != address]
    state["history"].append(
        {
            "address": address,
            "workspace": workspace.get("name") or str(workspace.get("id") or "1"),
        }
    )
    save_state(state)
    move_window(address, SPECIAL)
    hide_special_if_empty()


def main():
    state = load_state()
    alive = {c.get("address") for c in clients()}
    state["history"] = [e for e in state["history"] if e.get("address") in alive]

    active = json_cmd("activewindow", "-j") or {}
    address = active.get("address")
    workspace = active.get("workspace") or {}

    if address and workspace.get("type") == "special":
        restore(address, state)
    elif state["history"]:
        restore(state["history"][-1]["address"], state)
    elif address:
        hide(active, state)
    elif clients():
        # Фокуса нет — просто показать/спрятать скрытый стол.
        toggle_special()
    save_state(state)


if __name__ == "__main__":
    main()
