#!/usr/bin/env python3
"""检查文档中的源码链接。

规则：
1. 禁止使用 file:/// 本地链接（发布后不可用）；
2. GitHub permalink 必须指向固定 tag llvmorg-22.1.8；
3. 若本地存在 llvm-project/，校验链接目标真实存在。

用法: python3 scripts/check-source-links.py
返回码: 0=通过, 1=发现问题
"""

from __future__ import annotations

import pathlib
import re
import sys

TAG = "llvmorg-22.1.8"
ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCE = ROOT / "source"
LLVM_PROJECT = ROOT / "llvm-project"

LINK_RE = re.compile(
    r"https://github\.com/llvm/llvm-project/(blob|tree)/([^/]+)/([^>\s`]*)"
)
LOCAL_FILE_RE = re.compile(r"file:///")


def main() -> int:
    errors: list[str] = []
    links = 0
    local_check = LLVM_PROJECT.is_dir()

    for path in sorted(SOURCE.rglob("*.rst")):
        text = path.read_text(encoding="utf-8")
        rel = path.relative_to(ROOT)

        for lineno, line in enumerate(text.splitlines(), 1):
            if LOCAL_FILE_RE.search(line):
                errors.append(f"{rel}:{lineno}: 禁止使用 file:/// 本地链接")

        for kind, tag, target in LINK_RE.findall(text):
            links += 1
            target = target.rstrip("/")
            if tag != TAG:
                errors.append(f"{rel}: GitHub 链接未使用固定 tag {TAG}: {target}")
                continue
            if not local_check:
                continue
            local = LLVM_PROJECT / target
            exists = local.is_dir() if kind == "tree" else local.is_file()
            if not exists:
                errors.append(f"{rel}: 链接目标不存在: {kind}/{target}")

    scope = "含本地源码校验" if local_check else "未找到 llvm-project，跳过目标存在性校验"
    print(f"检查 {links} 个 GitHub 源码链接（{scope}）")

    if errors:
        for err in errors:
            print(f"  [ERROR] {err}")
        print(f"发现 {len(errors)} 个问题")
        return 1

    print("源码链接检查通过。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
