#!/usr/bin/env python3
"""Static consistency checks for Kiwii (no PowerShell required).

Verifies the things that are easy to break by hand-editing:
  * version 2.0.0 agrees in the manifest, module, installer, README
    and CHANGELOG;
  * Export-ModuleMember, manifest FunctionsToExport and the functions
    actually defined in Kiwii.psm1 all match;
  * every command named in the README exists in the module;
  * theme/prompt names in the code appear in the README tables;
  * no beta tags or old-repository URLs survive outside the changelog
    history section;
  * .ps1/.psm1 files with non-ASCII text carry a UTF-8 BOM (Windows
    PowerShell 5.1 misreads them otherwise);
  * no PowerShell-7-only operators (ternary, ??, &&, ||) sneak in;
  * braces/parens are roughly balanced in the PowerShell sources;
  * wiki drafts and CI/release workflows exist and cover 5.1 + 7.

Run:  python3 tools/static_check.py     (exit 1 on any failure)
"""

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
VERSION = "2.0.0"
failures = []
checks = 0


def check(condition, message):
    global checks
    checks += 1
    if condition:
        print(f"  PASS  {message}")
    else:
        failures.append(message)
        print(f"  FAIL  {message}")


def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8-sig")


psm1 = read("src/Kiwii/Kiwii.psm1")
psd1 = read("src/Kiwii/Kiwii.psd1")
readme = read("README.md")
changelog = read("CHANGELOG.md")
install = read("Install.ps1")
uninstall = read("Uninstall.ps1")
tests = read("tests/Kiwii.Tests.ps1")

print("== Version consistency ==")
check(f"ModuleVersion = '{VERSION}'" in psd1, "manifest ModuleVersion is 2.0.0")
check(f"$script:KiwiiVersion = '{VERSION}'" in psm1, "module version variable is 2.0.0")
check(f"$script:KiwiiVersion = '{VERSION}'" in install, "installer version is 2.0.0")
check(VERSION in readme, "README mentions 2.0.0")
check(f"## [{VERSION}]" in changelog, "CHANGELOG has a 2.0.0 section")

print("== Exports ==")
defined = set(re.findall(r"^function\s+([A-Za-z]+-Kiwii\w+)", psm1, re.M))
export_block = psm1.split("Export-ModuleMember", 1)[1]
exported = set(re.findall(r"'([A-Za-z]+-Kiwii\w+)'", export_block))
manifest_block = psd1.split("FunctionsToExport", 1)[1].split(")", 1)[0]
manifest_exports = set(re.findall(r"'([A-Za-z]+-Kiwii\w+)'", manifest_block))
check(exported <= defined,
      f"every exported function is defined ({len(exported)} exported, "
      f"{len(defined - exported)} internal helpers)")
check(exported == manifest_exports, "Export-ModuleMember == manifest FunctionsToExport")

print("== README documents real commands ==")
readme_commands = set(re.findall(r"`([A-Za-z]+-Kiwii\w+)`", readme))
check(readme_commands <= defined,
      f"every Kiwii command in README exists (extra: {sorted(readme_commands - defined)})")
check(exported <= readme_commands,
      f"every exported command is in README (missing: {sorted(exported - readme_commands)})")

print("== Themes and prompts ==")
themes = re.findall(r"^\s+'(\w+)'\s+=\s+@\{\n\s+Primary", psm1, re.M)
styles_block = psm1.split("$script:PromptStyles", 1)[1].split("\n}", 1)[0]
styles = re.findall(r"^\s+'(\w+)'\s+=", styles_block, re.M)
check(len(themes) == 8, f"8 themes defined in code (found {themes})")
check(len(styles) == 6, f"6 prompt styles defined in code (found {styles})")
for name in themes + styles:
    check(f"`{name}`" in readme, f"{name} appears in the README tables")

print("== No beta leftovers ==")
for label, text in [("psm1", psm1), ("psd1", psd1), ("README", readme),
                    ("Install.ps1", install), ("Uninstall.ps1", uninstall)]:
    # tests/ is excluded on purpose: it asserts these strings are
    # absent from the banner, so it has to contain them itself.
    check("BETA" not in text, f"no 'BETA' tag in {label}")
    check("kiwii-ps" not in text, f"no old kiwii-ps URL in {label}")
    check("0.1.0-beta" not in text, f"no 0.1.0-beta version in {label}")
check("chambtai-sys/Kiwii" in readme and "chambtai-sys/Kiwii" in install,
      "one-liner/installer point at chambtai-sys/Kiwii")

print("== PowerShell 5.1 compatibility ==")
ps_files = ["src/Kiwii/Kiwii.psm1", "src/Kiwii/Kiwii.psd1", "Install.ps1",
            "Uninstall.ps1", "tests/Kiwii.Tests.ps1"]
for rel in ps_files:
    raw = (ROOT / rel).read_bytes()
    if any(b > 127 for b in raw):
        check(raw.startswith(b"\xef\xbb\xbf"), f"{rel} has non-ASCII text and a UTF-8 BOM")
    text = raw.decode("utf-8-sig")
    # Strip comment lines and quoted strings before hunting for operators,
    # so prose like "a && b" in help text cannot false-positive.
    code = "\n".join(
        re.sub(r"'[^']*'|\"[^\"]*\"", "''", line)
        for line in text.splitlines()
        if not line.strip().startswith("#")
    )
    check("??" not in code, f"{rel}: no null-coalescing operator")
    check("&&" not in code and "||" not in code, f"{rel}: no pipeline chain operators")
    check(not re.search(r"\$\w+\s*\?\s*[^:]+:", code), f"{rel}: no ternary operator")
    for open_c, close_c in [("{", "}"), ("(", ")"), ("[", "]")]:
        check(code.count(open_c) == code.count(close_c),
              f"{rel}: balanced {open_c}{close_c} ({code.count(open_c)} pairs)")

print("== Wiki, workflows, license ==")
for page in ["Home.md", "Getting-Started.md", "Themes-and-Prompts.md",
             "FAQ.md", "_Sidebar.md", "_Footer.md"]:
    check((ROOT / "docs/wiki" / page).exists(), f"docs/wiki/{page} exists")
ci = read(".github/workflows/ci.yml")
check("windows-latest" in ci and "shell: powershell" in ci and "shell: pwsh" in ci,
      "CI tests Windows PowerShell 5.1 and PowerShell 7")
release = read(".github/workflows/release.yml")
check("kiwii-" in release and "gh release" in release,
      "release workflow builds kiwii-<tag>.zip and publishes via gh")
check((ROOT / "LICENSE").exists() and "MIT License" in read("LICENSE"),
      "MIT LICENSE file exists")
for shot in ["banner-themes.png", "prompts.png"]:
    check((ROOT / "docs/screenshots" / shot).exists(), f"docs/screenshots/{shot} exists")
    check(shot in readme, f"README references {shot}")

print()
print(f"Static checks: {checks - len(failures)} passed, {len(failures)} failed.")
if failures:
    print("Failures:")
    for failure in failures:
        print(f"  - {failure}")
    sys.exit(1)
