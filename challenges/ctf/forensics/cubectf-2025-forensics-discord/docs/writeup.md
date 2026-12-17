# discord Writeup

## 题目信息
- 比赛：CubeCTF 2025
- 类别：forensics
- 作者：@poke_player and @ajmeese7
- Flag 格式：`uscg{***REDACTED***}`
- 附件：`discord_disk.ad1`（FTK Imager 逻辑磁盘镜像，约 632MB）

## 题目背景
题目描述：用户在 Discord 上收到朋友发来的一张图片，但对方随后删除了消息。用户找了一个"能恢复图片"的程序来运行，结果程序只是把 Discord 关掉了。我们需要从磁盘镜像里把那张被删的图片恢复出来。

核心思路：Discord 即便在消息被删除后，下载过的图片仍会留在本地缓存目录里。但本题里这些缓存文件被一个名为 `encrypt.exe` 的恶意程序用 AES-256-CBC 加密成了 `.enc`。我们需要逆向这个加密器、还原密钥、解密缓存，最后在解出来的图片里找到 flag。

## 解题流程（Step-by-Step）

### Step 0：从 .ad1 镜像中提取文件

`.ad1` 是 AccessData（FTK）的自定义逻辑镜像格式。可选的提取方式：

- **FTK Imager（Windows GUI）**：直接 `File → Add Evidence Item → Image File`，然后右键文件夹 `Export Files` 即可导出整个目录树。
- **Linux 命令行**：
  - `pyewf` / `libewf`：Python 库，可遍历 AD1 内部结构并导出文件。
  - `affuse` + `mount`：把 AD1 挂载成虚拟磁盘后用普通文件系统工具访问。
  - `autopsy`：导入后用其文件浏览/导出功能。
  - 新版 `7z` / `binwalk` 有时也能部分提取，但对 AD1 不一定可靠。

导入后典型的目录结构（Windows 用户 `Admin`）：
```
C:\Users\Admin\
├── Downloads\
│   ├── DiscordSetup.exe
│   └── encrypt.exe          ← 可疑的加密器（PyInstaller 打包）
└── AppData\Roaming\discord\
    ├── sentry\scope_v3.json ← 含 Discord user id
    └── Cache\Cache_Data\    ← 全是 .enc 加密缓存文件
        ├── f_000001.enc
        ├── f_000002.enc
        ├── ...
        └── index
```

两个明显异常：
1. `Cache_Data` 下本应是 PNG/JPEG/WebP 等媒体文件，现在全是 `.enc` 后缀（高熵、加密）。
2. `Downloads` 里有个 `encrypt.exe`（加上正常的 `DiscordSetup.exe`）。

### Step 1：逆向 encrypt.exe

对 `encrypt.exe` 跑 `strings`，能看到 `python3.dll`、`PyInstaller` archive header 等字符串，确认它是 PyInstaller 打包的 Python 程序（可能还套了 UPX 壳，先 `upx -d` 脱壳再继续）。

用 **pyinstxtractor** 解包：
```bash
pip install pyinstxtractor
pyinstxtractor encrypt.exe
# 生成 encrypt.exe_extracted/ 目录，里面有 encrypt.pyc 及依赖
```

然后用反编译器还原 `encrypt.pyc` 源码（任选其一）：
- **PyLingual**（在线，效果最好）：https://pylingual.io
- **decompyle++ / pycdc**（命令行）
- **uncompyle6**（老版本 Python）

反编译得到的 `encrypt.py` 完整逻辑如下：

