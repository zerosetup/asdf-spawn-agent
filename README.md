# asdf-spawn-agent

[asdf](https://asdf-vm.com/) plugin for
[spawn-agent](https://github.com/zerosetup/spawn-agent), the local Spawn backend.

## Requirements

- Linux (including WSL) or macOS with Bash and Git.
- Python 3.10 or newer with `venv` and `pip` support. On Ubuntu, install
  `python3-venv` if virtual environment creation fails.
- Network access to GitHub and the Python package index during installation.

Python must remain available at the path used to create the virtual environment.
Set `ASDF_SPAWN_AGENT_PYTHON` to a Python executable path to select a particular
interpreter; otherwise the plugin uses `python3` from `PATH`.

## Installation

```sh
asdf plugin add spawn-agent https://github.com/zerosetup/asdf-spawn-agent.git
asdf list all spawn-agent
asdf install spawn-agent latest
asdf set -u spawn-agent latest
spawn-agent --help
```

For asdf versions before 0.16, use `asdf global spawn-agent <version>` instead
of `asdf set -u`. To pin a project, run `asdf set spawn-agent <version>` in it.

For example, to choose Python explicitly:

```sh
ASDF_SPAWN_AGENT_PYTHON=/usr/bin/python3 asdf install spawn-agent 0.1.1
```

The plugin lists numeric `MAJOR.MINOR.PATCH` release tags in ascending order,
accepting upstream tags both with and without a leading `v`. It installs the
tagged source and its dependencies into an isolated virtual environment. Only
`spawn-agent` is exposed to asdf; Python and pip are not shimmed.
Branch/ref installs and prerelease tags are not supported.

## Run

Configure `ANTHROPIC_API_KEY` or authenticate with `claude login`, then run:

```sh
spawn-agent serve
```

The server defaults to `127.0.0.1:8000`. See the
[upstream documentation](https://github.com/zerosetup/spawn-agent#readme) for
configuration and authentication details. This plugin installs the CLI; daemon
service setup is a separate step.

## Development

```sh
bash -n bin/list-all bin/download bin/install
bash tests/plugin.bash
```

The tests use local Git fixtures and a fake Python executable; they require no
network or installed spawn-agent dependencies.

## License

This plugin is distributed under the [MIT License](LICENSE). The upstream
application and its dependencies retain their respective licenses.
