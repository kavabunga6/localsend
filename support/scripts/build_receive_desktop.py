#!/usr/bin/env python3
"""Build an independently distributed Receive Tab package on its native OS, in a temporary working tree.
No vendor signing credentials, notarization, publishing or system changes.
"""
from pathlib import Path
import argparse, hashlib, json, os, platform, plistlib, re, shutil, subprocess as sp, tempfile, zipfile

FLUTTER = '3.41.9'
REV = '00b0c91f06209d9e4a41f71b7a512d6eb3b9c694'
RUST = '1.97.1'

def require(ok, message):
    if not ok:
        raise SystemExit(message)

def run(cwd, *args, capture=False):
    return sp.run([str(x) for x in args], cwd=cwd, check=True,
                  text=True, encoding='utf-8', stdout=sp.PIPE if capture else None).stdout

def tree(src, dest):
    # Stage only committed project inputs. Never package ignored settings,
    # local toolchains, a developer's keychain or a previous build directory.
    require((src/'app/lib/provider/network/server/receive_gate.dart').is_file(), 'Not the receive-tab fork.')
    require('start_receive_scoped' in (src/'packages/core/src/discovery/mod.rs').read_text(encoding='utf-8'), 'Missing Rust receive gate.')
    require(json.loads((src/'.fvmrc').read_text())['flutter']==FLUTTER, 'Flutter pin changed.')
    require('channel = "'+RUST+'"' in (src/'rust-toolchain.toml').read_text(), 'Rust pin changed.')
    inputs = ('app','packages',
                'Cargo.toml','Cargo.lock','cli','server','pubspec.yaml','pubspec.lock',
                'rust-toolchain.toml','.fvmrc','LICENSE','README.md','support/build/windows/x64')
    run(src, 'git', 'diff', '--quiet', 'HEAD', '--', *inputs)
    files = run(src,'git','ls-files','-z','--',*inputs,capture=True).split('\0')
    for rel in filter(None,files):
        source=src/rel
        require(source.is_file() and not source.is_symlink() and source.resolve().is_relative_to(src), 'Unsupported input: '+rel)
        out=dest/rel
        out.parent.mkdir(parents=True,exist_ok=True)
        shutil.copy2(source,out)
    require((dest/'app/test/unit/provider/receive_gate_test.dart').exists(), 'Missing gate tests.')
    require((dest/'app/lib/gen/strings.g.dart').exists(), 'Missing generated Dart sources.')
    require((dest/'pubspec.lock').exists() and (dest/'Cargo.lock').exists(), 'Missing lockfile.')

def change(path, old, new, n=1):
    text=path.read_text(encoding='utf-8')
    require(text.count(old)==n, f'Unexpected project structure {path.name}: {old!r}')
    path.write_text(text.replace(old,new), encoding='utf-8')

def prepare_windows(base):
    # Portable only. Omit MSIX shell registration, as in the upstream ZIP.
    cmake=base/'app/windows/CMakeLists.txt'
    change(cmake,'  "localsend_msix_helper.msix"\n  "install_msix_helper.ps1"\n','')
    rc=base/'app/windows/runner/Runner.rc'
    change(rc,'VALUE "ProductName", "LocalSend"', 'VALUE "ProductName", "Receive Tab Preview"')
    change(rc,'VALUE "FileDescription", "LocalSend"', 'VALUE "FileDescription", "Receive Tab Preview"')
    change(rc,'VALUE "CompanyName", "Tien Do Nam"', 'VALUE "CompanyName", "Local development build"')
    require('install_msix_helper' not in cmake.read_text(), 'MSIX still enabled.')

