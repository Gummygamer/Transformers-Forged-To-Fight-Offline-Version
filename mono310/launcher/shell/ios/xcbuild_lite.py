#!/usr/bin/env python3
"""Newly authored. Builds the Xcode project Unity exports for iOS on Linux, without Xcode: reads project.pbxproj,
compiles each target's sources with clang against an iPhoneOS SDK, links with lld and lays out the .app bundle
(UnityFramework.framework inside the Unity-iPhone app). It covers what Unity 2020.3's iOS export uses, not Xcode in general:
storyboards and asset catalogs cannot be compiled here, so the launch screen is the Info.plist UILaunchScreen dictionary
(iOS 14 and later) and the app icons are copied as plain PNG files.

Usage: xcbuild_lite.py <xcode project dir> <output .app dir> --sdk <iPhoneOS.sdk> [--config ReleaseForRunning] [--jobs N]
Object files are cached under --cache (default <xcode project dir>/build-lite) (keyed by the full command line and the source's mtime).
"""
import argparse, hashlib, os, plistlib, re, shlex, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

# ---------------------------------------------------------------- OpenStep property list (project.pbxproj) parser
_TOKEN = re.compile(r'\s+|/\*.*?\*/|//[^\n]*|"(?:[^"\\]|\\.)*"|[{}()=;,]|[^\s{}()=;,"]+', re.S)


def _tokens(text):
    for m in _TOKEN.finditer(text):
        t = m.group(0)
        if t.isspace() or t.startswith("/*") or t.startswith("//"):
            continue
        yield t


def _unquote(t):
    if t.startswith('"'):
        s = t[1:-1]
        return re.sub(r'\\(.)', lambda m: {"n": "\n", "t": "\t"}.get(m.group(1), m.group(1)), s)
    return t


def parse_pbxproj(text):
    toks = list(_tokens(text))
    if toks and toks[0].startswith("//"):
        toks = toks[1:]
    pos = 0

    def value():
        nonlocal pos
        t = toks[pos]; pos += 1
        if t == "{":
            d = {}
            while toks[pos] != "}":
                k = _unquote(toks[pos]); pos += 1
                assert toks[pos] == "=", toks[pos - 3:pos + 3]; pos += 1
                d[k] = value()
                assert toks[pos] == ";"; pos += 1
            pos += 1
            return d
        if t == "(":
            a = []
            while toks[pos] != ")":
                a.append(value())
                if toks[pos] == ",":
                    pos += 1
            pos += 1
            return a
        return _unquote(t)

    return value()


# ---------------------------------------------------------------- project model
class Project:
    def __init__(self, xdir):
        self.dir = Path(xdir)
        pb = next(self.dir.glob("*.xcodeproj")) / "project.pbxproj"
        self.root = parse_pbxproj(pb.read_text(encoding="utf-8"))
        self.obj = self.root["objects"]
        self.proj = self.obj[self.root["rootObject"]]
        self.parent = {}
        for oid, o in self.obj.items():
            for c in o.get("children", []):
                self.parent[c] = oid

    def target(self, name):
        for tid in self.proj["targets"]:
            if self.obj[tid].get("name") == name:
                return self.obj[tid]
        raise SystemExit(f"target {name} not found; targets: {[self.obj[t].get('name') for t in self.proj['targets']]}")

    def path_of(self, ref_id):
        """Filesystem path of a file reference or group (relative to the project folder), or None for SDK/built products."""
        o = self.obj[ref_id]
        tree = o.get("sourceTree", "<group>")
        p = o.get("path", "")
        if tree == "SOURCE_ROOT":
            return self.dir / p
        if tree == "<absolute>":
            return Path(p)
        if tree != "<group>":
            return None                      # SDKROOT, BUILT_PRODUCTS_DIR, DEVELOPER_DIR
        par = self.parent.get(ref_id)
        base = self.path_of(par) if par else self.dir
        if base is None:
            return None
        return base / p if p else base

    def settings(self, target, config):
        def conf(list_id):
            for cid in self.obj[list_id]["buildConfigurations"]:
                if self.obj[cid]["name"] == config:
                    return dict(self.obj[cid]["buildSettings"])
            raise SystemExit(f"configuration {config} not found")
        s = {}
        for layer in (conf(self.proj["buildConfigurationList"]), conf(target["buildConfigurationList"])):
            for k, v in layer.items():
                s[k] = _inherit(v, s.get(k))
        return s

    def phase_files(self, target, isa):
        out = []
        for ph in target["buildPhases"]:
            p = self.obj[ph]
            if p["isa"] != isa:
                continue
            for bf in p.get("files", []):
                b = self.obj[bf]
                if "fileRef" not in b:
                    continue
                ref = self.obj[b["fileRef"]]
                out.append((b["fileRef"], ref, b.get("settings", {})))
        return out


