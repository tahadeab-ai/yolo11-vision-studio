#!/usr/bin/env python3
"""One bounded pure Kotlin/JVM qualification, no Gradle/Android/native/model.
Official hosted image toolchain only; no toolchain download or fallback.
"""
import hashlib
import json
import os
from pathlib import Path
import re
import resource
import signal
import stat
import subprocess
import sys
import tempfile
import time
import zipfile

BASE="1b60aa0464c4a628411ecbf5eae1dc8c51f16188"
REPO="tahadeab-ai/yolo11-vision-studio"
BRANCH="refs/heads/qual/yolo-prepared-media-1b60aa04-v1"
GUARD=".github/scripts/yolo_prepared_media_qualification.py"
WORKFLOW=".github/workflows/yolo-prepared-media-pure-jvm.yml"
MAIN="mobile_app/android/app/src/main/kotlin/com/taha/yoloncnn/MainActivity.kt"
CORE="mobile_app/android/app/src/main/kotlin/com/taha/yoloncnn/PreparedMediaAdmission.kt"
TEST="mobile_app/android/app/src/test/kotlin/com/taha/yoloncnn/PreparedMediaAdmissionContractTest.kt"
POST={"mobile_app/android/app/src/main/kotlin/com/taha/yoloncnn/MainActivity.kt":"70ea41374dfa4b4687bdc1b3f68c64fa8fa6accc","mobile_app/android/app/src/main/kotlin/com/taha/yoloncnn/PreparedMediaAdmission.kt":"32ffa2b9bd161e58ca87589de7c542822024b5bb","mobile_app/android/app/src/test/kotlin/com/taha/yoloncnn/PreparedMediaAdmissionContractTest.kt":"af6fd3de2d3c19f97782cdbdc5ec982dfc81f4d1"}
PINS={"mobile_app/android/app/src/main/java/com/tencent/yolo11ncnn/YOLO11Ncnn.java":"88be161bc336fe0e231512e8f6fb4792382bc4f6","mobile_app/android/app/src/main/cpp/yolo11ncnn_feed.cpp":"d66b2811e8167761b5f601a33e2cb87981d9a5ac","mobile_app/android/app/build.gradle.kts":"2be6a15bd6ef9a33c4667edda9ae218cb1c01291","mobile_app/lib/core/services/nihui_native_controller.dart":"7f35ec1f9546285f58ef31a226daeb66398449ed","mobile_app/android/app/src/main/kotlin/com/taha/yoloncnn/ModelAssets.kt":"ff3311ad3b7a4dd1e612c75b552124a0faeee85f","mobile_app/android/app/src/main/jniLibs/arm64-v8a/libyolo11ncnn.so":"f2e84e7b085941da81413d075df7dcbc39a3fdda","mobile_app/android/app/src/main/jniLibs/arm64-v8a/libyolo11ncnn_feed.so":"70e52cd71eb5b61b2ea6b062abb8cac574405b33",".github/workflows/android_release.yml":"53d2a8ea3462bf6371e2170ae08a9e6dcabc398c"}
MAIN_BEFORE="4c11bef851faa9d803b948a498ac1e47d62d5344"
CASES=["packed_current_producer","aligned_row_padding","bounded_max_stride","zero_width","negative_width","zero_height","negative_height","odd_width","odd_height","swapped_dimensions","unnegotiated_even_dimensions","overflow_dimensions","negative_stride","short_stride","unaligned_stride","oversize_stride","overflow_stride","short_pixel_storage","extra_pixel_storage","zero_pixel_storage","negative_pixel_storage","short_allocation","oversize_allocation","negative_allocation","unsupported_format","recycled","unnegotiated_90","unnegotiated_180","unnegotiated_270","invalid_orientation","unnegotiated_360"]
KOTLIN=Path("/usr/share/kotlinc/bin/kotlinc")
STDLIB=Path("/usr/share/kotlinc/lib/kotlin-stdlib.jar")
JAVA_HOME=Path("/usr/lib/jvm/temurin-17-jdk-amd64")
JAVA=JAVA_HOME/"bin/java"
MAX_LOG=32768
ROOT=None
RETAINED=[]
stage="ADMISSION"

