#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
patch_ipa.py —— 在原版 智云互联_2.0.017.ipa 上注入新 UI 层

做的事：
  1. 复制已解包的 .app
  2. 修改主可执行文件 Mach-O：插入一条 LC_LOAD_DYLIB 指向注入的 framework，
     并移除 LC_CODE_SIGNATURE（二进制被改动后原签名必然失效，安装器会重签）
  3. 把 ZhiyunUI.framework 放进 Frameworks/
  4. 重新打成 IPA

用法：
  python3 patch_ipa.py --app <解包的.app> --framework <ZhiyunUI.framework> \
                       --install-path "@executable_path/Frameworks/ZhiyunUI.framework/ZhiyunUI" \
                       --out <out.ipa>
"""
import argparse
import os
import plistlib
import shutil
import struct
import sys
import tempfile
import zipfile

sys.stdout.reconfigure(encoding="utf-8", errors="replace")

LC_SEGMENT_64 = 0x19
LC_CODE_SIGNATURE = 0x1D
LC_LOAD_DYLIB = 0x0C
MH_MAGIC_64 = 0xFEEDFACF


def parse_load_commands(data):
    magic, cputype, cpusubtype, filetype, ncmds, sizeofcmds, flags, _res = struct.unpack_from(
        "<IiiIIIII", data, 0
    )
    if magic != MH_MAGIC_64:
        raise SystemExit("不是 64 位 Mach-O：magic=0x%X" % magic)
    cmds = []
    off = 0x20
    for _ in range(ncmds):
        cmd, cmdsize = struct.unpack_from("<II", data, off)
        if cmdsize <= 0 or off + cmdsize > len(data):
            raise SystemExit("load command 越界 @0x%X" % off)
        cmds.append((off, cmd, cmdsize, data[off:off + cmdsize]))
        off += cmdsize
    return cmds


def make_load_dylib(path):
    raw_name = path.encode("utf-8") + b"\x00"
    base = 24
    size = (base + len(raw_name) + 7) & ~7
    buf = bytearray(size)
    # cmd, cmdsize, name_offset=24, timestamp=2, current_version=0x10000, compat=0x10000
    struct.pack_into("<IIIIII", buf, 0, LC_LOAD_DYLIB, size, 24, 2, 0x10000, 0x10000)
    buf[base:base + len(raw_name)] = raw_name
    return bytes(buf)


def text_section_offset(cmds):
    for (off, cmd, cmdsize, raw) in cmds:
        if cmd != LC_SEGMENT_64:
            continue
        if raw[8:24].split(b"\x00")[0] != b"__TEXT":
            continue
        nsects = struct.unpack_from("<I", raw, 64)[0]
        s = 72
        for _ in range(nsects):
            sect = raw[s:s + 16].split(b"\x00")[0]
            addr, size, offset = struct.unpack_from("<QQI", raw, s + 32)
            if sect == b"__text":
                return offset
            s += 80
    return None


def patch_binary(bin_path, install_path):
    data = bytearray(open(bin_path, "rb").read())
    cmds = parse_load_commands(data)

    text_off = text_section_offset(cmds)
    if text_off is None:
        raise SystemExit("找不到 __text 节")

    keep = []
    dropped = []
    existing = set()
    for (off, cmd, cmdsize, raw) in cmds:
        if cmd == LC_CODE_SIGNATURE:
            dataoff, datasize = struct.unpack_from("<II", raw, 8)
            dropped.append((dataoff, datasize))
            continue
        if cmd == LC_LOAD_DYLIB:
            noff = struct.unpack_from("<I", raw, 8)[0]
            existing.add(raw[noff:].split(b"\x00")[0].decode("utf-8", "replace"))
        keep.append(raw)

    if install_path in existing:
        print("      dylib 已存在，跳过注入：", install_path)
    else:
        keep.append(make_load_dylib(install_path))

    new_cmds_size = sum(len(r) for r in keep)
    if 0x20 + new_cmds_size > text_off:
        raise SystemExit("load command 空间不足：需要 %d，可用 %d"
                         % (new_cmds_size, text_off - 0x20))

    data[0x20:text_off] = b"\x00" * (text_off - 0x20)
    pos = 0x20
    for raw in keep:
        data[pos:pos + len(raw)] = raw
        pos += len(raw)

    struct.pack_into("<II", data, 16, len(keep), new_cmds_size)

    if dropped:
        cutoff = min(o for (o, _s) in dropped)
        if 0 < cutoff < len(data):
            data = data[:cutoff]

    # 修正 __LINKEDIT 尺寸
    cmds2 = parse_load_commands(data)
    le_off = None
    for (off, cmd, cmdsize, raw) in cmds2:
        if cmd == LC_SEGMENT_64 and raw[8:24].split(b"\x00")[0] == b"__LINKEDIT":
            le_off = off
            break
    if le_off is not None:
        # segment_command_64: vmaddr=+24, vmsize=+32, fileoff=+40, filesize=+48
        fileoff = struct.unpack_from("<Q", data, le_off + 40)[0]
        new_filesize = len(data) - fileoff
        if new_filesize > 0:
            struct.pack_into("<Q", data, le_off + 48, new_filesize)
            struct.pack_into("<Q", data, le_off + 32, new_filesize)  # vmsize 同步

    open(bin_path, "wb").write(data)
    return dict(ncmds=len(keep), sizeofcmds=new_cmds_size,
                stripped=bool(dropped), size=len(data))


def find_executable(app_dir):
    p = os.path.join(app_dir, "Info.plist")
    with open(p, "rb") as f:
        raw = f.read()
    if raw.startswith(b"bplist"):
        name = plistlib.loads(raw).get("CFBundleExecutable")
    else:
        import re
        m = re.search(rb"<key>CFBundleExecutable</key>\s*<string>([^<]+)</string>", raw)
        name = m.group(1).decode("utf-8") if m else None
    if not name:
        raise SystemExit("Info.plist 找不到 CFBundleExecutable")
    return name


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--app", required=True)
    ap.add_argument("--framework", required=True, help="ZhiyunUI.framework 目录")
    ap.add_argument("--install-path",
                    default="@executable_path/Frameworks/ZhiyunUI.framework/ZhiyunUI")
    ap.add_argument("--out", required=True)
    ap.add_argument("--keep-work", default=None, help="可选：保留修补后的 app 目录用于验证")
    args = ap.parse_args()

    if not os.path.isdir(args.app):
        raise SystemExit("app 目录不存在：" + args.app)
    if not os.path.isdir(args.framework):
        raise SystemExit("framework 目录不存在：" + args.framework)

    work = tempfile.mkdtemp(prefix="zhiyun_patch_")
    payload = os.path.join(work, "Payload")
    os.makedirs(payload)
    app_dst = os.path.join(payload, os.path.basename(args.app.rstrip("/")))
    print("[1/5] 复制 app →", app_dst)
    shutil.copytree(args.app, app_dst, symlinks=True)

    exe = find_executable(app_dst)
    bin_path = os.path.join(app_dst, exe)
    print("[2/5] 主可执行文件：", exe)

    print("[3/5] 注入 LC_LOAD_DYLIB + 剥离代码签名")
    info = patch_binary(bin_path, args.install_path)
    print("      ncmds=%d sizeofcmds=%d stripped=%s size=%d"
          % (info["ncmds"], info["sizeofcmds"], info["stripped"], info["size"]))

    fw = os.path.join(app_dst, "Frameworks")
    os.makedirs(fw, exist_ok=True)
    fw_name = os.path.basename(args.framework.rstrip("/"))
    dst_fw = os.path.join(fw, fw_name)
    if os.path.exists(dst_fw):
        shutil.rmtree(dst_fw)
    print("[4/5] 放入 framework →", dst_fw)
    shutil.copytree(args.framework, dst_fw, symlinks=True)

    sig_dir = os.path.join(app_dst, "_CodeSignature")
    if os.path.isdir(sig_dir):
        shutil.rmtree(sig_dir, ignore_errors=True)

    if args.keep_work:
        keep = os.path.abspath(args.keep_work)
        if os.path.exists(keep):
            shutil.rmtree(keep)
        shutil.copytree(payload, keep, symlinks=True)
        print("      保留验证目录 →", keep)

    out = os.path.abspath(args.out)
    os.makedirs(os.path.dirname(out), exist_ok=True)
    print("[5/5] 打包 →", out)
    if os.path.exists(out):
        os.remove(out)
    total = 0
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, compresslevel=5) as z:
        for root, _dirs, files in os.walk(payload):
            for fn in files:
                full = os.path.join(root, fn)
                rel = os.path.relpath(full, work).replace("\\", "/")
                z.write(full, rel)
                total += 1
    print("完成：%d 个文件，%.2f MB" % (total, os.path.getsize(out) / 1048576))
    shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    main()
