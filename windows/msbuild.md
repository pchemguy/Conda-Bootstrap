# Check the Windows build environment

[msbuild.bat](msbuild.bat) makes an installed Visual Studio C++ toolchain available in the current CMD session and checks the tools needed for native builds. It can verify an existing x86 or x64 developer prompt. When it sets up a fresh shell, it calls Microsoft's `vcvars64.bat` for an x64 target. If the compiler is missing, install the [Visual Studio C++ Build Tools](https://visualstudio.microsoft.com/visual-cpp-build-tools/) separately and rerun the check.

## Use the checker

**For a project Conda environment**, run [conda_far.bat](conda_far.md). The launcher calls its sibling `msbuild.bat` once after cache setup and before activating the target prefix. With `/cache`, the launcher returns before this step. If the checker is missing, the launcher warns and continues with activation. A failed check stops activation. On success, the launcher sets `DISTUTILS_USE_SDK=1` so setuptools can reuse the prepared toolchain.

**Before running the checker**, preserve any MSYS `link_.exe` backup you need. [Linker repair](#resolve-an-msys-and-msvc-linker-collision) can replace that file even during a standalone check if the active linker matches the local bootstrap pair. A later verification failure does not undo the change.

**For a standalone build**, start CMD with `cmd.exe /E:ON /V:ON` and run the following from the directory containing your copy of the harness. Command extensions and delayed expansion must be enabled when the checker starts.

```bat
call msbuild.bat
echo %ERRORLEVEL%
```

A build script beside the checker can then build a project from a working directory containing its NMake makefile.

```bat
@echo off
setlocal EnableExtensions EnableDelayedExpansion
call "%~dp0msbuild.bat"
if not "%ERRORLEVEL%"=="0" exit /b %ERRORLEVEL%
nmake.exe
```

**Exit status.** The final verification returns `0` when all required checks pass and `1` otherwise. It runs even if discovery found no activation script or the selected `vcvars64.bat` reported an error. Use the final status to decide whether to build. Read the earlier messages to see which installation was found and what activation did.

## How the toolchain is selected

If `VSINSTALLDIR` is defined, the checker goes straight to verification. To select a different installation, start a clean CMD session with delayed expansion enabled and `VSINSTALLDIR` unset, then set `VCVARS` to the full path of its activation script. The checker searches in the following order.

| Order | Where the checker looks |
| --- | --- |
| 1 | Use `VCVARS` if defined. An existing `vcvarsall.bat` selects the sibling `vcvars64.bat`. If `VCVARS` is unset, use the first `where.exe vcvars64.bat` match. An unusable explicit value falls through to step 2. |
| 2 | Look under `%ProgramFiles%\Microsoft Visual Studio`, then `%ProgramFiles(x86)%\Microsoft Visual Studio`, then `%~d0\dev\Microsoft Visual Studio` on the checker's drive. Under each root, visit version directories in descending name order and take the first edition containing `VC\Auxiliary\Build\vcvars64.bat`. |
| 3 | Look for `MSBuildTools`, then `BuildTools`, one directory above the checker. Repeat under `\dev` on the checker's drive. |
| 4 | Check the installation roots named by `MSBUILDTOOLS`, `BUILDTOOLS`, then `MSBUILD`. Each must contain `VC\Auxiliary\Build\vcvars64.bat`. |

For a checker at `D:\Projects\Example\msbuild.bat`, the third search root in step 2 is `D:\dev\Microsoft Visual Studio`.

The checker calls the first candidate once, with `VSCMD_SKIP_SENDTELEMETRY=1`, then verifies the resulting shell. The vendor script's environment changes, the telemetry setting, and the checker's top-level variables remain in the caller's scope. Set `NO_COLOR=1` or `NOCOLOR=1` for plain diagnostics.

A direct call sets `EXIT_STATUS` to the verification result. When `conda_far.bat` calls the checker, the launcher reuses and clears that variable. Read `ERRORLEVEL` immediately after the script you called returns.

## What verification checks

| Check | Passing condition |
| --- | --- |
| Visual Studio environment | `VisualStudioVersion` is defined, `VCINSTALLDIR` exists, and `VSCMD_ARG_TGT_ARCH` is `x86` or `x64`. |
| Commands | `where.exe` finds `nmake.exe`, `cl.exe`, `link.exe`, `lib.exe`, `dumpbin.exe`, and `curl.exe`. The checker reports the first path for each. A missing `tclsh.exe` gives a warning. |
| Microsoft linker | `link.exe` and `cl.exe` resolve to the same directory. The output of `link.exe /?` contains `Microsoft (R) Incremental Linker` or `/INCREMENTAL` (case-insensitive). See the [collision workflow](#resolve-an-msys-and-msvc-linker-collision). |
| [ICU for SQLite builds](#check-conda-icu-before-building-sqlite) | With `USE_ICU=1`, the checker has a sibling `sqlite_msbuild.bat` and no sibling `conda_far.bat`. `CONDA_PREFIX` identifies an active Conda environment whose versioned ICU common DLLs match the MSVC target. |

## Resolve an MSYS and MSVC linker collision

MSYS provides a file-link utility named `link.exe`. If CMD finds it before the Microsoft linker, native builds invoke the wrong program. The checker also looks for a dormant collision. The Microsoft linker may be first when the check runs, but the MSYS utility can take precedence once Conda updates `PATH`.

Only `conda_far.bat` sets `__CONDA_PREFIX`. This launcher marker identifies the target installation before activation, while `CONDA_PREFIX` is still unset. A parent CMD can retain the marker after a [no-argument launch with delayed expansion off](conda_far.md#open-an-interactive-development-session). A later check that inherits the marker can attempt repair of a matching dormant linker. For a standalone check without the marker, start from a clean prompt.

**Verification (`:VERIFY_MS_LINKER`)**

1. The checker compares the directories of the resolved `cl.exe` and `link.exe`. A mismatch fails verification before the help check, even for a Microsoft linker from another toolset. The resolved `link.exe` becomes the repair candidate.
2. If the directories match, the checker scans only the immediate subdirectories beside `msbuild.bat`. For each `<name>` it looks for both `<name>.bat` and `<name>\Library\usr\bin\link.exe`. This search is independent of the working directory and `__CONDA_PREFIX`. For example, `D:\Dev\MyProject\msbuild.bat` pairs `D:\Dev\MyProject\Anaconda.bat` with `D:\Dev\MyProject\Anaconda\Library\usr\bin\link.exe`.
3. If the checker finds the local MSYS utility, it warns that activation may change the linker. With `__CONDA_PREFIX` defined, the detected local path becomes the repair candidate. Without the marker, the checker leaves the local file untouched and continues with the current linker.
4. If there is no repair candidate yet, the checker runs `link.exe /?` and looks for either of the Microsoft linker strings listed above. A match completes linker verification. Otherwise the resolved `link.exe` becomes the repair candidate.

**Repair (`:REPAIR_MS_LINKER`)**

The checker compares the candidate's full path with the expected path below, ignoring case. On a mismatch, the checker reports the expected and detected paths and returns failure without deleting or renaming any files.

| Launcher marker | Expected path |
| --- | --- |
| `__CONDA_PREFIX` defined | `%__CONDA_PREFIX%\Library\usr\bin\link.exe`. The launcher has already selected the target installation. |
| `__CONDA_PREFIX` absent | The MSYS linker found beside this copy of `msbuild.bat` using the bootstrap pair above. If no pair exists, repair fails. |

Once the paths match, the checker **deletes any existing `link_.exe`** in the candidate's directory, then renames `link.exe` to `link_.exe`. A failed deletion or rename stops recovery. There is no rollback. If the rename fails, the old backup is lost. If the next check fails, the rename remains in effect.

**Re-verification**

After the rename, the checker resolves only `link.exe` again and repeats `:VERIFY_MS_LINKER` using the original `cl.exe` path. The newly resolved linker must share the compiler's directory and pass the Microsoft help check. The checker makes only one repair attempt.

If you see `__CONDA_PREFIX linker mismatch`, compare the `Expected` and `Detected` paths. The same message can appear when the marker is absent. An empty `Expected` path means the checker found no matching local pair.

For a conflict in the current shell, inspect the search order in that CMD session. Correct the directory taking precedence and rerun the checker.

```bat
where.exe cl.exe
where.exe link.exe
link.exe /?
```

You can also run `msbuild.bat` in the activated shell to verify the updated `PATH`. This second call is optional for a normal launch.

## Check Conda ICU before building SQLite

**Run `sqlite_msbuild.bat` from an activated Conda environment when building SQLite with ICU.** The [SQLite MSVC build harness](https://github.com/pchemguy/SQLite-ICU-MinGW/tree/master/Current/MSVC) includes its own copy of `msbuild.bat`. The driver sets `USE_ICU=1` by default and calls that copy before staging ICU. The checker validates the ICU DLLs under `%CONDA_PREFIX%` on every ICU-enabled build, even when the harness can reuse staged files.

Leave `USE_ICU` unset when starting `Anaconda.bat` or `conda_far.bat`. The launcher checks MSVC before Conda sets `CONDA_PREFIX`, so an unconditional ICU check would stop activation. Enabling ICU verification only for `USE_ICU=1` lets both projects use one checker without maintaining a SQLite-specific variant or splitting the environment checks across scripts.

With `USE_ICU=1`, this version of `msbuild.bat` checks its own directory before inspecting DLLs. It requires `sqlite_msbuild.bat` beside `msbuild.bat` and rejects a sibling `conda_far.bat`. Changing the working directory cannot satisfy this check. The [checker in the SQLite harness at `f00089d`](https://github.com/pchemguy/SQLite-ICU-MinGW/blob/f00089de4ac957a1e6dda3a9154d5b1d61ad7ce5/Current/MSVC/msbuild.bat#L449) goes directly to the active prefix and DLL checks.

The build driver runs the check automatically. To run it separately for diagnostics, use the checker in the SQLite MSVC directory from an activated CMD session with delayed expansion enabled. In this example `D:\Dev\MyProject` stands for that directory, containing `sqlite_msbuild.bat` and its companion `msbuild.bat`.

```bat
set "USE_ICU=1"
call "D:\Dev\MyProject\msbuild.bat"
echo %ERRORLEVEL%
```

The checker inspects `%CONDA_PREFIX%\Library\bin` for names such as `icuuc76.dll`. At least one `icuuc<digits>.dll` must exist. For every match, `dumpbin.exe /nologo /headers` must report PE machine `14C` for x86 or `8664` for x64. A missing active prefix, missing DLL, unreadable machine field, or architecture mismatch fails verification. After the diagnostic, use `set "USE_ICU="` to clear the switch for later standalone calls in the same shell. The SQLite driver still applies its own default.