class Hold(Exception):
    pass

def need(ok, code):
    if not ok:
        raise Hold(code)

def git(*args):
    # No lazy fetch while qualifying metadata. Checkout alone may fetch the
    # exact sparse source blobs. No raw git output/errors are logged.
    result=subprocess.run(["/usr/bin/git",*args], env={"PATH":"/usr/bin:/bin",
        "LANG":"C","GIT_NO_LAZY_FETCH":"1","GIT_CONFIG_COUNT":"1",
        "GIT_CONFIG_KEY_0":"core.autocrlf","GIT_CONFIG_VALUE_0":"false"},
        stdin=subprocess.DEVNULL,stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,
        timeout=30,check=False)
    need(result.returncode==0 and len(result.stdout)<=2*1024*1024,"GIT_RECEIPT_HOLD")
    return result.stdout

def tree_blob(ref,path):
    raw=git("ls-tree","-z",ref,"--",path)
    if not raw:return None
    m=re.fullmatch(rb"(100644|100755) blob ([0-9a-f]{40})\t"+re.escape(path.encode())+rb"\0",raw)
    need(m is not None,"TREE_BLOB_HOLD")
    return m.group(2).decode("ascii")

def regular(path):
    path=path.absolute()
    st=path.lstat()
    return (stat.S_ISREG(st.st_mode) and not path.is_symlink() and
            path.resolve(strict=True)==path and
            all(stat.S_ISDIR(p.lstat().st_mode) and not p.is_symlink() for p in path.parents))

def source():
    head=os.environ["GITHUB_SHA"]
    event=json.loads(Path(os.environ["GITHUB_EVENT_PATH"]).read_text(encoding="utf-8"))
    need(os.environ.get("GITHUB_EVENT_NAME")=="push" and os.environ.get("GITHUB_RUN_ATTEMPT")=="1" and
         os.environ["GITHUB_REPOSITORY"]==REPO and os.environ["GITHUB_REF"]==BRANCH and
         os.environ["GITHUB_WORKFLOW_REF"]==REPO+"/"+WORKFLOW+"@"+BRANCH and
         os.environ["GITHUB_WORKFLOW_SHA"]==head,"WORKFLOW_HOLD")
    need(event.get("before")=="0"*40 and event.get("after")==head and event.get("ref")==BRANCH and
         event.get("created") is True and event.get("deleted") is False and
         event.get("sender",{}).get("login")=="tahadeab-ai" and
         type(event.get("sender",{}).get("id")) is int and event["sender"]["id"]==298242713,"FIRST_OWNER_PUSH_HOLD")
    need(git("rev-list","--parents","-n1","HEAD").decode().split()==[head,BASE] and
         git("rev-parse",BASE+"^{tree}").decode().strip()=="3c03fa4bec0fea5843ea1fa6a07320268fa2cb8c","BASE_HOLD")
    expected={MAIN:"M",CORE:"A",TEST:"A",GUARD:"A",WORKFLOW:"A"}
    delta=git("diff-tree","--no-commit-id","--name-status","--no-renames","-r","-z",BASE,"HEAD").split(b"\0")
    need(delta[-1:]==[b""] and len(delta)==2*len(expected)+1,"DELTA_SIZE_HOLD")
    need({delta[i+1].decode():delta[i].decode() for i in range(0,len(delta)-1,2)}==expected,"DELTA_HOLD")
    need(tree_blob(BASE,MAIN)==MAIN_BEFORE,"MAIN_PRE_HOLD")
    for path in (CORE,TEST,GUARD,WORKFLOW):need(tree_blob(BASE,path) is None,"ADDED_PATH_HOLD")
    for path,digest in PINS.items():
        need(tree_blob(BASE,path)==digest and tree_blob("HEAD",path)==digest,"PIN_HOLD")
    for path,digest in POST.items():
        need(tree_blob("HEAD",path)==digest,"POST_PIN_HOLD")
    working=set(POST)|{GUARD,WORKFLOW}
    for path in working:
        p=Path(path)
        need(regular(p) and git("hash-object","--no-filters",path).decode().strip()==tree_blob("HEAD",path),"WORKING_PIN_HOLD")
    need(not git("status","--porcelain=v1","-z","--untracked-files=all"),"DIRTY_HOLD")
    # The official checkout action uses blob:none for sparse checkout.
    need(git("config","--get","remote.origin.promisor").strip()==b"true" and
         git("config","--get","remote.origin.partialclonefilter").strip()==b"blob:none","SPARSE_FILTER_HOLD")
    raw=git("ls-files","-t","-z").split(b"\0")
    need(raw[-1:]==[b""] and all(row[:2] in (b"H ",b"S ") for row in raw[:-1]),"SPARSE_INDEX_HOLD")
    need({row[2:].decode() for row in raw[:-1] if row[:2]==b"H "}==working,"SPARSE_WORKING_SET_HOLD")
    # Inspect only local object identities, never read or request any binary
    # or weight. Missing promisor objects are not fetched by batch-all-objects.
    protected=set()
    for row in git("ls-tree","-r","-z","HEAD").split(b"\0")[:-1]:
        meta,path=row.split(b"\t",1)
        fields=meta.split()
        if len(fields)==3 and fields[1]==b"blob" and (b"/jniLibs/" in path or
                path.lower().endswith((b".so",b".dll",b".apk",b".aab",b".gguf",b".onnx",b".tflite",b".bin",b".param",b".pt",b".pth",b".safetensors"))):
            protected.add(fields[2])
    need(len(protected)>=2,"PROTECTED_TREE_HOLD")
    local=git("cat-file","--batch-all-objects","--batch-check=%(objectname) %(objecttype)").splitlines()
    need(all(re.fullmatch(rb"[0-9a-f]{40} (blob|tree|commit|tag)",row) for row in local),"LOCAL_OBJECT_RECEIPT_HOLD")
    need(not protected.intersection(row.split()[0] for row in local),"PROTECTED_OBJECT_PRESENT_HOLD")
    need(not os.path.lexists("mobile_app/android/app/src/main/jniLibs"),"NATIVE_WORKTREE_HOLD")
    text=Path(MAIN).read_text(encoding="utf-8")
    need(text.count("feedPreparedMedia(")==6 and text.count("yolo11ncnn.feedBitmap(")==1 and
         "feedNv21(" not in text and "if (!Thread.holdsLock(nativeLock)" in text and
         "return yolo11ncnn.feedBitmap(bitmap, orientation)" in text,"CALLER_SOURCE_HOLD")