def prepare_mac(base):
    root=base/'app/macos'
    proj=root/'Runner.xcodeproj/project.pbxproj'
    # Current Xcode toolchains require a deployment target of at least macOS 12.
    change(root/'Podfile', "'11.0'", "'12.0'", 2)
    change(proj, 'MACOSX_DEPLOYMENT_TARGET = 11.0;', 'MACOSX_DEPLOYMENT_TARGET = 12.0;', 6)
    change(proj, 'MACOSX_DEPLOYMENT_TARGET = 10.15;', 'MACOSX_DEPLOYMENT_TARGET = 12.0;', 3)
    # Never use the original author's signing team or application container.
    change(root/'Runner/Configs/AppInfo.xcconfig','org.localsend.localsendApp','local.receivetab.preview')
    change(proj,'org.localsend.localsendApp.ShareExtension','local.receivetab.preview.ShareExtension',3)
    change(proj,'DEVELOPMENT_TEAM = 3W7H4PYMCV;', 'DEVELOPMENT_TEAM = "";',6)
    change(proj,'= "Apple Development";', '= "-";',12)
    change(proj,'ENABLE_HARDENED_RUNTIME = YES;', 'ENABLE_HARDENED_RUNTIME = NO;',4)
    change(proj,'CODE_SIGN_STYLE = Automatic;', 'CODE_SIGN_STYLE = Manual;',7)
    # No app group or Apple team in a local ad-hoc build. Omit the system
    # Share extension but keep the sandbox, local network and file controls.
    for ref in ('053DADE82C8945EF00C3B4DE /* Embed Foundation Extensions */',
                '053DADE62C8945EF00C3B4DE /* PBXTargetDependency */'):
        change(proj,'\t\t\t\t'+ref+',\n','')
    swift=root/'Runner/Shared.swift'
    change(swift,'let teamIdentifierPrefix = Bundle.main.infoDictionary!["AppIdentifierPrefix"] as! String\n', '')
    change(swift,r'let sharedDefaults = UserDefaults(suiteName: "\(teamIdentifierPrefix)localsend.shared_group")!',
           'let sharedDefaults = UserDefaults.standard')
    for name in ('DebugProfile.entitlements','Release.entitlements'):
        path=root/'Runner'/name
        data=plistlib.loads(path.read_bytes())
        del data['com.apple.security.application-groups']
        for field in ('app-sandbox','network.client','network.server','files.user-selected.read-write'):
            require(data.get('com.apple.security.'+field) is True,'Missing sandbox permission: '+field)
        path.write_bytes(plistlib.dumps(data))
    info=root/'Runner/Info.plist'
    data=plistlib.loads(info.read_bytes())
    require(data.get('NSLocalNetworkUsageDescription'), 'Missing network permission text.')
    data.pop('AppIdentifierPrefix',None)
    data.pop('NSServices',None)
    data['CFBundleName']='Receive Tab Preview'
    data['CFBundleDisplayName']='Receive Tab Preview'
    info.write_bytes(plistlib.dumps(data))
    require('3W7H4PYMCV' not in proj.read_text(), 'Unexpected signing team.')

