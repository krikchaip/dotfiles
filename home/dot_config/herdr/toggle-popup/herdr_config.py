"""Read the Herdr settings that the plugin uses.

The plugin checks only the keys that it needs, so a wrong value in another
key does not stop popups.
"""

import os
import sys
import tomllib
from dataclasses import dataclass
from pathlib import Path

from herdr_api import config_dir

# Herdr's own defaults, used when the config does not set a value.
DEFAULT_PREFIX = ["ctrl+b"]
DEFAULT_SCROLLBACK = ["prefix+e"]
# [terminal] shell_mode values (src/config/model.rs:245-250 in Herdr 0.9.5).
SHELL_MODES = ("auto", "login", "non_login")
# The shell of a pane without default_shell and $SHELL (src/pane.rs:1982-1984).
FALLBACK_SHELL = "/bin/sh"


@dataclass
class HerdrConfig:
    """The parts of Herdr's config.toml that change popups."""

    prefix: list[str]
    scrollback: list[str]
    default_shell: str | None
    shell_mode: str = "auto"


def main_config_path():
    path = os.environ.get("HERDR_CONFIG_PATH")
    return Path(path) if path else config_dir() / "config.toml"


def _read(path):
    try:
        text = Path(path).read_text(encoding="utf-8")
    except FileNotFoundError:
        return {}
    try:
        return tomllib.loads(text)
    except ValueError as error:
        raise ValueError(f"{path}: {error}") from error


def _table(data, name, source):
    value = data.get(name, {})
    if not isinstance(value, dict):
        raise ValueError(f"{source}: [{name}] must be a table")
    return value


def _key_list(value, name, default):
    if value is None:
        return list(default)
    if isinstance(value, str):
        return [value]
    if isinstance(value, list) and all(isinstance(item, str) for item in value):
        return list(value)
    raise ValueError(f"{name} must be a key or a list of keys")


def herdr_config_from(data, source="config.toml"):
    """Check and return the values that the plugin needs from parsed Herdr config."""
    keys = _table(data, "keys", source)
    terminal = _table(data, "terminal", source)
    shell = terminal.get("default_shell")
    if shell is not None and not isinstance(shell, str):
        raise ValueError(f"{source}: [terminal] default_shell must be a string")
    mode = terminal.get("shell_mode", "auto")
    if mode not in SHELL_MODES:
        raise ValueError(f"{source}: [terminal] shell_mode must be one of "
                         f"{', '.join(SHELL_MODES)}")
    prefix = _key_list(keys.get("prefix"), f"{source}: [keys] prefix", DEFAULT_PREFIX)
    scrollback = _key_list(keys.get("edit_scrollback"), f"{source}: [keys] edit_scrollback",
                           DEFAULT_SCROLLBACK)
    return HerdrConfig(prefix=prefix or list(DEFAULT_PREFIX), scrollback=scrollback,
                       default_shell=shell, shell_mode=mode)


def read_main_config(path=None):
    """Read the prefix keys, scrollback keys, and default shell of Herdr's config."""
    path = path or main_config_path()
    return herdr_config_from(_read(path), path)


def pane_shell(config, env=None, platform=None):
    """The SHELL that Herdr gives a normal pane, or None when it keeps the server's.

    A popup program must see the SHELL of a normal pane: yazi's "open a
    shell" key runs $SHELL, for example. The toggle's own SHELL is not it:
    Herdr runs a popup command with the server's environment
    (src/pane.rs:2418-2436 in Herdr 0.9.5), and the server's SHELL is the
    login shell of the account, such as /bin/zsh.

    Herdr sets SHELL only for a login shell (src/pane.rs:2133-2137): "login"
    mode, or "auto" on macOS (src/pane.rs:2023-2032). The shell is
    default_shell, else $SHELL, else /bin/sh (src/pane.rs:1826-1846), as its
    path: a name is found on PATH (src/pane.rs:2052-2078). A shell that
    Herdr cannot find opens no pane there, so it gives None here too.
    `env` is the toggle's environment: the server's SHELL and PATH.
    """
    env = os.environ if env is None else env
    platform = sys.platform if platform is None else platform
    login = config.shell_mode == "login" or (config.shell_mode == "auto"
                                             and platform == "darwin")
    if not login:
        return None
    shell = ((config.default_shell or "").strip() or env.get("SHELL", "").strip()
             or FALLBACK_SHELL)
    if os.sep in shell:
        return shell if _executable_file(shell) else None
    for folder in env.get("PATH", "").split(os.pathsep):
        if folder:
            path = os.path.join(folder, shell)
            if _executable_file(path):
                return path
    return None


def _executable_file(path):
    return os.path.isfile(path) and os.access(path, os.X_OK)