def trusted_tool(path,root,require_locked):
    # The hosted image supplies the compiler/JDK. No hostile same-account
    # containment claim; the official Temurin installation may be writable.
    resolved=path.resolve(strict=True)
    need(resolved.is_relative_to(root) and regular(resolved),"TOOL_PATH_HOLD")
    for p in (resolved,*resolved.parents):
        st=p.lstat()
        need(st.st_uid==0,"TOOL_OWNER_HOLD")
        if require_locked:need(st.st_mode&0o022==0,"TOOL_MODE_HOLD")
    return resolved

def limits():
    resource.setrlimit(resource.RLIMIT_CORE,(0,0))
    resource.setrlimit(resource.RLIMIT_NOFILE,(128,128))
    resource.setrlimit(resource.RLIMIT_CPU,(90,90))
    resource.setrlimit(resource.RLIMIT_FSIZE,(32*1024*1024,32*1024*1024))

def group_absent(pid):
    try:os.killpg(pid,0)
    except ProcessLookupError:return True
    except PermissionError:return False
    return False

def file_identity(st):
    return (st.st_dev,st.st_ino,st.st_uid,st.st_mode,st.st_nlink)

def exact_output(path,fd,identity):
    st=os.fstat(fd)
    need(file_identity(st)==identity and file_identity(path.lstat())==identity and
         stat.S_ISREG(st.st_mode) and st.st_nlink==1 and 0<=st.st_size<=MAX_LOG,"LOG_ID_OR_SIZE_HOLD")
    os.lseek(fd,0,os.SEEK_SET)
    data=os.read(fd,MAX_LOG+1)
    need(len(data)==st.st_size and os.read(fd,1)==b"" and
         file_identity(os.fstat(fd))==identity and file_identity(path.lstat())==identity,"LOG_READ_HOLD")
    return data