```python
import json
import os
from pathlib import Path
import psutil
from Cryptodome.Cipher import AES
from Cryptodome.Protocol.KDF import PBKDF2
from Cryptodome.Util.Padding import pad

def get_appdata_path() -> Path:
    if os.getenv('APPDATA') is None:
        raise RuntimeError('APPDATA environment variable not set??')
    return Path(str(os.getenv('APPDATA'))).resolve()

if __name__ == '__main__':
    # 1. 杀掉所有 Discord.exe 进程，释放对缓存文件的占用
    for proc in psutil.process_iter():
        if proc.name() == 'Discord.exe':
            print(f'Killing Discord (pid {proc.pid})')
            try:
                proc.kill()
            except psutil.NoSuchProcess:
                print('Process is already dead, ignoring')

    # 2. 从 Discord 的 sentry 日志里读取 user id（用作派生密钥的"密码"）
    sentry_path = get_appdata_path() / 'Discord' / 'sentry' / 'scope_v3.json'
    with open(sentry_path, 'rb') as f:
        sentry_data = json.load(f)
    user_id = sentry_data['scope']['user']['id']

    # 3. 用 PBKDF2 从 user_id 派生 AES-256 密钥
    salt = b'BBBBBBBBBBBBBBBB'
    key = PBKDF2(str(user_id).encode(), salt, 32, 1000000)
    iv = b'BBBBBBBBBBBBBBBB'

    # 4. 遍历 Discord Cache_Data 目录，逐个 AES-256-CBC 加密
    cache_path = get_appdata_path() / 'Discord' / 'Cache' / 'Cache_Data'
    print(f'Encrypting files in {cache_path}...')
    for file in cache_path.iterdir():
        if not file.is_file():
            continue
        if file.suffix == '.enc':
            print(f'Skipping {file} (already encrypted)')
            continue
        try:
            with open(file, 'rb') as fp1:
                data = fp1.read()
        except PermissionError:
            print(f'Skipping {file} (file open)')
            continue
        cipher = AES.new(key, AES.MODE_CBC, iv=iv)
        ciphertext = cipher.encrypt(pad(data, 16))   # PKCS7 padding
        print(f'Encrypting {file}...')
        with open(file.with_suffix('.enc'), 'wb') as fp2:
            fp2.write(ciphertext)
        file.unlink()   # 删除原始文件
```

加密参数总结（全部硬编码、可复现）：

| 参数 | 值 |
|------|-----|
| 算法 | AES-256-CBC |
| 密码（password） | Discord user id（字符串） |
| salt | `b'BBBBBBBBBBBBBBBB'`（16 字节） |
| iv | `b'BBBBBBBBBBBBBBBB'`（16 字节，与 salt 相同） |
| PBKDF2 迭代次数 | 1,000,000 |
| dkLen（密钥长度） | 32 字节（256 位） |
| padding | PKCS7，块大小 16 |

### Step 2：从 scope_v3.json 取出 Discord user id

从镜像里导出 `%APPDATA%\Discord\sentry\scope_v3.json`，其中 `scope.user.id` 即所需的 Snowflake ID：

```json
{
  "scope": {
    "user": {
      "id": "1334198101459861555",
      ...
    }
  }
}
```

本题中 `user_id = "1334198101459861555"`。

> 也可以走另一条路：从 `DiscordSetup.exe` 的元数据 / 用户配置里找到 Discord 用户名，再查表得到对应的 18 位 Snowflake ID，结果一致。

### Step 3：解密所有 .enc 缓存文件

把 `Cache_Data` 目录导出到本地，用 `pycryptodome` 写解密脚本（参数与加密时完全一致）：

```python
import os
from pathlib import Path
from Cryptodome.Cipher import AES
from Cryptodome.Protocol.KDF import PBKDF2
from Cryptodome.Util.Padding import unpad

# 来自 scope_v3.json 的 Discord user id
USER_ID = "1334198101459861555"
SALT = b'BBBBBBBBBBBBBBBB'
IV   = b'BBBBBBBBBBBBBBBB'
ITERATIONS = 1_000_000
KEY_LEN = 32

CACHE_PATH = Path("./Cache_Data")   # 改成你导出 Cache_Data 的实际路径

# 用与加密端完全相同的参数派生密钥
key = PBKDF2(USER_ID.encode('utf-8'), SALT, dkLen=KEY_LEN, count=ITERATIONS)
print(f"[+] Derived key: {key.hex()}")

ok, fail = 0, 0
for enc in CACHE_PATH.glob('*.enc'):
    with open(enc, 'rb') as f:
        ciphertext = f.read()
    try:
        cipher = AES.new(key, AES.MODE_CBC, iv=IV)
        plaintext = unpad(cipher.decrypt(ciphertext), AES.block_size)
        # 解出的文件先去掉 .enc 后缀（Discord 缓存原名无扩展名，如 f_00003e）
        out = enc.with_suffix('')
        with open(out, 'wb') as f:
            f.write(plaintext)
        print(f"[+] {enc.name} -> {out.name} ({len(plaintext)} bytes)")
        ok += 1
    except Exception as e:
        print(f"[!] {enc.name}: {e}")
        fail += 1

print(f"Done: {ok} decrypted, {fail} failed.")
```

解密后 `Cache_Data` 目录下会出现一批无扩展名的文件，名字形如 `f_000001`、`f_000002`、…、`f_00008f`、`data_0`…`data_3`、`index`。这些就是 Discord 缓存的原始数据块（图片、音频、JS、字体等）。

### Step 4：按 magic bytes 还原扩展名，定位图片

Discord 缓存文件没有扩展名，需要靠文件头（magic number）识别类型并加上对应后缀，方便后续查看：

