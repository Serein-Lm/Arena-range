# Precise — Writeup / 解题指南

- **比赛**：L3akCTF 2026
- **类别**：forensics
- **分值**：405
- **作者**：Qurti, Miikie
- **Flag**：`L3AK{***REDACTED***}`

## 0. 题目背景

> The victim was infected, and it appears that the attacker was able to remotely control the victim's machine. The attacker's C2 infrastructure seems to still be alive. For some reason, it works when we use the victim's machine, but it refuses to connect in our lab environment. Could you help us investigate why?

ZIP 密码：`PRECISE`。

核心矛盾：**同一个样本 (PRECISE.exe)，在受害者机器上能连上 C2，在实验室环境里却拒绝连接**。这是一道典型的“环境绑定 (environment‑bound)”取证题 —— 取证分析的关键不是抓流量，而是搞清楚这个二进制到底“认”什么。

附件解包后得到两样东西：

| 文件 | 内容 |
|------|------|
| `PRECISE.exe` (5.9 MB) | 攻击者投放的恶意软件 / 加载器 |
| `victim.zip` (57 MB) | 受害者机器的 KAPE 取证镜像（目录根 `All/`） |

## 1. 取证镜像 (victim.zip) 概览

`victim.zip` 是一份 KAPE (`kape.exe`) 收集结果，收集目标目录为 `C:\Users\driver\Desktop\All`。LNK 侧写证实了这一点：

- `Recent\kape.lnk` → 指向 `C:\Users\driver\Downloads\kape.zip`
- `Recent\New Python Script.lnk` → `C:\Users\driver\Desktop\New Python Script.py`
- `Recent\2026-07-19T13_45_38_1628062_ConsoleLog.lnk` → `...\Desktop\2026-07-19T13_45_38_1628062_ConsoleLog.txt`
- `Recent\2026-07-19T13_45_38_1628062_CopyLog.csv.lnk` → `...\Desktop\2026-07-19T13_45_38_1628062_CopyLog.csv`

KAPE 镜像里没有 prefetch、没有 Amcache、没有 hosts 文件，主要可用的是：

- 注册表 hive：`SYSTEM` / `SOFTWARE` / `SAM` / `SECURITY` / `NTUSER.DAT`(driver) / `UsrClass.dat`
- 事件日志 `winevt\logs\*.evtx`（System / Security / Defender / PowerShell / NetworkProfile / Firewall …）
- 若干 ETL：`NetCore.etl`、`LwtNetLog.etl`、`Wifi.etl`

可用 `regipy` 解析 hive，`python-evtx` 解析 evtx。

## 2. 受害者环境取证 (关键)

> “在受害者机器上能连、在实验室连不上” —— 答案一定藏在受害者环境的某个 **可复现的指纹** 里。先把它全挖出来。

### 2.1 网络（SYSTEM hive）

`\ControlSet001\Services\Tcpip\Parameters\Interfaces\{9254eff0-c127-427d-a370-a6875fb45979}`：

```
EnableDHCP    = 0                      ← 静态配置
IPAddress     = 192.168.2.8
SubnetMask    = 255.255.254.0
DefaultGateway= 192.168.2.1
NameServer    = 1.1.1.1,1.0.0.1        ← 手动设成 Cloudflare DNS
```

全局 `\Services\Tcpip\Parameters`：`NV Hostname` / `Hostname` = `DESKTOP-4MJ3RFH`。
没有代理（HKLM/HKCU `Internet Settings\ProxyEnable=0`，`WinHttpSettings` 为默认），没有自定义防火墙规则放行 PRECISE.exe。

### 2.2 机器指纹（SOFTWARE / SYSTEM hive）

```
MachineGuid  = a4b41510-b2d8-4595-b9de-16fc484296c9   (HKLM\SOFTWARE\Microsoft\Cryptography)
ComputerName = DESKTOP-4MJ3RFH
ProductName  = Windows 10 Home (build 26200)
RegisteredOwner = driver
用户 SID    = S-1-5-21-3167932367-1451864212-1036086394-1001
```

### 2.3 网卡 MAC（SYSTEM hive，`Class\{4d36e972-…}\0000`）

```
DriverDesc      = Realtek RTL8139C+ Fast Ethernet NIC   ← QEMU 默认网卡 → 虚拟机
CurrentAddress  = bc 24 11 41 91 3e                      ← MAC
RootDevice      = {9254EFF0-C127-427D-A370-A6875FB45979}
```

`DosDevices\C:` 卷签名 = `DMIO:ID:` + `78b6c4ecff044347b579052d6a150e2a`。

### 2.4 UserAssist

