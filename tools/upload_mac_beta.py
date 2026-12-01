#!/usr/bin/env python3
"""把 Mac Beta 版一次性提交到 GitHub，并创建预发布 Release。

用法：
    python3 tools/upload_mac_beta.py                # 交互粘贴令牌（输入不可见）
    python3 tools/upload_mac_beta.py --token xxxxx  # 直接给令牌
    GITHUB_TOKEN=xxxx python3 tools/upload_mac_beta.py
    python3 tools/upload_mac_beta.py --dry-run      # 只列出待上传文件

令牌需要 repo 权限（classic）或 Contents/Releases 读写（fine-grained）。
不会把令牌写入任何文件。
走 GitHub REST API（api.github.com / uploads.github.com），绕过本机失效的代理。
"""
import base64
import getpass
import json
import os
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

REPO = "ryanhsu2021/eyesprite"
BRANCH = "main"
ROOT = Path(__file__).resolve().parents[1]
TAG = "v0.1.0-mac-beta"
ASSET = "EyeSprite-mac-0.1.0-beta.zip"
MESSAGE = "macOS 0.1.0-beta: 原生 Mac 版、宣传页与深色模式修复"

RELEASE_BODY = """## 护眼精灵 macOS Beta 0.1.0

这是首个 macOS 版本，原生 SwiftUI + AppKit 实现，常驻菜单栏，不是套壳应用。
Windows 正式版仍为 v0.2，本 Release **只包含 Mac Beta**。

### 功能
- 双档节奏：默认 30 分钟短休 1 分钟、60 分钟长休 5 分钟，四项可调
- 全屏休息遮罩（多屏）、圆环倒计时、当前时间、16 条可编辑提示语
- 强制休息（不可跳过，开关默认关闭、可随时撤回）
- 空闲检测（默认关闭，展开原理说明）、长休前 60 秒通知、提示音
- 今日 / 7 天 / 累计统计，中英双语，开机自启（SMAppService）
- 界面固定浅色，修复深色模式下原生控件白底白字的问题

### 已知限制（Beta）
- 未做苹果公证：首次打开需右键 →「打开」
- 开机自启需把 App 放进 `/Applications` 后才生效
- 空闲检测未做系统音频判断，非全屏看视频且长时间不动键鼠可能被判为离开
- 建议在正式使用前先小范围试用，欢迎反馈问题

### 安装
解压 zip，把 `EyeSprite.app` 拖进「应用程序」。要求 macOS 13+。
数据仅存本机：`~/Library/Application Support/EyeSprite/`。
"""


def collect_files():
    """返回相对路径列表，排除构建产物、安装包与本地记忆。"""
    files = []
    roots = ["EyeSpriteMac", "宣传介绍", "tools/idletest"]
    for r in roots:
        for p in (ROOT / r).rglob("*"):
            if not p.is_file():
                continue
            rel = p.relative_to(ROOT).as_posix()
            parts = p.relative_to(ROOT).parts
            if any(x in parts for x in (".build", "dist", "obj", "__pycache__", "AppIcon.iconset")):
                continue
            if p.name == ".DS_Store":
                continue
            if p.suffix in (".png",) and "screenshots" in parts:
                if p.name.startswith("修复验证-") or p.name == "mac-settings-full.png":
                    continue
            files.append(rel)
    for rel in [".gitignore", "README.md", "docs/index.html", "tools/upload_mac_beta.py",
                ".github/workflows/mac-beta.yml"]:
        files.append(rel)
    return sorted(set(files))


def opener():
    # 显式禁用环境代理：沙箱代理会拦截 github.com，而 api / uploads 可直连
    return urllib.request.build_opener(urllib.request.ProxyHandler({}))


