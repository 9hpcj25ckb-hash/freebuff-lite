#!/usr/bin/env python3
"""Write a Debian package (.deb) with only the Python standard library.

The package is made of:
  debian-binary    "2.0\n"
  control.tar.gz   ./control, ./postinst, ./postrm, ./md5sums
  data.tar.gz      ./var/jb/Applications/OrbisPhotos.app/... (from --root)

The output is deterministic: the mtime is fixed unless SOURCE_DATE_EPOCH is
set, entries are sorted, and owners are root:wheel (0:0).
"""
import argparse
import gzip
import hashlib
import io
import os
import stat
import sys
import tarfile

DEFAULT_MTIME = 1798761600  # 2027-01-01T00:00:00Z


def _gz_tar(entries, mtime):
    raw = io.BytesIO()
    with tarfile.open(fileobj=raw, mode="w", format=tarfile.GNU_FORMAT) as tar:
        for entry in entries:
            info = tarfile.TarInfo(entry["name"])
            info.mtime = mtime
            info.uid = 0
            info.gid = 0
            info.uname = "root"
            info.gname = "wheel"
            if entry["type"] == "dir":
                info.type = tarfile.DIRTYPE
                info.mode = 0o755
                info.size = 0
                tar.addfile(info)
            else:
                info.type = tarfile.REGTYPE
                info.mode = entry["mode"]
                info.size = len(entry["data"])
                tar.addfile(info, io.BytesIO(entry["data"]))
    out = io.BytesIO()
    with gzip.GzipFile(filename="", mode="wb", fileobj=out, mtime=mtime, compresslevel=9) as gz:
        gz.write(raw.getvalue())
    return out.getvalue()


def _collect_tree(root):
    root = os.path.abspath(root)
    if not os.path.isdir(root):
        raise SystemExit("mkdeb: --root is not a directory: %s" % root)
    dirs = []
    files = []
    md5_lines = []
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames.sort()
        filenames.sort()
        rel = os.path.relpath(dirpath, root)
        if rel != ".":
            dirs.append("./" + rel.replace(os.sep, "/"))
        for name in filenames:
            full = os.path.join(dirpath, name)
            rel_file = os.path.relpath(full, root).replace(os.sep, "/")
            st = os.lstat(full)
            if stat.S_ISLNK(st.st_mode):
                raise SystemExit("mkdeb: symbolic links are not supported: %s" % rel_file)
            if not stat.S_ISREG(st.st_mode):
                raise SystemExit("mkdeb: not a regular file: %s" % rel_file)
            with open(full, "rb") as handle:
                data = handle.read()
            mode = 0o755 if (st.st_mode & 0o111) else 0o644
            files.append({"name": "./" + rel_file, "type": "file", "mode": mode, "data": data})
            md5_lines.append((hashlib.md5(data).hexdigest(), rel_file))
    dirs.sort(key=lambda p: (p.count("/"), p))
    files.sort(key=lambda e: e["name"])
    md5_lines.sort(key=lambda item: item[1])
    entries = [{"name": d, "type": "dir"} for d in dirs] + files
    return entries, md5_lines


def _write_ar(path, members, mtime):
    with open(path, "wb") as handle:
        handle.write(b"!<arch>\n")
        for name, data in members:
            header = (
                (name + "/").encode("ascii")[:16].ljust(16, b" ")
                + str(int(mtime)).encode("ascii").ljust(12, b" ")
                + b"0".ljust(6, b" ")
                + b"0".ljust(6, b" ")
                + b"100644".ljust(8, b" ")
                + str(len(data)).encode("ascii").ljust(10, b" ")
                + b"`\n"
            )
            if len(header) != 60:
                raise SystemExit("mkdeb: bad ar header")
            handle.write(header)
            handle.write(data)
            if len(data) % 2 == 1:
                handle.write(b"\n")


def main():
    parser = argparse.ArgumentParser(description="Build a .deb (ar + tar.gz) in pure Python.")
    parser.add_argument("--root", required=True, help="Staging directory (for example build/pkgroot).")
    parser.add_argument("--control", required=True, help="Control file (Package, Version, ...).")
    parser.add_argument("--postinst", required=True)
    parser.add_argument("--postrm", required=True)
    parser.add_argument("--output", required=True, help="Output .deb path.")
    args = parser.parse_args()

    mtime = int(os.environ.get("SOURCE_DATE_EPOCH", str(DEFAULT_MTIME)))

    def read(path):
        with open(path, "rb") as handle:
            return handle.read()

    data_entries, md5_lines = _collect_tree(args.root)
    md5_data = "".join("%s  %s\n" % (digest, name) for digest, name in md5_lines).encode("utf-8")

    control_entries = [
        {"name": "./control", "type": "file", "mode": 0o644, "data": read(args.control)},
        {"name": "./postinst", "type": "file", "mode": 0o755, "data": read(args.postinst)},
        {"name": "./postrm", "type": "file", "mode": 0o755, "data": read(args.postrm)},
        {"name": "./md5sums", "type": "file", "mode": 0o644, "data": md5_data},
    ]

    control_tar = _gz_tar(control_entries, mtime)
    data_tar = _gz_tar(data_entries, mtime)
    members = [
        ("debian-binary", b"2.0\n"),
        ("control.tar.gz", control_tar),
        ("data.tar.gz", data_tar),
    ]

    out_dir = os.path.dirname(os.path.abspath(args.output))
    if out_dir:
        os.makedirs(out_dir, exist_ok=True)
    _write_ar(args.output, members, mtime)
    print("mkdeb: wrote %s (%d files, %d bytes)" % (args.output, len(data_entries), os.path.getsize(args.output)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
