import hashlib
import json
import os
import select
import subprocess
import sys

(
    out_dir,
    provider_claude_exe,
    provider_pi_exe,
    provider_pi_wasm,
    forge_exe,
    version,
    commit,
) = sys.argv[1:8]

# 与 upstream plugins/*/archon-plugin.json 一致的 manifest。
PROVIDER_CLAUDE_MANIFEST = {
    "schemaVersion": 1,
    "name": "provider-claude",
    "description": "Archon maintained Claude provider.",
    "kind": "provider",
    "executable": "archon-provider-claude",
}
PROVIDER_PI_MANIFEST = {
    "schemaVersion": 1,
    "name": "provider-pi",
    "description": "Archon maintained Pi provider.",
    "kind": "provider",
    "executable": "archon-provider-pi",
    "companions": ["photon_rs_bg.wasm"],
}
FORGE_MANIFEST = {
    "schemaVersion": 1,
    "name": "forge-github",
    "description": "Resolves GitHub repositories and reads qualified pull-request checks.",
    "kind": "forge",
    "executable": "archon-forge-github",
}


def sha256(path):
    digest = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def inspect_provider(executable):
    """跑 provider 的 initialize 握手拿 descriptor（ACP 协议对未知 host protocol 仍返回 descriptor）。"""
    proc = subprocess.Popen(
        [executable],
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
        text=True,
    )
    try:
        request = {
            "jsonrpc": "2.0",
            "id": 1,
            "method": "initialize",
            "params": {
                "protocolVersion": 1,
                "clientCapabilities": {
                    "fs": {"readTextFile": False, "writeTextFile": False},
                    "terminal": False,
                    "_meta": {"archon": {"protocol": 1}},
                },
            },
        }
        proc.stdin.write(json.dumps(request) + "\n")
        proc.stdin.flush()
        # readline 无超时；provider 挂住或改协议时必须 fail fast，否则 Nix 构建永久卡死。
        ready, _, _ = select.select([proc.stdout], [], [], 60)
        if not ready:
            raise RuntimeError("provider initialize timed out after 60s")
        line = proc.stdout.readline()
        if not line:
            raise RuntimeError("provider plugin closed before initialize response")
        response = json.loads(line)
        if "error" in response:
            raise RuntimeError(f"provider initialize failed: {response['error']}")
        return response["result"]["agentCapabilities"]["_meta"]["archon"]
    finally:
        proc.terminate()
        try:
            proc.wait(timeout=10)
        except subprocess.TimeoutExpired:
            proc.kill()
            proc.wait()


def write_receipt(relative_path, receipt):
    path = os.path.join(out_dir, relative_path)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        json.dump(receipt, f, indent=2, sort_keys=True)
        f.write("\n")


base = {
    "schemaVersion": 1,
    "tag": f"v{version}",
    "commit": commit,
    # nix 构建是确定性的；installedAt 仅展示用。
    "installedAt": "1970-01-01T00:00:00.000Z",
}

write_receipt(
    "provider-claude.json",
    {
        **base,
        "id": "coleam00/Archon/plugins/provider-claude",
        "manifest": PROVIDER_CLAUDE_MANIFEST,
        "files": [
            {"path": "archon-provider-claude", "sha256": sha256(provider_claude_exe)},
        ],
        "descriptor": inspect_provider(provider_claude_exe),
    },
)
write_receipt(
    "provider-pi.json",
    {
        **base,
        "id": "coleam00/Archon/plugins/provider-pi",
        "manifest": PROVIDER_PI_MANIFEST,
        "files": [
            {"path": "archon-provider-pi", "sha256": sha256(provider_pi_exe)},
            {"path": "photon_rs_bg.wasm", "sha256": sha256(provider_pi_wasm)},
        ],
        "descriptor": inspect_provider(provider_pi_exe),
    },
)
write_receipt(
    "forge-github.json",
    {
        **base,
        "id": "coleam00/Archon/plugins/forge-github",
        "manifest": FORGE_MANIFEST,
        "files": [
            {"path": "archon-forge-github", "sha256": sha256(forge_exe)},
        ],
    },
)