def desktop(base, target, out, version_name):
    flutter=shutil.which('flutter')
    require(flutter and shutil.which('cargo') and shutil.which('rustup'), 'Flutter and Rust are required.')
    # A fresh checkout emits SDK/bootstrap progress before machine-readable
    # output. Bootstrap once without parsing, then verify the exact revision.
    run(base,flutter,'--version')
    machine=run(base,flutter,'--version','--machine',capture=True)
    lines=machine.splitlines()
    start=next((i for i,line in enumerate(lines) if line.lstrip().startswith('{')),None)
    require(start is not None, 'Flutter did not emit machine-readable version data.')
    version,_=json.JSONDecoder().raw_decode('\n'.join(lines[start:]).lstrip())
    require(version.get('frameworkRevision')==REV, 'Use Flutter '+FLUTTER+' at commit '+REV)
    run(base,'rustc','--version')
    if target=='macos':
        os.environ['MACOSX_DEPLOYMENT_TARGET'] = '12.0'
        run(base,'xcodebuild','-version')
        run(base,'pod','--version')
    app=base/'app'
    pubspec=app/'pubspec.yaml'
    previous, = re.findall(r'^version: ([0-9]+\.[0-9]+\.[0-9]+)\+[0-9]+$', pubspec.read_text(), re.M)
    change(pubspec, f'version: {previous}+', f'version: {version_name}+')
    run(app,flutter,'pub','get','--enforce-lockfile')
    run(app,flutter,'test','--no-pub','test/unit/provider/receive_gate_test.dart')
    run(app,flutter,'build',target,'--release','--no-pub')
    if target=='windows':
        release=app/'build/windows/x64/runner/Release'
        for part in ('localsend_app.exe','flutter_windows.dll','rust_lib_localsend_app.dll',
                     'data/app.so','data/icudtl.dat','data/flutter_assets/AssetManifest.bin'):
            require((release/part).is_file() and (release/part).stat().st_size>0, 'Missing release component '+part)
        # Portable profile. Never move a used settings.json between devices.
        (release/'settings.json').write_text('{}\n',encoding='utf-8')
        for dll in ('msvcp140.dll','vcruntime140.dll','vcruntime140_1.dll'):
            shutil.copy2(base/'support/build/windows/x64'/dll, release/dll)
        shutil.copy2(base/'LICENSE',release/'LICENSE.txt')
        artifact=out/f'ReceiveTab-{version_name}-windows-x64-unsigned.zip'
        with zipfile.ZipFile(artifact,'x',zipfile.ZIP_DEFLATED) as z:
            for path in release.rglob('*'):
                if path.is_file() and path.name not in ('localsend_app.exe.manifest','localsend_msix_helper.msix','install_msix_helper.ps1'):
                    z.write(path,path.relative_to(release))
        with zipfile.ZipFile(artifact) as z:
            require(z.testzip() is None,'Corrupt ZIP.')
    else:
        bundle=app/'build/macos/Build/Products/Release/LocalSend.app'
        require((bundle/'Contents/MacOS/LocalSend').is_file(), 'No Mac executable.')
        require(not list(bundle.rglob('*.appex')), 'Unexpected extension in ad-hoc build.')
        info = plistlib.loads((bundle/'Contents/Info.plist').read_bytes())
        require(info['CFBundleIdentifier']=='local.receivetab.preview','Wrong bundle ID.')
        require(info.get('LSMinimumSystemVersion')=='12.0', 'Unexpected minimum macOS version.')
        require('NSServices' not in info, 'Preview must not register the upstream system service.')
        # The login-item embed phase can leave a stale signature on clean CI.
        # Seal it before the outer bundle without granting the helper new entitlements.
        helper = bundle/'Contents/Library/LoginItems/LaunchAtLoginHelper.app'
        require(helper.is_dir(), 'Missing expected LoginItems helper.')
        run(app,'codesign','--force','--sign','-','--timestamp=none',
            '--preserve-metadata=entitlements',helper)
        run(app,'codesign','--verify','--strict','--verbose=2',helper)
        run(app,'codesign','--force','--sign','-','--timestamp=none',
            '--entitlements',app/'macos/Runner/Release.entitlements',bundle)
        run(app,'codesign','--verify','--deep','--strict','--verbose=2',bundle)
        signature=sp.run(['codesign','-dvv',str(bundle)],capture_output=True,check=True,text=True)
        require('Signature=adhoc' in signature.stderr, 'Expected ad hoc signature.')
        framework_binaries = [
            p for p in bundle.rglob('*')
            if p.is_file() and not p.is_symlink()
            and any(parent.suffix == '.framework' and parent.stem == p.name for parent in p.parents)
        ]
        for binary in [bundle/'Contents/MacOS/LocalSend', *bundle.rglob('*.dylib'), *framework_binaries]:
            run(app,'lipo',binary,'-verify_arch','arm64','x86_64')
        entitlements = sp.run(['codesign','-d','--entitlements','-','--xml',str(bundle)],
                              capture_output=True,check=True).stdout
        for key in ('app-sandbox', 'network.client', 'network.server'):
            require(plistlib.loads(entitlements).get('com.apple.security.'+key) is True,
                    'Missing signed sandbox entitlement: '+key)
        artifact=out/f'ReceiveTab-{version_name}-macOS-universal-adhoc.zip'
        require(not artifact.exists(),'Use a new output directory.')
        pack=base/'MacPreview'
        pack.mkdir()
        shutil.copy2(base/'LICENSE',pack/'LICENSE.txt')
        shutil.move(bundle,pack/'Receive Tab Preview.app')
        run(app,'ditto','-c','-k','--sequesterRsrc',pack,artifact)
        run(app,'unzip','-tq',artifact)
        extracted=base/'MacArchiveCheck'
        run(app,'ditto','-x','-k',artifact,extracted)
        run(app,'codesign','--verify','--deep','--strict','--verbose=2',
            extracted/'Receive Tab Preview.app')
    digest=hashlib.sha256(artifact.read_bytes()).hexdigest()
    artifact.with_suffix('.zip.sha256').write_text(digest+'  '+artifact.name+'\n')
    print(artifact.name,digest)

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('target',choices=['windows','macos'])
    parser.add_argument('--root',type=Path,default=Path.cwd())
    parser.add_argument('--out',type=Path,default=Path('desktop-out'))
    parser.add_argument('--version-name', default='1.19.0')
    parser.add_argument('--check',action='store_true',help='Stage and validate build inputs only. No package is created.')
    args=parser.parse_args()
    require(re.fullmatch(r'[0-9]+\.[0-9]+\.[0-9]+', args.version_name), 'Expected a semantic version.')
    if not args.check:
        host=platform.system()
        require((host=='Windows' and platform.machine().lower() in ('amd64','x86_64') and args.target=='windows')
                or (host=='Darwin' and args.target=='macos'), 'This target needs a native Windows x64 or macOS build host.')
    os.environ.update(FLUTTER_SUPPRESS_ANALYTICS='true',DART_SUPPRESS_ANALYTICS='true',COCOAPODS_DISABLE_STATS='true',
                      RUSTUP_TOOLCHAIN=RUST)
    with tempfile.TemporaryDirectory(prefix='rt-') as tmp:
        base=Path(tmp).resolve()
        tree(args.root.resolve(),base)
        (prepare_windows if args.target=='windows' else prepare_mac)(base)
        if args.check:
            print('Source preflight OK:',args.target,'(no compilation)')
            return
        args.out.mkdir(parents=True,exist_ok=True)
        desktop(base,args.target,args.out.resolve(),args.version_name)

if __name__=='__main__':
    main()
