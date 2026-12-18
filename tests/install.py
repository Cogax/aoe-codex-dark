"""Run the macOS installer against a disposable loopback dashboard."""

import os
import shutil
import socket
import subprocess as sp
import tempfile
import time
from pathlib import Path
from urllib.parse import urlsplit

REPO = Path(__file__).resolve().parents[1]


def test_install(home):
    aoe = shutil.which("aoe")
    if not aoe or not Path(aoe).is_absolute():
        raise RuntimeError("Put aoe on PATH first.")
    env = {
        "HOME": str(home),
        "PATH": f"{Path(aoe).parent}:/usr/bin:/bin:/usr/sbin:/sbin",
        "XDG_CONFIG_HOME": str(home / "config"),
        "XDG_DATA_HOME": str(home / "data"),
        "XDG_STATE_HOME": str(home / "state"),
        "XDG_CACHE_HOME": str(home / "cache"),
        "TMPDIR": str(home) + "/",
        "LANG": "en_US.UTF-8",
        "USER": os.environ["USER"],
    }

    def run(*args, success=True):
        result = sp.run(args, env=env, cwd=home, capture_output=True, text=True, timeout=120)
        if (result.returncode == 0) != success:
            raise RuntimeError(f"Unexpected status {result.returncode} for {args[0]}")
        return result.stdout + result.stderr

    def install(success=True, path=REPO):
        return run("/bin/bash", path / "install.sh", "--local", "--no-open", success=success)

    def address():
        result = sp.run([aoe, "--no-autostart", "url"], env=env, cwd=home,
                        capture_output=True, text=True, timeout=5)
        return urlsplit(result.stdout.strip()) if result.returncode == 0 else None

    themes = Path(run(aoe, "--no-autostart", "theme", "dir").strip())
    if home not in themes.resolve().parents or address() is not None:
        raise RuntimeError("Could not isolate the test dashboard.")
    app = home / "Applications/Agent of Empires.app"
    palette = themes / "codex-dark.toml"
    css = app / "Contents/Resources/codex-dark.css"
    executable = app / "Contents/MacOS/AoEDashboard"

    app.mkdir(parents=True)
    assert "different app" in install(False)
    app.rmdir()
    app.symlink_to(home)
    assert "symbolic link" in install(False)
    app.unlink()
    themes.mkdir(parents=True, exist_ok=True)
    palette.write_text("# Keep my changes")
    assert "edited" in install(False) and palette.read_text() == "# Keep my changes"
    palette.unlink()
    palette.symlink_to(home / "missing")
    assert "symbolic link" in install(False) and not (home / "missing").exists()
    palette.unlink()
    damaged = home / "package"
    damaged.mkdir()
    for name in ("install.sh", "codex-dark.toml", "codex-dark.css"):
        shutil.copyfile(REPO / name, damaged / name)
    (damaged / "codex-dark.css").write_text("unexpected bytes")
    assert "Checksum mismatch" in install(False, damaged)
    assert "aoe serve" in install(False)
    assert not app.exists() and not palette.exists()

    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    server = sp.Popen([aoe, "serve", "--foreground", "--no-open", "--port", str(port)],
                      env=env, cwd=home, stdout=sp.DEVNULL, stderr=sp.DEVNULL)
    try:
        for _ in range(80):
            endpoint = address()
            if endpoint or server.poll() is not None:
                break
            time.sleep(0.15)
        if not endpoint or endpoint.port != port or server.poll() is not None:
            raise RuntimeError("The disposable dashboard did not start.")
        assert 'name = "codex-dark"' not in run(aoe, "settings", "explain", "theme.name")
        assert "Verified the dashboard" in install()
        assert palette.read_bytes() == (REPO / "codex-dark.toml").read_bytes()
        assert css.read_bytes() == (REPO / "codex-dark.css").read_bytes()
        assert 'theme.name = "codex-dark"' in run(aoe, "settings", "explain", "theme.name")
        run("codesign", "--verify", "--strict", app)
        config = themes.parent / "config.toml"
        prior = config.read_bytes()
        assert "Previous app saved" in install()
        assert config.read_bytes() == prior
        assert "Verified the dashboard" in run(executable, "--check-theme")
        backups = home / "Library/Application Support/AoE Codex Dark/Backups"
        assert len(list(backups.glob("*/previous-bundle/Contents/MacOS/AoEDashboard"))) == 1
        original = css.read_text()
        css.write_text(original.replace("--thread: 48rem;", ""))
        run("codesign", "--force", "--sign", "-", app)
        assert "Could not confirm" in run(executable, "--check-theme", success=False)
        assert config.read_bytes() == prior
        css.write_text("modified")
        assert "current app has changed" in install(False)
        assert css.read_text() == "modified"
    finally:
        if server.poll() is None:
            server.terminate()
            server.wait(timeout=10)


if __name__ == "__main__":
    if not __debug__:
        raise RuntimeError("Run without Python optimization.")
    with tempfile.TemporaryDirectory(prefix="aoe test ", dir="/private/tmp") as temp:
        test_install(Path(temp))
    print("Installer checks passed.")
