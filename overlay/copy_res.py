#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""拷资源（SERVICE_911 / car_t26 / index.html）进 ZhiyunUI 的 Resources 目录。"""
import os
import shutil
import sys

sys.stdout.reconfigure(encoding="utf-8", errors="replace")

ROOT = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.abspath(os.path.join(ROOT, "..", "iOS工程", "ZhiyunRedesign"))
DST = os.path.join(ROOT, "ZhiyunUI", "Resources")
os.makedirs(DST, exist_ok=True)

jobs = [
    (os.path.join(SRC, "ZhiyunRedesign", "Resources", "data", "SERVICE_911.txt"),
     "SERVICE_911.txt"),
    (os.path.join(SRC, "ZhiyunRedesign", "Resources", "data", "SERVICE_972.txt"),
     "SERVICE_972.txt"),
    (os.path.join(SRC, "ZhiyunRedesign", "Resources", "car_t26.png"), "car_t26.png"),
    (os.path.join(SRC, "ZhiyunRedesign", "Resources", "car_t26@2x.png"), "car_t26@2x.png"),
    (os.path.join(SRC, "web", "index.html"), "index.html"),
]

for src, name in jobs:
    if not os.path.isfile(src):
        print("跳过（不存在）", src)
        continue
    shutil.copy2(src, os.path.join(DST, name))
    print("ok %-18s %8d B" % (name, os.path.getsize(os.path.join(DST, name))))

print("\nResources 目录内容：")
for fn in sorted(os.listdir(DST)):
    print("  ", fn, os.path.getsize(os.path.join(DST, fn)))
