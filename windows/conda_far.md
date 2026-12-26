# Windows development environment activation

[conda_far.bat](conda_far.bat) prepares an existing Windows Python or Conda installation for development. It configures tool caches, loads MSVC when `msbuild.bat` is available, activates Python, and runs any local configuration scripts. It can initialize caches before bootstrap, launch an interactive session, prepare the caller's shell, or run a single command.

Activation changes the filesystem as well as the shell environment. See [Cache configuration](#cache-configuration) and [MSVC and the linker](#msvc-and-the-linker) for the paths it can replace.

## Prerequisites

- Use Windows CMD with command extensions enabled. Any argument, including `/nocolor`, requires delayed expansion in the caller. Start a CMD session with `cmd.exe /E:ON /V:ON`, or use `setlocal EnableExtensions EnableDelayedExpansion` in a calling batch file.
- Start from a clean shell. The script rejects a defined `CONDA_PREFIX` and any `python.exe` or `conda.bat` that `where.exe` finds in the working directory or on `PATH`.
- Leave `USE_ICU` unset for activation. Use `set "USE_ICU="` to clear a previous diagnostic setting. The [SQLite driver](msbuild.md#check-conda-icu-before-building-sqlite) enables its ICU check after activation.
- Activation modes require an installation containing `python.exe`, `condabin\conda.bat`, and `condabin\mamba.bat`. The default installation is `Anaconda` beside the script. `/cache` can run before the installation exists.
- The script needs write access to the selected cache root and permission to create directory junctions under `%LOCALAPPDATA%`.

## Workflows

Copy the contents of [windows/](./) into the local directory that will host the harness and environment. Run the CMD examples from that directory.

### Initialize caches before installing Python

In a clean CMD session with delayed expansion enabled, run:

```bat
call conda_far.bat /cache
```

A successful call returns `0` and leaves the selected cache root in `_CACHE` for the caller. This mode still checks for an existing Conda prefix or visible Python or Conda commands, then creates cache directories and replaces the profile cache junctions. It returns before validating the installation or calling the MSVC checker, activating Conda, running configuration scripts, or launching a command or child shell. Any `CONDA_BAT` and `MAMBA_BAT` paths exposed by this mode are provisional.

### Open an interactive development session

```bat
call conda_far.bat
```

After setup, the script looks for `far.bat` first and `far.exe` second. It includes the activated prefix in the FAR launch command. If neither launcher is found, it opens an interactive CMD and changes to `CONDA_PREFIX`. The child inherits the activated environment. What remains in the parent depends on the initial CMD setting.

- **Delayed expansion off (`/V:OFF`).** The launcher sets `__CONDA_PREFIX`, `CONDA_BAT` and `MAMBA_BAT` before it runs `setlocal EnableDelayedExpansion EnableExtensions`. When the launcher returns, activation ends and CMD restores the values set before `setlocal`. The parent retains the launcher marker and wrapper paths even though Conda is inactive.
- **Delayed expansion on (`/V:ON`).** The launcher uses the caller's scope. After FAR or the child CMD exits, the parent remains activated and the launcher marker has been cleared.

### Activate the caller for a build

For a build script placed beside the launcher, use its script-relative path.

```bat
@echo off
setlocal EnableExtensions EnableDelayedExpansion
call "%~dp0conda_far.bat" /batch
if not "%ERRORLEVEL%"=="0" exit /b %ERRORLEVEL%
python.exe --version
```

Run subsequent build commands in that same shell. When the caller uses `setlocal`, the activation is available within its local scope.

### Prepare an installation during bootstrap

[Anaconda.bat](Anaconda.bat) calls `conda_far.bat` at two points in the bootstrap workflow.

1. `/cache` prepares the cache root before the Micromamba and uv downloads. The bootstrap script uses the returned `_CACHE` for these downloads.
2. After creating the installation, the bootstrap script sets `_CONDA_PREFIX` to the new prefix and calls `/preactivate`. This performs the same activation as `/batch`, returns to the bootstrap script, and retains `_CACHE`, `CONDA_BAT`, and `MAMBA_BAT` for later steps.

### Run one command and return

From a clean CMD session with delayed expansion enabled:

```bat
call conda_far.bat /cli "python.exe --version"
```

The script activates the environment, runs the configuration files, and executes the supplied command using CMD `call`. It returns the command's status and leaves the caller activated. To limit activation to one command, put the call inside a batch file using `setlocal` as in the [build example](#activate-the-caller-for-a-build). The parser accepts `/cli "command"` and `/cli="command"`. For a command with nested quoting or shell metacharacters, put it in a batch file and pass a command that invokes that file.

### Use a custom installation or cache

From a clean CMD session with delayed expansion enabled:

```bat
set "_CONDA_PREFIX=D:\Dev\Conda"
set "_CACHE=D:\Dev\Cache"
call conda_far.bat /batch /nocolor
```

The cache override must already exist to be selected. See the [cache selection order](#cache-configuration).

`_CONDA_PREFIX` selects the installation to activate. The [dormant linker scan](msbuild.md#resolve-an-msys-and-msvc-linker-collision) still checks only immediate subdirectories beside `msbuild.bat` with a matching bootstrap file. For example, it can find `D:\Dev\Conda\Library\usr\bin\link.exe` this way only if the checker is in `D:\Dev` and `D:\Dev\Conda.bat` exists. A linker already visible to CMD is checked independently.

## Configuration

| Input | Effect |
| --- | --- |
| `_CONDA_PREFIX` | Selects the installation containing `python.exe` and the two activation wrappers. The default is `Anaconda` beside the script. |
| `_CACHE` | Uses an existing path as the cache root. Standalone `/cache` and `/preactivate` retain the resolved root for the caller. Ordinary `/batch` cleanup clears it. |
| `CONDA_PKGS_DIRS` | Uses a caller-supplied package cache path or defaults to `<cache root>\Python\pkgs`. The directory creation step treats a supplied value as one path. |
| `/nocolor`, `NOCOLOR`, `NO_COLOR` | Select plain text diagnostics. The option and `NO_COLOR` set `NOCOLOR=1`. |
| `JAVA_HOME` | Retains an existing value. Otherwise, the script sets it if it finds the bundled JVM under `Library\lib\jvm` or `Library\jre`. |
| `config_*.bat` | Calls each matching batch file beside `conda_far.bat` after activation and before the selected workflow continues. A nonzero result stops setup. |

The two shipped hooks overwrite existing settings during activation, including `/preactivate`. Neither runs during `/cache`.

- [config_claudeenv.bat](config_claudeenv.bat) sets `CLAUDE_CODE_GIT_BASH_PATH` to `%CONDA_PREFIX%\Library\bin\bash.exe`.
- [config_huggingface.bat](config_huggingface.bat) sets `HF_HOME` to `%USERPROFILE%\Downloads\.cache\huggingface` independently of `_CACHE`. It sets `HF_HUB_DISABLE_TELEMETRY`, `HF_HUB_DISABLE_UPDATE_CHECK` and `HF_XET_RECONSTRUCT_WRITE_SEQUENTIALLY` to `1`.

Option names are case-insensitive. The parser accepts `/`, `-`, or `--` prefixes and warns before skipping unrecognized tokens. Without a recognized mode option, it follows the interactive workflow. After parsing, `/cache` takes precedence over other mode options and returns after cache setup. In the activation flow, `/cli` runs before the return checks for `/batch` and `/preactivate`.

## Setup order and results

1. Parse options, select the prefix and set the wrapper paths. Then check delayed expansion. Only a no-argument launch can enable it locally.
2. Check for an active or visible Python or Conda environment. For activation modes, verify the three required installation files.
3. Configure cache directories and junctions. `/cache` returns at this point. Activation modes continue to the optional MSVC check.
4. Call the sibling `msbuild.bat` when present. A missing file produces a warning and skips MSVC setup. A nonzero result aborts activation. Success sets `DISTUTILS_USE_SDK=1` for builds that reuse the configured toolchain.
5. Call the selected `condabin\conda.bat` with `activate`. Use `PYTHON_HOME` as a fallback if the wrapper leaves `CONDA_PREFIX` unset. Check for `python.exe` under the resulting prefix and obtain `PYTHON_VERSION` from `python.exe --version`.
6. Check for the bundled JVM, run local configuration scripts, and continue in the selected mode.

Successful `/batch` and `/preactivate` leave the activated environment and wrapper paths available to the caller. `/cache` and `/preactivate` also return the cache root as `_CACHE`. The launcher uses `_SRC` and `_DST` for junction setup, preserving the caller's `SRC` and `DST`.

Read `ERRORLEVEL` immediately after the launcher returns. The launcher uses `EXIT_STATUS` during cache setup and after each configuration hook. `msbuild.bat` also writes its verification result there. Use a different variable name for any value you need to keep across the call.

Cleanup clears `EXIT_STATUS`, `_SRC`, `_DST`, the parsed arguments and the diagnostic labels `INFO`, `OKOK`, `WARN` and `ERROR` in the current scope. If a no-argument launch enables delayed expansion locally, CMD restores the values in effect when `setlocal` ran. The parent can therefore see `EXIT_STATUS=1` even after a successful session.

## Filesystem changes

### Cache configuration

The cache root is selected in the following order.

1. Use `_CACHE` when it already exists.
2. Otherwise, choose `\Downloads` on the script's drive if it exists, or `%USERPROFILE%\Downloads`.
3. Within that default selection, prefer an existing `CACHE` child of Downloads, then an existing `\CACHE` on the script's drive, then the Downloads directory itself.

The script checks whether it can create and remove a probe directory named `$$$_DELETEME_ACCESS_CHECK_$$$` under the selected root. It recursively removes a directory that already exists at that path before probing. If `\Temp` exists on the script's drive, the script sets `TEMP` and `TMP` to it.

| Variable | Path |
| --- | --- |
| `CONDA_PKGS_DIRS` | `<cache root>\Python\pkgs` by default |
| `PIP_CACHE_DIR` | `<cache root>\Python\pip\cache` |
| `UV_CACHE_DIR` | `<cache root>\Python\uv\cache` |
| `GIT_CACHE` | First existing `H:\GitHub` or `\GitHub` on the script's drive. Otherwise, `<cache root>\GitHub`. |
| `NPM_CONFIG_CACHE` | `<cache root>\npm` |
| `PNPM_HOME` | `<cache root>\pnpm` |
| `XDG_CACHE_HOME` | `<cache root>\pnpm-cache` |
| `ELECTRON_CACHE` | `<cache root>\electron` |
| `ELECTRON_BUILDER_CACHE` | `<cache root>\electron-builder` |
| `PLAYWRIGHT_BROWSERS_PATH` | `<cache root>\playwright` |

Both `/cache` and full activation configure the same cache paths. They create junctions at `%LOCALAPPDATA%\pip\cache` and `%LOCALAPPDATA%\uv\cache` pointing to the selected pip and uv caches. Before creating each junction, the script removes an existing entry at that cache path with `rmdir /S /Q`. An ordinary cache directory and its contents are deleted without migration.

### MSVC and the linker

The launcher sets `__CONDA_PREFIX` to the installation selected by `_CONDA_PREFIX` or, by default, `Anaconda` beside the launcher. In activation modes it calls its sibling `msbuild.bat` once after cache setup and before `condabin\conda.bat activate`. The checker independently looks for a local bootstrap script and its matching MSYS `link.exe`. This lets it detect a potential collision while CMD still resolves the Microsoft linker.

During launch, repair requires a full path match with `%__CONDA_PREFIX%\Library\usr\bin\link.exe`. On a match, the checker deletes any existing `link_.exe` in that directory, renames the validated `link.exe` to `link_.exe` and resolves `link.exe` again. The Microsoft linker must share the original compiler's directory and pass the help check. See the [MSVC collision workflow](msbuild.md#resolve-an-msys-and-msvc-linker-collision) for the path checks and diagnostic commands.

A failed verification stops the launcher. Success sets `DISTUTILS_USE_SDK=1` before Conda activation. A missing helper produces a warning and activation proceeds without a linker check. The `/cache` workflow returns before the helper call.

The launcher clears `__CONDA_PREFIX` before starting a command or interactive child and again during cleanup. In the [no-argument workflow](#open-an-interactive-development-session), CMD can restore the marker in the parent when the local scope ends. In the activated shell, you can run `msbuild.bat` again to check the updated `PATH`.

For an ICU-enabled SQLite build, run `sqlite_msbuild.bat` from the activated shell. The build driver calls its own copy of `msbuild.bat` with `USE_ICU=1` so the [ICU check](msbuild.md#check-conda-icu-before-building-sqlite) can use the active `CONDA_PREFIX`.

## Exit status and troubleshooting

| Outcome | Exit status |
| --- | --- |
| Successful `/cache`, `/batch`, or `/preactivate` | `0` |
| `/cli`, FAR, or interactive CMD completes | The command or child shell's status |
| Setup fails | A nonzero status, either `1` or the status of the failing step |

- **Delayed expansion disabled.** Enable it in the caller before passing options.
- **Python or Conda already visible.** Run `where.exe python.exe` and `where.exe conda.bat` in the launching shell. Check for an active `CONDA_PREFIX` and for executables or Windows app aliases found by the lookup.
- **A retry reports an active environment.** A direct `/cli` call or a failed configuration hook can leave Conda active in the caller. Retry from a clean prompt or end the calling batch file's local scope first.
- **Cache or junction setup fails.** Check the printed paths, write permissions, and any process holding the existing cache directory open.
- **MSVC or linker check fails.** Follow the verification and collision diagnostics in [msbuild.md](msbuild.md).