```python
from pathlib import Path

FILE_SIGNATURES = {
    '.png':  b'\x89\x50\x4E\x47\x0D\x0A\x1A\x0A',
    '.jpg':  b'\xFF\xD8\xFF',
    '.gif':  b'\x47\x49\x46\x38',
    '.webp': b'\x52\x49\x46\x46',   # RIFF，需再读偏移 8 处的 WEBP
    '.bmp':  b'\x42\x4D',
    '.ico':  b'\x00\x00\x01\x00',
    '.mp3':  b'\x49\x44\x33',
    '.flac': b'\x66\x4C\x61\x43',
    '.ogg':  b'\x4F\x67\x67\x53',
    '.wav':  b'\x52\x49\x46\x46',   # RIFF + WAVE
    '.mp4':  b'\x00\x00\x00\x18\x66\x74\x79\x70',
    '.mkv':  b'\x1A\x45\xDF\xA3',
    '.zip':  b'\x50\x4B\x03\x04',
    '.gz':   b'\x1F\x8B\x08',
    '.pdf':  b'\x25\x50\x44\x46\x2D',
}

def detect_ext(path: Path):
    with open(path, 'rb') as f:
        head = f.read(32)
    for ext, sig in FILE_SIGNATURES.items():
        if head.startswith(sig):
            if ext in ('.webp', '.wav', '.avi'):
                f = open(path, 'rb'); f.seek(8); fourcc = f.read(4); f.close()
                if fourcc == b'WEBP': return '.webp'
                if fourcc == b'WAVE': return '.wav'
                return None
            return ext
    return None

for p in sorted(Path("./Cache_Data").iterdir()):
    if not p.is_file() or p.suffix:
        continue
    ext = detect_ext(p)
    if ext:
        new = p.with_suffix(ext)
        i = 1
        while new.exists():
            new = p.with_suffix(f".{i}{ext}"); i += 1
        p.rename(new)
        print(f"{p.name} -> {new.name}")
```

跑完后会得到一批 `.png / .jpg / .webp / .mp3 / .mkv / .gz` 等文件（典型分布：~20 个 webp、~10 个 jpg、~5 个 png、若干 mp3/mkv/gz）。

### Step 5：逐张查看图片，找到 flag

把还原后的图片依次打开（或用 `eog`、`feh`、图片浏览器批量翻看），其中一张图片里直接画着 flag 文本。在本题中，flag 图片是 webp 格式（如 `f_00003e.webp` 附近的某个文件，具体编号可能因镜像版本略有差异，以实际解出的图片内容为准）。

> 提示：也可以对所有解出的文件 `strings | grep -i 'uscg{'`，能命中含 flag 文本的图片（如果图片以 PNG/JPG/WebP 容器内嵌明文方式存储文本，有时能直接 grep 到；拿不准就以看图为准）。

## Flag
`uscg{***REDACTED***}`

## 关键技术与工具
- **FTK Imager / pyewf / autopsy**：解析 `.ad1` 逻辑镜像并导出文件。
- **Discord 缓存取证**：图片即使消息被删，仍保留在 `%APPDATA%\discord\Cache\Cache_Data`。
- **PyInstaller 逆向**：`pyinstxtractor` 解包 → `PyLingual` / `pycdc` 反编译 `.pyc`。
- **AES-256-CBC + PBKDF2 密钥派生**：密钥来自可预测的 Discord user id，salt/iv 硬编码为 `b'B'*16`，1M 次迭代。
- **文件类型识别**：用 magic bytes 给无扩展名的缓存文件补后缀，定位图片。
- **pycryptodome**：`AES.new(key, AES.MODE_CBC, iv)` + `unpad(decrypt(ct), 16)` 解密。

## 漏洞/陷阱小结
- 加密器先 `proc.kill()` 杀掉 Discord 进程，单纯是为了释放缓存文件锁，确保能读/写/删除——这也是题目描述里"程序只是把 Discord 关掉了"的由来。
- 密钥派生用的是**公开可查的 Discord Snowflake ID**（存在本地 `scope_v3.json` 里），加上**静态 salt/iv**，因此对取证分析者来说毫无保密性可言，只要拿到磁盘镜像就能完整还原。
- 原始缓存文件被 `file.unlink()` 删除，但 `.enc` 副本留在了原地——这正是我们解密的目标。

## 参考 writeup
- https://sigsev.au/CubeCTF-2025/Forensics/discord/
- https://colding10.github.io/blog/cubectf2025/
- https://www.aristore.top/posts/CubeCTF2025/