def run_owned(argv,label,seconds,env):
    # Direct child stays unreaped until monotonic observation. No broad kill,
    # no retry of failed retirement, no success with any process-group residue.
    out=ROOT/(label+".stdout");err=ROOT/(label+".stderr")
    fds=[]
    try:
        for path in (out,err):
            fd=os.open(path,os.O_RDWR|os.O_CREAT|os.O_EXCL|os.O_NOFOLLOW|os.O_CLOEXEC,0o600)
            fds.append(fd)
        identities=[file_identity(os.fstat(fd)) for fd in fds]
        deadline=time.monotonic()+seconds
        child=subprocess.Popen([str(arg) for arg in argv],cwd=ROOT,env=env,
            stdin=subprocess.DEVNULL,stdout=fds[0],stderr=fds[1],start_new_session=True,preexec_fn=limits)
        RETAINED.append(child)
        need(os.getpgid(child.pid)==child.pid,"OWNED_GROUP_HOLD")
        while True:
            if time.monotonic()>=deadline:
                # The direct child was not reaped and its exact group remains
                # checked immediately before signaling. Timeout never passes.
                observed=os.waitid(os.P_PID,child.pid,os.WEXITED|os.WNOHANG|os.WNOWAIT)
                if observed is None:
                    need(os.getpgid(child.pid)==child.pid,"RETIRE_GROUP_HOLD")
                    os.killpg(child.pid,signal.SIGKILL)
                child.wait(timeout=5)
                need(group_absent(child.pid),"RETIRE_GROUP_HOLD")
                RETAINED.remove(child)
                raise Hold("DEADLINE_HOLD")
            observed=os.waitid(os.P_PID,child.pid,os.WEXITED|os.WNOHANG|os.WNOWAIT)
            if observed is not None:break
            time.sleep(0.02)
        code=child.wait(timeout=1)
        need(group_absent(child.pid),"GROUP_ABSENCE_HOLD")
        RETAINED.remove(child)
        need(time.monotonic()<deadline and code==0,"EXIT_OR_DEADLINE_HOLD")
        return tuple(exact_output(p,fd,ident) for p,fd,ident in zip((out,err),fds,identities))
    finally:
        for fd in fds:os.close(fd)

