#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""把复制的 Swift 源码改成 overlay 版：资源走 ZYResource，去掉 @main。"""
import os
import re
import sys

sys.stdout.reconfigure(encoding="utf-8", errors="replace")

DST = os.path.join(os.path.dirname(os.path.abspath(__file__)), "ZhiyunUI")

REPL = [
    # Bundle.main 资源 → ZYResource
    (r'Bundle\.main\.url\(forResource:\s*"SERVICE_972",\s*withExtension:\s*"txt"\)',
     'ZYResource.url("SERVICE_972", "txt")'),
    (r'Bundle\.main\.url\(forResource:\s*"SERVICE_911",\s*withExtension:\s*"txt"\)',
     'ZYResource.url("SERVICE_911", "txt")'),
    (r'Bundle\.main\.url\(forResource:\s*"index",\s*withExtension:\s*"html"\)',
     'ZYResource.url("index", "html")'),
    (r'Bundle\.main\.url\(forResource:\s*"web",\s*withExtension:\s*nil\)',
     'ZYResource.url("web", "")'),
    (r'UIImage\(named:\s*"car_t26"\)', 'ZYResource.image("car_t26")'),
    (r'NSLocalizedString\(', 'NSLocalizedString('),
]

PATCHED = []

for fn in sorted(os.listdir(DST)):
    if not fn.endswith(".swift"):
        continue
    p = os.path.join(DST, fn)
    src = open(p, encoding="utf-8").read()
    orig = src
    for pat, rep in REPL:
        src = re.sub(pat, rep, src)

    # ZhiyunApp.swift 不参与（overlay 不需要 @main）
    if fn == "ZhiyunApp.swift":
        os.remove(p)
        PATCHED.append((fn, "removed (@main)"))
        continue

    if src != orig:
        open(p, "w", encoding="utf-8").write(src)
        PATCHED.append((fn, "patched"))

for fn, st in PATCHED:
    print("%-24s %s" % (fn, st))

# 校验还有没有 Bundle.main 资源引用
left = []
for fn in sorted(os.listdir(DST)):
    if fn.endswith(".swift"):
        t = open(os.path.join(DST, fn), encoding="utf-8").read()
        for m in re.finditer(r'Bundle\.main\.url\(forResource:[^)]*\)', t):
            left.append((fn, m.group(0)))
if left:
    print("\n仍残留 Bundle.main 资源引用：")
    for fn, s in left:
        print("  ", fn, s)
else:
    print("\n全部资源引用已切到 ZYResource")