def _as_list(v):
    if v is None:
        return []
    if isinstance(v, list):
        return list(v)
    return shlex.split(v)


def _inherit(v, prev):
    items = _as_list(v) if isinstance(v, list) or "$(inherited)" in str(v) else None
    if items is None:
        return v
    out = []
    for i in items:
        if i in ("$(inherited)", "${inherited}"):
            out += _as_list(prev)
        else:
            out.append(i)
    return out


def expand(value, env, depth=0):
    if isinstance(value, list):
        r = []
        for v in value:
            e = expand(v, env, depth)
            r += e if isinstance(e, list) else [e]
        return r
    def sub(m):
        name, mods = (m.group(1) or m.group(3)), (m.group(2) or m.group(4) or "")
        v = env.get(name, "")
        if isinstance(v, list):
            v = " ".join(v)
        v = expand(str(v), env, depth + 1) if depth < 8 else str(v)
        for mod in filter(None, mods.split(":")):
            if mod in ("c99extidentifier", "identifier", "rfc1034identifier"):
                v = re.sub(r"[^A-Za-z0-9_]" if mod != "rfc1034identifier" else r"[^A-Za-z0-9.-]", "_" if mod != "rfc1034identifier" else "-", v)
        return v
    return re.sub(r'\$\(([A-Za-z0-9_]+)((?::[A-Za-z0-9_]+)*)\)|\$\{([A-Za-z0-9_]+)((?::[A-Za-z0-9_]+)*)\}', sub, value)


# ---------------------------------------------------------------- build
CORE_FRAMEWORKS = {"Foundation", "UIKit", "CoreFoundation", "QuartzCore", "CoreGraphics", "Metal", "libiconv.2"}
LANG = {".c": "c", ".m": "objective-c", ".mm": "objective-c++", ".cpp": "c++", ".cc": "c++", ".cxx": "c++"}


