"""Runs all Totemruf tests outside the game.

Usage (from the repository root):
    pip install lupa
    python tools/run_tests.py

Runs the unit tests (tests/run.lua) under Lua 5.1 - the version of the WoW
client - and under Lua 5.4 to catch version-specific code, then the client
smoke test (tests/smoke_client.lua) with a fake WoW API under Lua 5.1.
Exits with status 1 when anything fails.
"""
import importlib
import os
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")


def run(version, script, setup=""):
    """Runs a Lua script with lupa's runtime for the given Lua version."""
    try:
        lupa = importlib.import_module("lupa." + version)
    except ImportError:
        print(f"[skip] {script} under {version}: lupa.{version} is not available")
        return True
    runtime = lupa.LuaRuntime()
    print(f"== {script} ({runtime.eval('_VERSION')})")
    try:
        runtime.execute(f'{setup} dofile("{script}")')
        return True
    except Exception as err:  # lupa raises LuaError; os.exit raises SystemExit
        print(f"FAILED: {err}")
        return False


def main():
    os.chdir(ROOT)
    results = [
        run("lua51", "tests/run.lua", "arg = {};"),
        run("lua54", "tests/run.lua", "arg = {};"),
        run("lua51", "tests/smoke_client.lua"),
    ]
    if not all(results):
        sys.exit(1)
    print("all tests passed")


if __name__ == "__main__":
    main()