def main():
    global ROOT,stage
    source()
    print("YOLO_PREPARED_MEDIA_EXACT_SPARSE_SOURCE_PASS",flush=True)
    stage="TOOLCHAIN"
    kotlinc=trusted_tool(KOTLIN,Path("/usr/share/kotlinc"),True)
    stdlib=trusted_tool(STDLIB,Path("/usr/share/kotlinc"),True)
    need(Path(os.environ["JAVA_HOME_17_X64"])==JAVA_HOME,"JAVA_HOME_PIN_HOLD")
    java=trusted_tool(JAVA,JAVA_HOME,False)
    temp=Path(os.environ["RUNNER_TEMP"]).absolute()
    need(temp.resolve(strict=True)==temp and temp.is_dir() and not temp.is_symlink(),"RUNNER_TEMP_HOLD")
    ROOT=Path(tempfile.mkdtemp(prefix="yolo-prepared-media-",dir=temp))
    need(ROOT.resolve(strict=True)==ROOT and ROOT.stat().st_uid==os.getuid() and
         stat.S_IMODE(ROOT.stat().st_mode)==0o700,"ROOT_HOLD")
    home=ROOT/"home";home.mkdir(mode=0o700)
    env={"PATH":"/usr/bin:/bin","LANG":"C.UTF-8","LC_ALL":"C.UTF-8","HOME":str(home),
         "TMPDIR":str(ROOT),"JAVA_HOME":str(JAVA_HOME),"JAVA_OPTS":"-Xms32m -Xmx512m"}
    out,err=run_owned([java,"-version"],"java-version",10,env)
    need(not out and len(err.splitlines())==3 and
         re.fullmatch(rb'openjdk version "17\.0\.21"( [0-9]{4}-[0-9]{2}-[0-9]{2})?( LTS)?',err.splitlines()[0]) is not None and
         b"(build 17.0.21+2" in err.splitlines()[1],"JAVA_VERSION_HOLD")
    out,err=run_owned([kotlinc,"-version"],"kotlin-version",20,env)
    need((not out or not err) and re.fullmatch(rb"info: kotlinc-jvm 2\.5\.0 \(JRE 17\.0\.21\+2[-A-Za-z0-9.]*\)\n",out+err) is not None,
         "KOTLIN_VERSION_HOLD")
    print("YOLO_PREPARED_MEDIA_TOOLCHAIN_PASS kotlin=2.5.0 java=17.0.21+2",flush=True)
    stage="COMPILE"
    jar=ROOT/"prepared-media-contract.jar"
    core=Path(CORE).absolute();test=Path(TEST).absolute()
    need(not os.path.lexists(jar) and regular(core) and regular(test),"INPUT_OR_OUTPUT_HOLD")
    out,err=run_owned([kotlinc,core,test,"-jvm-target","17","-module-name","prepared_media_contract","-no-reflect","-d",jar],"compile",90,env)
    need(not out and not err,"COMPILER_OUTPUT_HOLD")
    st=jar.lstat()
    need(regular(jar) and st.st_uid==os.getuid() and st.st_nlink==1 and 0<st.st_size<=1024*1024,"JAR_HOLD")
    jar_sha=hashlib.sha256(jar.read_bytes()).hexdigest()
    expected={"META-INF/MANIFEST.MF","META-INF/prepared_media_contract.kotlin_module",
        "com/taha/yoloncnn/PreparedMediaAdmission.class",
        "com/taha/yoloncnn/PreparedMediaAdmissionContractTest.class",
        "com/taha/yoloncnn/PreparedMediaAdmissionContractTest$Metadata.class"}
    with zipfile.ZipFile(jar) as z:
        rows=z.infolist()
        need(len(rows)==len(expected) and {row.filename for row in rows}==expected and
             sum(row.file_size for row in rows)<=1024*1024 and z.testzip() is None,"JAR_CONTENT_HOLD")
    print("YOLO_PREPARED_MEDIA_PURE_KOTLIN_COMPILE_PASS sources=2 android_compile=0",flush=True)
    stage="TEST"
    out,err=run_owned([java,"-Xmx128m","-Djava.io.tmpdir="+str(ROOT),"-cp",str(jar)+":"+str(stdlib),
        "com.taha.yoloncnn.PreparedMediaAdmissionContractTest"],"test",15,env)
    expected_output=("".join("YOLO_PREPARED_MEDIA_CASE_PASS "+case+"\n" for case in CASES)+
                     "YOLO_PREPARED_MEDIA_CONTRACT_PASS cases=31 native_calls=0\n").encode("ascii")
    need(len(CASES)==31 and len(set(CASES))==31 and out==expected_output and not err,"TEST_RECEIPT_HOLD")
    need(regular(jar) and file_identity(jar.lstat())==file_identity(st) and
         hashlib.sha256(jar.read_bytes()).hexdigest()==jar_sha and not RETAINED,"TEST_IMAGE_OR_RETIRE_HOLD")
    stage="FINAL_SOURCE"
    source()
    # Only after exact real test, clean group retirement and reverified source.
    print(out.decode("ascii"),end="",flush=True)
    print("YOLO_PREPARED_MEDIA_FINAL_SOURCE_NO_NATIVE_OBJECTS_PASS",flush=True)
    print("YOLO_PREPARED_MEDIA_OWNED_EPHEMERAL_ROOT_RETAINED no_upload",flush=True)

if __name__=="__main__":
    try:
        if sys.argv[1:]==["--final-source-only"]:
            stage="FINAL_SOURCE_ONLY"
            source()
            print("YOLO_PREPARED_MEDIA_FINAL_SOURCE_ONLY_PASS",flush=True)
        else:
            need(sys.argv[1:]==[],"ARGUMENT_HOLD")
            main()
    except Hold as exc:
        print("YOLO_PREPARED_MEDIA_HOLD stage="+stage+" code="+str(exc),flush=True)
        sys.exit(1)
    except BaseException:
        print("YOLO_PREPARED_MEDIA_HOLD stage="+stage+" code=FIXED_UNCLASSIFIED_HOLD",flush=True)
        sys.exit(1)