`NTUSER.DAT` 的 UserAssist（ROT13 解码后）只有 `msedge`、`Explorer`、`kape.exe`/`gkape.exe` —— **PRECISE.exe 并不是被受害者双击运行的**，说明它要么由攻击者远程投放/拉起，要么是个“静默加载器”。这把我们引向样本本身。

## 3. 恶意软件分析：PRECISE.exe

### 3.1 UPX 脱壳

```bash
cp PRECISE.exe PRECISE_unpacked.exe
upx -d PRECISE_unpacked.exe
```

节区：脱壳后出现正常 `.text/.rdata/.data/.pdata/...`。`.data` 的 `VirtualSize≈0x48e1e8` 且熵偏高（含配置）。
导入表极简（`LoadLibraryA / GetProcAddress / VirtualProtect / ExitProcess` 等 KERNEL32），典型的“运行时再解析”风格。

### 3.2 一个 garble 混淆的 Go 加载器

字符串里满地是这种被混淆的符号：`B3Ylb5lDHYl8/chacha8.go`、`internal/syscall/windows.D1b64BCI`、`reflect.MDDd4Ca.Lookup`、`CV2eYM1O5`、`JM0yKeo`、`P8vZD2SXvb` —— 这是 [garble](https://github.com/burrowers/garble) 对 Go 符号做的混淆。Go buildinfo / 模块路径已被剥离，所以**不要**指望从字符串里直接读到 C2 域名或 IP。

### 3.3 找到内嵌的加密配置 (`.data` 段)

关键在于：C2 地址 / 真正的 beacon 并不在明文字符串里，而是被一个 **CBOR 配置** 存进 `.data`。在样本里搜索 CBOR 文本键即可定位：

```python
import re
data = open('PRECISE_unpacked.exe','rb').read()
for k in [b'\x63alg', b'\x64salt', b'\x65nonce', b'\x69encrypted', b'\x6cargon_params']:
    print(k, [hex(m.start()) for m in re.finditer(re.escape(k), data)])
```

这些键**只各出现一次**，且聚集在 `0x50aa80` 附近 —— 那就是配置项。从 `0x50aa80` 用 CBOR 解析：

```python
import cbor2
data = open('PRECISE_unpacked.exe','rb').read()
cfg = cbor2.loads(data[0x50aa80:])
print(cfg)
```

得到：

```
{
  'alg'          : 'aesgcm',                                  # AES-256-GCM
  'salt'         : 16 字节  = 44ac0a197977fd319798a3f8bc1360ad
  'nonce'        : 12 字节  = 531393caa772690a07ebccbe          # AES-GCM 标准 nonce
  'encrypted'    : ~4.33 MB 密文+16字节 GCM tag
  'compressed'   : True                                      # 明文是 gzip
  'argon_params' : {'time':1, 'memory':65536, 'threads':4}     # Argon2id KDF
  'payload_type' : 'exe'                                      # 解密解压后是一个 EXE
}
```

含义非常清楚：**PRECISE.exe 是个“加载器/投放器”**，它体内塞着一个被 *Argon2id 派生密钥 + AES‑256‑GCM* 保护、gzip 压缩的子 EXE（真正的 beacon / C2 客户端）。运行时流程是：

```
passphrase(运行时获取)
   │  Argon2id(salt=cfg.salt, time=1, mem=65536KiB, threads=4) → 32B key
   ▼
AES-256-GCM(key, nonce=cfg.nonce).Open(cfg.encrypted) → gzip 明文
   │  gunzip
   ▼
子 EXE (payload_type='exe')  ──▶ 连上还活着的 C2  ──▶  返回 flag
```

注意配置里**没有 `key`/`password` 字段** —— 也就是说 Argon2 的 passphrase **不在样本里**，只能运行时从环境获取。这正对应了题目那句“在受害者机器上能连、在实验室连不上”。

## 4. “为什么只在受害者机器上能连” —— 结论

加载器在运行时用 **受害者机器特有的环境值** 当 Argon2id 的 passphrase 来派生 AES‑GCM 密钥：

- 在受害者机器上：环境指纹 = 正确值 → 派生出正确 key → AES‑GCM 认证标签 (tag) 校验通过 → 子 EXE 解密解压成功 → beacon 启动 → 连上 C2 → 拿到 flag。
- 在实验室机器上：`MachineGuid` / `ComputerName` / `MAC` 等指纹与受害者不同 → 派生出错误 key → **AES‑GCM `Open` 抛 `cipher: message authentication failed`** → 子 EXE 无法解出来 → 没有 beacon → “拒绝连接”。

所以题目的 flag 字面意思 `… you were precisel2 congratz` 就是在夸你“把受害者的精确指纹定位到了”。

## 5. 拿到 flag 的两条路径

### 路径 A（动态，推荐）：复刻受害者环境后运行加载器

因为 key 是环境绑定，最稳的做法是把受害者环境“原样复刻”到一台虚机里再跑：

1. 建一台 QEMU/Win10 虚机（加载器认 RTL8139，正好）。
2. 按第 2 节把指纹设成与受害者一致：
   - 计算机名 `DESKTOP-4MJ3RFH`
   - 网卡 MAC = `bc:24:11:41:91:3e`
   - 静态 IP `192.168.2.8/23`，网关 `192.168.2.1`，DNS `1.1.1.1,1.0.0.1`
   - 把 `HKLM\SOFTWARE\Microsoft\Cryptography\MachineGuid` 改成 `a4b41510-b2d8-4595-b9de-16fc484296c9`
3. 运行 `PRECISE.exe`：它会派生出正确 key，解出子 EXE，子 EXE 连上“还活着”的 C2。
4. 与 C2 交互（或直接抓子 EXE 的出站流量）即可拿到：`L3AK{***REDACTED***}`。

> 小提示：复刻时把所有指纹一起对齐（MachineGuid、ComputerName、MAC 都改）。加载器到底取哪一项是“precise”点，可以用 `procmon`/API 监控它在解密前读了哪些注册表键或调了哪个 `Get*` API 来确认 —— 监控到它读 `…\Cryptography\MachineGuid` 或 `GetComputerNameW`/`GetAdaptersInfo`，就知道 passphrase 的来源。

### 路径 B（静态 / 离线）：逆向 KDF 后本地解密

不想动态跑也可以纯静态还原子 EXE，再用它自己连 C2 或直接从子 EXE 里抽 flag：

1. 用 `upx -d` 脱壳，用 IDA/Ghidra + Go 插件（garble 只混淆符号名，不影响控制流）定位调用链：
   `argon2.IDKey(pass, salt, 1, 65536, 4, 32)` → `aes.NewCipher` → `cipher.NewGCM` → `gcm.Open(nil, nonce, encrypted, aad)` → `gzip` 解压。
2. 确认 passphrase 来源与 AAD（多数情况 AAD 为 `nil`）。若加载器读取受害者 `MachineGuid` / `ComputerName` / `MAC`，把它（或其 `sha256`/`uuid bytes` 等）按代码里的变换喂给 Argon2id。
3. 离线解密骨架（salt/nonce/params 来自第 3.3 节配置）：

```python
from argon2.low_level import hash_secret_raw, Type
from cryptography.hazmat.primitives.ciphers.aead import AESGCM
import gzip

salt   = bytes.fromhex('44ac0a197977fd319798a3f8bc1360ad')
nonce  = bytes.fromhex('531393caa772690a07ebccbe')
enc    = open('encrypted.bin','rb').read()          # 第3.3节 dump 出的 ~4.33MB
passph = <受害者环境值，按代码里的变换>             # 见第2节指纹

key  = hash_secret_raw(passph, salt, 1, 65536, 4, 32, type=Type.ID)  # Argon2id
pt   = AESGCM(key).decrypt(nonce, enc, None)                         # tag 校验通过才算对
payload = gzip.decompress(pt)                                         # payload_type='exe'
open('payload.exe','wb').write(payload)
```

4. 解出来的 `payload.exe` 才是真正的 beacon。分析它得到 C2 地址（域名/IP+端口），或直接在复刻环境里让它连 C2；C2 校验通过后回吐 flag。

## 6. 复盘要点

- 看到名字里带 `argon_params / aesgcm / salt / nonce / encrypted / payload_type=exe` 的 CBOR 配置，要立刻反应过来这是 **“内嵌加密子 EXE + Argon2id 派生密钥”** 的加载器。
- 配置里没有 `key`/`password` 字段 = passphrase 来自运行时环境 = 天然的“环境绑定 / 反沙箱”机制，这正是“实验室连不上”的根因。
- 解题不是抓流量、也不是爆破 C2，而是 **取证还原受害者指纹 → 复刻环境跑加载器（或逆向 KDF 本地解密）→ 让 beacon 连上 C2 拿 flag**。
- 取证侧提供“对的那台机器”：MachineGuid `a4b41510-...`、ComputerName `DESKTOP-4MJ3RFH`、MAC `bc:24:11:41:91:3e`、静态 IP `192.168.2.8`、Cloudflare DNS `1.1.1.1,1.0.0.1`。

## 7. Flag

`L3AK{***REDACTED***}`

> 获取方式：复刻受害者环境运行 `PRECISE.exe`，或本地用 Argon2id+AES‑256‑GCM 解密内嵌 payload 并让其连上 C2，C2 回吐该 flag。