class Builder:
    def __init__(self, project, sdk, config, jobs, cc, out_app, cache):
        self.p, self.sdk, self.config, self.jobs, self.cc = project, Path(sdk), config, jobs, cc
        self.out_app = Path(out_app)
        self.cache = Path(cache)
        self.cache.mkdir(parents=True, exist_ok=True)

    def env(self, target, s):
        e = dict(s)
        e.update({"SRCROOT": str(self.p.dir), "PROJECT_DIR": str(self.p.dir), "SDKROOT": str(self.sdk),
                  "TARGET_NAME": target["name"], "PROJECT_NAME": self.p.dir.name, "CONFIGURATION": self.config,
                  "BUILT_PRODUCTS_DIR": str(self.cache / "products"), "PLATFORM_NAME": "iphoneos",
                  "EFFECTIVE_PLATFORM_NAME": "-iphoneos", "CURRENT_ARCH": "arm64", "ARCHS": "arm64",
                  "PLATFORM_DIR": "", "DEVELOPER_DIR": "", "inherited": ""})
        e.setdefault("PRODUCT_NAME", target["name"])
        return e

    def search_paths(self, values, flag, env):
        out = []
        for v in expand(_as_list(values), env):
            v = v.strip('"')
            if not v or v == "$(inherited)":
                continue
            rec = v.endswith("/**")
            base = Path(v[:-3] if rec else v)
            if not base.is_absolute():
                base = self.p.dir / base
            if not base.exists():
                continue
            out += [flag, str(base)]
            if rec:
                for d in sorted(x for x in base.rglob("*") if x.is_dir() and not x.name.endswith((".framework", ".bundle", ".xcassets"))):
                    out += [flag, str(d)]
        return out

    def compile_flags(self, s, env):
        dep = s.get("IPHONEOS_DEPLOYMENT_TARGET", "12.0")
        f = ["-target", f"arm64-apple-ios{dep}", "-isysroot", str(self.sdk), "-c", "-g0",
             "-fmessage-length=0", "-Wno-everything", "-fno-color-diagnostics",
             # IL2CPP's generated code reinterprets pointers freely (Unity's own IL2CPP toolchain passes the same flag);
             # clang 20+ also applies type-based aliasing to pointer types, which miscompiled delegate invocation.
             "-fno-strict-aliasing"]
        opt = str(s.get("GCC_OPTIMIZATION_LEVEL", "s"))
        f.append("-O" + opt)
        for d in expand(_as_list(s.get("GCC_PREPROCESSOR_DEFINITIONS")), env):
            if d and d != "$(inherited)":
                f.append("-D" + d)
        if s.get("GCC_SYMBOLS_PRIVATE_EXTERN") == "YES":
            f.append("-fvisibility=hidden")
        f += self.search_paths(s.get("HEADER_SEARCH_PATHS"), "-I", env)
        f += self.search_paths(s.get("USER_HEADER_SEARCH_PATHS"), "-iquote", env)
        f += self.search_paths(s.get("FRAMEWORK_SEARCH_PATHS"), "-F", env)
        f += ["-F", str(self.cache / "products")]
        # Xcode's header map: every header the project references can be included by its bare name
        f += [x for d in self.header_dirs() for x in ("-iquote", str(d))]
        return f

    def header_dirs(self):
        if not hasattr(self, "_hdirs"):
            dirs = []
            for oid, o in self.p.obj.items():
                if o.get("isa") == "PBXFileReference" and str(o.get("path", "")).endswith((".h", ".hpp", ".pch")):
                    hp = self.p.path_of(oid)
                    if hp is not None and hp.parent.is_dir() and hp.parent not in dirs:
                        dirs.append(hp.parent)
            self._hdirs = dirs
        return self._hdirs

    def lang_flags(self, lang, s, env):
        f = ["-x", lang]
        if lang in ("c", "objective-c"):
            std = s.get("GCC_C_LANGUAGE_STANDARD", "gnu99")
            f.append("-std=" + {"ansi": "c89"}.get(std, std))
            f += expand(_as_list(s.get("OTHER_CFLAGS")), env)
        else:
            std = s.get("CLANG_CXX_LANGUAGE_STANDARD", "gnu++14")
            f += ["-std=" + {"c++0x": "c++11", "gnu++0x": "gnu++11"}.get(std, std), "-stdlib=libc++"]
            f += expand(_as_list(s.get("OTHER_CPLUSPLUSFLAGS", s.get("OTHER_CFLAGS"))), env)
            if s.get("GCC_ENABLE_CPP_EXCEPTIONS") == "NO":
                f.append("-fno-exceptions")
            if s.get("GCC_ENABLE_CPP_RTTI") == "NO":
                f.append("-fno-rtti")
        f = [x for x in f if x not in ("-mno-thumb", "-mthumb", "$(inherited)")]      # 32-bit ARM leftovers
        if lang.startswith("objective-c"):
            if s.get("CLANG_ENABLE_OBJC_ARC") == "YES":
                f.append("-fobjc-arc")
            if s.get("GCC_ENABLE_OBJC_EXCEPTIONS") == "NO":
                f.append("-fno-objc-exceptions")
            if s.get("CLANG_ENABLE_MODULES") == "YES":
                f.append("-fmodules")
        return f

    def compile_target(self, name):
        t = self.p.target(name)
        s = self.p.settings(t, self.config)
        env = self.env(t, s)
        base = self.compile_flags(s, env)
        pch = s.get("GCC_PREFIX_HEADER")
        pch_path = (self.p.dir / expand(pch, env)) if pch else None
        jobs, objs = [], []
        for ref_id, ref, bset in self.p.phase_files(t, "PBXSourcesBuildPhase"):
            src = self.p.path_of(ref_id)
            if src is None or src.suffix not in LANG:
                continue
            lang = LANG[src.suffix]
            cmd = [self.cc] + base + self.lang_flags(lang, s, env)
            if pch_path and pch_path.exists():
                cmd += ["-include", str(pch_path)]
            cmd += expand(_as_list(bset.get("COMPILER_FLAGS")), env)
            key = hashlib.sha1((" ".join(cmd) + str(src) + str(src.stat().st_mtime_ns)).encode()).hexdigest()[:20]
            obj = self.cache / "obj" / name / f"{src.stem}-{key}.o"
            objs.append(obj)
            if not obj.exists():
                jobs.append((cmd + [str(src), "-o", str(obj)], src, obj))
        print(f"[{name}] {len(objs)} sources, {len(jobs)} to compile", flush=True)
        (self.cache / "obj" / name).mkdir(parents=True, exist_ok=True)
        failures = []

        def run(job):
            cmd, src, obj = job
            tmp = obj.with_suffix(".tmp")
            r = subprocess.run(cmd[:-1] + [str(tmp)], capture_output=True, text=True)
            if r.returncode != 0:
                failures.append((src, r.stderr[-4000:]))
                return
            tmp.rename(obj)

        done = 0
        with ThreadPoolExecutor(self.jobs) as ex:
            for _ in ex.map(run, sorted(jobs, key=lambda j: -j[1].stat().st_size)):
                done += 1
                if done % 50 == 0:
                    print(f"[{name}] compiled {done}/{len(jobs)}", flush=True)
        if failures:
            for src, err in failures[:10]:
                print(f"--- {src}\n{err}", file=sys.stderr)
            raise SystemExit(f"[{name}] {len(failures)} files failed to compile")
        return t, s, env, objs

    def link_inputs(self, t, s, env):
        libs, fws = [], []
        for ref_id, ref, bset in self.p.phase_files(t, "PBXFrameworksBuildPhase"):
            # Weak-link every system framework except the core ones: a framework a later iOS drops (Unity 2020 links
            # OpenAL, GameKit, AVKit...) then fails only when used, instead of stopping dyld before the app starts.
            nm0 = Path(ref.get("path", ref.get("name", ""))).stem
            weak = "Weak" in bset.get("ATTRIBUTES", []) or (ref.get("sourceTree") == "SDKROOT" and nm0 not in CORE_FRAMEWORKS)
            nm = ref.get("path", ref.get("name", ""))
            tree = ref.get("sourceTree")
            if nm.endswith(".framework"):
                fn = Path(nm).stem
                if tree in ("SDKROOT", "DEVELOPER_DIR", "BUILT_PRODUCTS_DIR") or self.p.path_of(ref_id) is None:
                    fws += ["-weak_framework" if weak else "-framework", fn]
                else:
                    fws += ["-F", str(self.p.path_of(ref_id).parent), "-weak_framework" if weak else "-framework", fn]
            elif nm.endswith(".tbd") or nm.endswith(".dylib"):
                lib = re.sub(r"^lib|\.(tbd|dylib)$", "", Path(nm).name)
                fws += ["-weak-l" + lib if weak else "-l" + lib]
            elif nm.endswith(".a"):
                p = self.p.path_of(ref_id)
                if p is not None and p.exists():
                    libs.append(str(p))
        flags = self.search_paths(s.get("LIBRARY_SEARCH_PATHS"), "-L", env)
        flags += self.search_paths(s.get("FRAMEWORK_SEARCH_PATHS"), "-F", env)
        other = [x for x in expand(_as_list(s.get("OTHER_LDFLAGS")), env) if x and x != "$(inherited)"]
        return libs, fws, flags, other

    def link(self, name, objs, t, s, env, out, dylib, extra=()):
        libs, fws, flags, other = self.link_inputs(t, s, env)
        dep = s.get("IPHONEOS_DEPLOYMENT_TARGET", "12.0")
        cmd = [self.cc, "-target", f"arm64-apple-ios{dep}", "-isysroot", str(self.sdk), "-fuse-ld=lld",
               "-Wl,-dead_strip", "-o", str(out)]
        if dylib:
            cmd += ["-dynamiclib", "-Wl,-install_name,@rpath/" + name + ".framework/" + name]
        for rp in expand(_as_list(s.get("LD_RUNPATH_SEARCH_PATHS")), env):
            if rp and rp != "$(inherited)":
                cmd.append("-Wl,-rpath," + rp)
        shim = self.cache / "clang_rt_shim.o"     # availability helpers from Xcode's compiler runtime
        subprocess.run([self.cc, "-target", f"arm64-apple-ios{dep}", "-isysroot", str(self.sdk), "-c", "-O2", "-fobjc-arc",
                        str(Path(__file__).with_name("clang_rt_shim.m")), "-o", str(shim)], check=True)
        objs = list(objs) + [shim]
        rsp = self.cache / f"{name}.objs"
        rsp.write_text("\n".join(str(o) for o in objs) + "\n")
        cmd += ["-Wl,-filelist," + str(rsp)] + libs + list(extra) + flags + other + fws + ["-lc++", "-lz", "-liconv", "-lobjc", "-framework", "Foundation"]   # Xcode auto-links these through clang modules
        print(f"[{name}] linking {out.name}", flush=True)
        r = subprocess.run(cmd, capture_output=True, text=True)
        if r.returncode != 0:
            sys.stderr.write(r.stderr[-12000:])
            raise SystemExit(f"[{name}] link failed")
        if r.stderr.strip():
            print("\n".join(r.stderr.strip().splitlines()[:20]))

    def resources(self, t, dest):
        for ref_id, ref, bset in self.p.phase_files(t, "PBXResourcesBuildPhase"):
            p = self.p.path_of(ref_id)
            if p is None or not p.exists():
                continue
            if p.suffix in (".storyboard", ".xib", ".xcassets"):
                continue                      # need Xcode's ibtool/actool: handled through Info.plist (launch screen, icons)
            target = dest / p.name
            if p.is_dir():
                shutil.copytree(p, target, dirs_exist_ok=True)
            else:
                shutil.copy2(p, target)

    def plist(self, src, env, extra=None):
        with open(src, "rb") as f:
            d = plistlib.load(f)
        def walk(v):
            if isinstance(v, str):
                return expand(v, env)
            if isinstance(v, list):
                return [walk(x) for x in v]
            if isinstance(v, dict):
                return {k: walk(x) for k, x in v.items()}
            return v
        d = walk(d)
        if extra:
            d.update(extra)
        return d