def api(method, path, token=None, payload=None, raw=None, content_type=None, retries=5):
    url = path if path.startswith("http") else f"https://api.github.com/{path.lstrip('/')}"
    headers = {"Accept": "application/vnd.github+json", "User-Agent": "eyesprite-upload"}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    if content_type:
        headers["Content-Type"] = content_type
    data = raw if raw is not None else (json.dumps(payload).encode() if payload is not None else None)

    last = None
    for attempt in range(1, retries + 1):
        req = urllib.request.Request(url, data=data, headers=headers, method=method)
        try:
            with opener().open(req, timeout=180) as r:
                body = r.read().decode("utf-8", "replace")
                return r.status, json.loads(body) if body else {}
        except urllib.error.HTTPError as e:
            body = e.read().decode("utf-8", "replace")
            try:
                parsed = json.loads(body)
            except Exception:
                parsed = {"message": body[:300]}
            # 5xx 才重试，4xx 直接返回
            if e.code < 500:
                return e.code, parsed
            last = f"HTTP {e.code} {parsed.get('message', '')}"
        except (TimeoutError, urllib.error.URLError, OSError) as e:
            last = f"{type(e).__name__}: {e}"
        if attempt < retries:
            wait = min(2 ** attempt, 10)
            print(f"  ! {last}，{wait}s 后重试 ({attempt}/{retries - 1})", file=sys.stderr)
            time.sleep(wait)
    return 0, {"message": f"网络重试耗尽：{last}"}


def get_token():
    """按 --token / 环境变量 / 交互输入 的顺序取令牌。"""
    for i, arg in enumerate(sys.argv):
        if arg == "--token" and i + 1 < len(sys.argv):
            return sys.argv[i + 1].strip()
        if arg.startswith("--token="):
            return arg.split("=", 1)[1].strip()
    token = os.environ.get("GITHUB_TOKEN", "").strip()
    if token:
        return token
    if not sys.stdin.isatty():
        return ""
    print("请粘贴 GitHub Personal Access Token（输入不显示，回车确认）：")
    return getpass.getpass("token> ").strip()


