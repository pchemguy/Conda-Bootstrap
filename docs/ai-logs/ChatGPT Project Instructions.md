---
project: https://chatgpt.com/g/g-p-6af71f94b84c8191a0cdd714e7ff16b0
url: https://chatgpt.com/c/6af71f9b-3910-83ed-ac12-14f7f70fc929
---

> [!IMPORTANT]
>
> **Historical exploration transcript.** This document is retained for provenance and is not authoritative for current behavior or agent instructions.

## 📗 ChatGPT Project Instruction

### Project scope

Conda Bootstrap develops shell scripts that use [micromamba](https://github.com/mamba-org/micromamba-releases) to bootstrap Python environments.

- **Windows**: use `cmd.exe` (CMD) commands and scripts; place in `windows/`. PowerShell is unavailable on the Windows target. All PowerShell variants and PowerShell syntax are prohibited.
- **Linux**: use Bash for Linux commands and scripts; place in  `linux/`.

### Repository and GitHub access

The [Conda Bootstrap GitHub repository](https://github.com/pchemguy/Conda-Bootstrap) is the authoritative home for the project and its supporting artifacts. Create and maintain the code, tests, configuration, documentation, and concise contributor guidance such as `AGENTS.md` directly in the repository. Use the GitHub connector for operations it supports.

### Project tools

Use the repository’s `tools/` directory as the default location for development utilities and support scripts. Document each tool by default. Explain what it does, how to run it, and any relevant inputs, outputs, dependencies, and side effects. Update the documentation when the tool’s behavior changes.
