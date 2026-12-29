"""Use the tested RMX2121 MT6360 control for the existing OrangeFox action."""
import hashlib
import json
from pathlib import Path
import sys


def source(path, expected):
    raw = path.read_bytes().replace(b"\r\n", b"\n")
    if hashlib.sha256(raw).hexdigest() != expected:
        raise ValueError(f"Review new upstream flashlight code in {path.name}")
    return raw.decode()


gui = Path(sys.argv[1]) / "gui"
action = source(gui / "action.cpp", "d5ac22358bfab20af0dce0d1fe0c7cebe13050474545bf4b46985bcfa78c8bb1")
loop = source(gui / "gui.cpp", "44bb811523cc67a876ca22fb3947df19890349d35b512671ef4680ca481f962a")
start = action.index("int GUIAction::flashlightImpl(")
end = action.index("int GUIAction::calldeactivateprocess(", start)
if action[start:end].count("Flashlight file not found!") != 1:
    raise ValueError("Unexpected upstream flashlight implementation")
action = action[:start] + r'''#include "rmx2121_torch.h"

// The existing menu and shortcut both dispatch on the GUI thread.
static rmx2121::Torch rmx_torch;

void rmx2121_sync_torch() {
    if (!rmx_torch.active()) return;
    static time_t previous = -1;
    timespec now = {};
    if (clock_gettime(CLOCK_MONOTONIC, &now) || previous == now.tv_sec) return;
    previous = now.tv_sec;
    if (!rmx_torch.refresh()) DataManager::SetValue("of_flash_on", "0");
}

int GUIAction::flashlightImpl(std::string arg __unused)
{
    if (DataManager::GetStrValue(OF_FLASHLIGHT_ENABLE_STR) != "1") return 0;
    const bool turn_on = !rmx_torch.active();
    const bool ok = turn_on ? rmx_torch.start() : rmx_torch.stop();
    DataManager::SetValue("of_flash_on", rmx_torch.active() ? "1" : "0");
    if (!ok) {
        gui_print_color("warning", "RMX2121: MT6360 torch state could not be verified.\n");
    } else {
        LOGINFO("RMX2121: MT6360 torch %s\n", turn_on ? "on" : "off");
    }
    return 0;
}

''' + action[end:]
anchor = "\t\tloopTimer(input_timeout_ms);\n"
if loop.count(anchor) != 1:
    raise ValueError("GUI loop anchor missing or ambiguous")
loop = loop.replace(anchor, anchor + "\t\textern void rmx2121_sync_torch();\n\t\trmx2121_sync_torch();\n")
header = Path(__file__).with_name("rmx2121_torch.h").read_bytes().replace(b"\r\n", b"\n")
report = {}
for name, content in [("action.cpp", action.encode()), ("gui.cpp", loop.encode()), ("rmx2121_torch.h", header)]:
    (gui / name).write_bytes(content)
    report[name] = hashlib.sha256(content).hexdigest()
print(json.dumps(report, indent=2))