def app_icons(xdir, app, info):
    """Copies the AppIcon set's PNGs into the bundle and lists them in CFBundleIcons (no asset catalog compiler here)."""
    sets = list(Path(xdir).rglob("AppIcon.appiconset"))
    if not sets:
        return
    names = []
    for png in sorted(sets[0].glob("*.png")):
        shutil.copy2(png, app / png.name)
        names.append(png.stem)
    if not names:
        return
    info["CFBundleIcons"] = {"CFBundlePrimaryIcon": {"CFBundleIconFiles": names, "UIPrerenderedIcon": False}}
    info["CFBundleIcons~ipad"] = {"CFBundlePrimaryIcon": {"CFBundleIconFiles": names, "UIPrerenderedIcon": False}}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("xcode_dir")
    ap.add_argument("out_app")
    ap.add_argument("--sdk", required=True)
    ap.add_argument("--config", default="ReleaseForRunning")
    ap.add_argument("--jobs", type=int, default=os.cpu_count() or 4)
    ap.add_argument("--cc", default=shutil.which("clang") or "clang")
    ap.add_argument("--cache", help="object/product cache folder (default: <xcode project dir>/build-lite)")
    a = ap.parse_args()
    p = Project(a.xcode_dir)
    b = Builder(p, a.sdk, a.config, a.jobs, a.cc, a.out_app, a.cache or Path(a.xcode_dir) / "build-lite")
    app = Path(a.out_app)
    shutil.rmtree(app, ignore_errors=True)
    app.mkdir(parents=True)

    # UnityFramework.framework: headers first (the app's main.mm includes <UnityFramework/UnityFramework.h>)
    fw_name = "UnityFramework"
    ft = p.target(fw_name)
    prod_fw = b.cache / "products" / f"{fw_name}.framework"
    shutil.rmtree(prod_fw, ignore_errors=True)
    (prod_fw / "Headers").mkdir(parents=True)
    for ref_id, ref, bset in p.phase_files(ft, "PBXHeadersBuildPhase"):
        hp = p.path_of(ref_id)
        if hp is not None and hp.exists():
            shutil.copy2(hp, prod_fw / "Headers" / hp.name)
    t, s, env, objs = b.compile_target(fw_name)
    fw_dir = app / "Frameworks" / f"{fw_name}.framework"
    fw_dir.mkdir(parents=True)
    b.link(fw_name, objs, t, s, env, fw_dir / fw_name, dylib=True)
    shutil.copy2(fw_dir / fw_name, prod_fw / fw_name)
    env_fw = dict(env, EXECUTABLE_NAME=fw_name, PRODUCT_NAME=fw_name,
                  PRODUCT_BUNDLE_IDENTIFIER=expand(s.get("PRODUCT_BUNDLE_IDENTIFIER", "com.unity3d.framework"), env))
    fw_info = b.plist(p.dir / expand(s.get("INFOPLIST_FILE", "UnityFramework/Info.plist"), env), env_fw,
                      {"CFBundleSupportedPlatforms": ["iPhoneOS"], "MinimumOSVersion": s.get("IPHONEOS_DEPLOYMENT_TARGET", "12.0")})
    with open(fw_dir / "Info.plist", "wb") as f:
        plistlib.dump(fw_info, f, fmt=plistlib.FMT_BINARY)
    b.resources(t, fw_dir)

    # the app
    app_t, app_s, app_env, app_objs = b.compile_target("Unity-iPhone")
    exe = expand(app_s.get("PRODUCT_NAME", "$(TARGET_NAME)"), app_env) or "Unity-iPhone"
    exe = re.sub(r"[^A-Za-z0-9_.-]", "", exe) or "UnityApp"
    b.link("Unity-iPhone", app_objs, app_t, app_s, app_env, app / exe, dylib=False,
           extra=["-F", str(b.cache / "products"), "-framework", fw_name])
    b.resources(app_t, app)
    app_env.update(EXECUTABLE_NAME=exe, PRODUCT_NAME=exe,
                   PRODUCT_BUNDLE_IDENTIFIER=expand(app_s.get("PRODUCT_BUNDLE_IDENTIFIER", ""), app_env))
    info = b.plist(p.dir / expand(app_s.get("INFOPLIST_FILE", "Info.plist"), app_env), app_env)
    info.update({"CFBundleExecutable": exe, "CFBundleSupportedPlatforms": ["iPhoneOS"],
                 "MinimumOSVersion": app_s.get("IPHONEOS_DEPLOYMENT_TARGET", "12.0"), "DTPlatformName": "iphoneos",
                 "UIDeviceFamily": [1, 2], "UIRequiredDeviceCapabilities": ["arm64", "metal"]})
    for k in ("UILaunchStoryboardName", "UILaunchStoryboardName~iphone", "UILaunchStoryboardName~ipad",
              "UILaunchStoryboardName~ipod", "UILaunchImages", "UILaunchImages~ipad"):
        info.pop(k, None)
    info["UILaunchScreen"] = {}
    app_icons(p.dir, app, info)
    with open(app / "Info.plist", "wb") as f:
        plistlib.dump(info, f, fmt=plistlib.FMT_BINARY)
    (app / "PkgInfo").write_text("APPL????")
    print(f"app bundle: {app}  (executable {exe})")


if __name__ == "__main__":
    main()