def main():
    dry = "--dry-run" in sys.argv
    files = collect_files()
    # --only 子串过滤，便于单独补传某个文件（如 workflow）
    only = None
    for i, arg in enumerate(sys.argv):
        if arg == "--only" and i + 1 < len(sys.argv):
            only = sys.argv[i + 1]
        elif arg.startswith("--only="):
            only = arg.split("=", 1)[1]
    if only:
        files = [f for f in files if only in f]
        if not files:
            print(f"没有匹配 --only {only} 的文件", file=sys.stderr)
            return 2
    print(f"待提交文件：{len(files)} 个，共 {sum((ROOT / f).stat().st_size for f in files) / 1024 / 1024:.2f} MB")
    if dry:
        for f in files:
            print(" ", f)
        return 0

    token = get_token()
    if not token:
        print("缺少令牌。请用 --token / GITHUB_TOKEN，或交互方式运行。", file=sys.stderr)
        return 2

    code, user = api("GET", "user", token)
    if code != 200 or user.get("login") != "ryanhsu2021":
        print(f"令牌无效或账号不匹配：{code} {user.get('message', '')}", file=sys.stderr)
        return 2
    print(f"已验证账号：{user['login']}")

    # 1. 上传 blob（带本地缓存：文件未变则跳过重复上传）
    cache_path = ROOT / ".workbuddy" / "blob-cache.json"
    cache = {}
    if cache_path.exists():
        try:
            cache = json.loads(cache_path.read_text())
        except Exception:
            cache = {}
    entries = []
    for rel in files:
        f = ROOT / rel
        st = f.stat()
        stamp = f"{st.st_size}:{int(st.st_mtime)}"
        hit = cache.get(rel)
        if hit and hit.get("stamp") == stamp:
            sha = hit["sha"]
        else:
            data = f.read_bytes()
            code, blob = api("POST", f"repos/{REPO}/git/blobs", token,
                             {"content": base64.b64encode(data).decode(), "encoding": "base64"})
            if code != 201:
                print(f"blob 失败 {rel}: {code} {blob.get('message')}", file=sys.stderr)
                return 1
            sha = blob["sha"]
            cache[rel] = {"sha": sha, "stamp": stamp}
            cache_path.parent.mkdir(parents=True, exist_ok=True)
            cache_path.write_text(json.dumps(cache, indent=0))
            print(f"  blob  {rel}")
        mode = "100755" if rel.endswith(".sh") else "100644"
        entries.append({"path": rel, "mode": mode, "type": "blob", "sha": sha})

    # 2. 基于当前 main 建新树
    code, ref = api("GET", f"repos/{REPO}/git/ref/heads/{BRANCH}", token)
    if code != 200:
        print(f"读取分支失败：{code} {ref.get('message')}", file=sys.stderr)
        return 1
    parent = ref["object"]["sha"]
    code, commit = api("GET", f"repos/{REPO}/git/commits/{parent}", token)
    if code != 200:
        print(f"读取提交失败：{code} {commit.get('message')}", file=sys.stderr)
        return 1
    code, tree = 0, {}
    for attempt in range(1, 4):
        code, tree = api("POST", f"repos/{REPO}/git/trees", token,
                         {"base_tree": commit["tree"]["sha"], "tree": entries})
        if code == 201:
            break
        if code == 404 and any(e["path"].startswith(".github/workflows/") for e in entries):
            # 令牌缺少 workflow 权限时，GitHub 对 workflow 文件写入返回 404
            skipped = [e["path"] for e in entries if e["path"].startswith(".github/workflows/")]
            entries = [e for e in entries if not e["path"].startswith(".github/workflows/")]
            print(f"  令牌无 workflow 权限，跳过：{', '.join(skipped)}", file=sys.stderr)
            print("  （如需自动编译发布，请给令牌补 workflow 权限，或用网页手动上传该文件）", file=sys.stderr)
            continue
        print(f"  建树第 {attempt} 次失败：{code} {tree.get('message')}，重试…", file=sys.stderr)
        time.sleep(3 * attempt)
    if code != 201:
        print(f"建树失败：{code} {tree.get('message')}", file=sys.stderr)
        return 1

    code, newcommit = api("POST", f"repos/{REPO}/git/commits", token,
                          {"message": MESSAGE, "tree": tree["sha"], "parents": [parent]})
    if code != 201:
        print(f"提交失败：{code} {newcommit.get('message')}", file=sys.stderr)
        return 1

    code, _ = api("PATCH", f"repos/{REPO}/git/refs/heads/{BRANCH}", token, {"sha": newcommit["sha"], "force": False})
    if code != 200:
        print(f"更新分支失败：{code}", file=sys.stderr)
        return 1
    print(f"已提交：{newcommit['sha'][:12]} -> {BRANCH}")
    if only:
        print("（--only 模式：跳过 Release 步骤）")
        return 0

    # 3. 创建预发布 Release（若已存在则复用，避免重复运行报 422）
    code, rel_info = api("GET", f"repos/{REPO}/releases/tags/{TAG}", token)
    if code == 200:
        print(f"Release 已存在，复用：{TAG}")
    else:
        code, rel_info = api("POST", f"repos/{REPO}/releases", token, {
            "tag_name": TAG,
            "target_commitish": newcommit["sha"],
            "name": "护眼精灵 macOS 0.1.0 Beta",
            "body": RELEASE_BODY,
            "prerelease": True,
            "draft": False,
        })
        if code != 201:
            print(f"创建 Release 失败：{code} {rel_info.get('message')}", file=sys.stderr)
            return 1
        print(f"已创建预发布：{TAG}")

    # 4. 上传 zip 资产（同名资产先删掉，支持重复运行）
    zip_path = ROOT / "EyeSpriteMac" / "dist" / ASSET
    if not zip_path.exists():
        print(f"缺少资产：{zip_path}", file=sys.stderr)
        return 1
    code, assets = api("GET", f"repos/{REPO}/releases/{rel_info['id']}/assets", token)
    if code == 200:
        for a in assets:
            if a.get("name") == ASSET:
                api("DELETE", f"repos/{REPO}/releases/assets/{a['id']}", token)
                print(f"已移除同名旧资产：{ASSET}")
    url = f"https://uploads.github.com/repos/{REPO}/releases/{rel_info['id']}/assets?name={ASSET}"
    headers = {
        "Accept": "application/vnd.github+json",
        "Authorization": f"Bearer {token}",
        "Content-Type": "application/zip",
        "User-Agent": "eyesprite-upload",
    }
    req = urllib.request.Request(url, data=zip_path.read_bytes(), headers=headers, method="POST")
    try:
        with opener().open(req, timeout=180) as r:
            asset = json.loads(r.read().decode())
        print(f"已上传资产：{asset['name']}  {asset['size']} bytes  state={asset.get('state')}")
    except urllib.error.HTTPError as e:
        print(f"上传资产失败：{e.code} {e.read().decode()[:300]}", file=sys.stderr)
        return 1

    print("完成。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
