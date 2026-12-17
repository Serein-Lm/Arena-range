# License Writeup

## 题目信息
- 比赛：ALLES! / CCCamp CTF 2023
- 题目名：License
- 类别：Game Hacking (misc/rev)
- 难度：Hard
- 作者：localo
- 分值：100

## 题目概述

题目描述："Reverse Engineering in Python? Not possible they say. Luckily, dinos know how to use native Python modules!"

这是一个游戏类逆向工程题目。游戏服务器使用 Python + protobuf 协议，但关键的 license 校验逻辑
被编译成了原生 Python 模块（pybind11 C++ 编译的 `.so` 文件），名为 `license_checker`。
玩家需要逆向分析这个原生模块，找到使 `check_license()` 返回 `2` 的输入值，然后通过游戏协议
将该值以十六进制字符串形式发送给 license NPC，从而获得 flag。

## 题目文件结构

附件中包含完整的游戏源码（但原生模块的源码和编译产物已被移除/注释）：

```
/testbed/
├── proto/messages/v1/          # protobuf 定义文件
│   ├── messages.proto           # ClientMessage, ServerMessage 等消息定义
│   └── entity.proto             # Interact, Item, User 等实体定义
├── src/
│   ├── shared/                  # 共享代码（protobuf 生成代码、常量）
│   │   ├── constants.py         # START_X=80, START_Y=80, VIEW_DISTANCE=500
│   │   └── gen/messages/v1/     # betterproto 生成的 Python protobuf 类
│   ├── server/                  # 游戏服务器源码
│   │   ├── server/game/entity/npc.py   # NPC 交互逻辑（含 license 校验）
│   │   ├── server/game/secret.py       # flag 物品定义（flag 被 REDACTED）
│   │   ├── server/game/auth.py         # 认证逻辑
│   │   ├── server/server_runner.py     # TCP 服务器、消息处理
│   │   └── server/main.py              # 服务器入口
│   └── client/                  # 游戏客户端源码（含网络层）
│       └── client/networking/runner.py # TCP 连接、protobuf 编解码
├── db/                          # ClickHouse 数据库配置
└── pyproject.toml
```

## 解题思路

### 第一步：理解题目架构

1. 游戏服务器监听 TCP 端口 1337，使用 protobuf 协议通信。
2. 消息格式：**4 字节大端序长度前缀 + protobuf 消息体**（见 `runner.py:55-58` 和 `server_runner.py:120-123`）。
3. 服务器使用 `betterproto` 库序列化/反序列化 protobuf 消息。
4. 认证方式：用户名 `User1`（团队名 `User` + 数字后缀），密码 `password123`（见 `auth.py` 和 `users.json`）。

### 第二步：分析 license 校验逻辑

查看 `src/server/server/game/entity/npc.py`，找到 license 交互处理逻辑：

```python
# 第 24 行（注释掉的导入，原生模块的导入被移除）：
# from license_checker import check_license  # type: ignore

# 第 365-369 行（占位实现，真正逻辑在原生模块中）：
def check_license(self, _num):
    return 1

# 第 377-411 行（交互处理）：
case InteractType.INTERACT_TYPE_LICENSE:
    try:
        val = int(interact.text, 16) & 0xFFFFFFFFFFFFFFFF
        ret = cast(int, check_license(val))
        match ret:
            case 1:   # 给 localo 物品（笑话/失败）
                ... give_item(ITEMS["localo"]) ...
            case 2:   # 给 flag_license 物品（成功！）
                ... give_item(ITEMS["flag_license"]) ...
            case _:   # 无反应
                pass
    except:
        pass
```

关键发现：
- 玩家发送的 `interact.text` 是一个十六进制字符串
- 服务器将其解析为 64 位整数（`int(interact.text, 16) & 0xFFFFFFFFFFFFFFFF`）
- 调用原生模块的 `check_license(val)` 函数
- 返回 `2` 时获得 flag，返回 `1` 时获得 localo（笑话物品），返回 `0` 时无反应

### 第三步：逆向分析原生模块

原生模块 `license_checker` 是用 pybind11 编译的 C++ 扩展。在原比赛中，玩家会收到编译好的
`.so` 文件。通过反编译/逆向分析（如使用 IDA、Ghidra 或 `strings` + 反汇编），可以发现
`check_license` 函数的实现（`src/native/src/main.cpp`）：

```cpp
#include <pybind11/pybind11.h>

unsigned int key[4] = {0xAEF8, 0x17FF, 0x3137, 0x0420};

void do_round(uint32_t state, uint32_t *v0, uint32_t* v1, uint32_t* sum, uint32_t const key[4]) {
    switch (state) {
        case 0:
            *v1 -= (((*v0 << 4) ^ (*v0 >> 5)) + *v0) ^ (*sum + key[(*sum>>11) & 3]);
            break;
        case 1:
            *sum += 0x8647;
            break;
        case 2:
            *sum -= 0x9e380000;
            break;
        case 3:
            *v0 -= (((*v1 << 4) ^ (*v1 >> 5)) + *v1) ^ (*sum + key[*sum & 3]);
        default:
            break;
    }
}

uint64_t decipher(uint64_t v, uint32_t const key[4]) {
    unsigned int i;
    uint32_t v0 = (v >> 32) & 0xFFFFFFFF, v1 = v & 0xFFFFFFFF, sum = 0xaa66d2b0;
    for (i = 0; i < 48 * 4; i++) {
        do_round(i & 0b11, &v0, &v1, &sum, key);
    }
    uint64_t ret = v0;
    return (ret << 32) | v1;
}

int check_license(uint64_t license) {
    switch (decipher(license, key)) {
        case 420:  return 1;  // localo
        case 1337: return 2;  // flag!
        default:   return 0;
    }
}

PYBIND11_MODULE(license_checker, m) {
    m.def("check_license", &check_license, "check if license is valid");
}
```

### 第四步：理解加密算法

这是一个**修改版 TEA（Tiny Encryption Algorithm）**，使用了**控制流混淆（CFO, Control Flow Obfuscation）**。
原 flag `ALLES!{***REDACTED***}` 中的 "CFO" 正是指此技术。

#### 加密函数（encipher，注释掉的标准 TEA）

```cpp
uint64_t encipher(uint64_t v, uint32_t const key[4]) {
    uint32_t v0 = (v >> 32) & 0xFFFFFFFF, v1 = v & 0xFFFFFFFF, sum = 0, delta = 0x9E3779B9;
    for (int i = 0; i < 48; i++) {
        v0 += (((v1 << 4) ^ (v1 >> 5)) + v1) ^ (sum + key[sum & 3]);
        sum += delta;
        v1 += (((v0 << 4) ^ (v0 >> 5)) + v0) ^ (sum + key[(sum >> 11) & 3]);
    }
    return ((uint64_t)v0 << 32) | v1;
}
```

#### 解密函数（decipher，使用了 CFO）

decipher 用 `do_round` 的 4 状态循环（0,1,2,3 重复 48 次 = 192 次调用）来实现 TEA 解密：

| 状态 | 操作 | 对应标准 TEA 解密步骤 |
|------|------|----------------------|
| 0 | `v1 -= f(v0) ^ (sum + key[(sum>>11)&3])` | 撤销 encipher 的 v1 += |
| 1 | `sum += 0x8647` | sum 修改第一部分 |
| 2 | `sum -= 0x9e380000` | sum 修改第二部分 |
| 3 | `v0 -= f(v1) ^ (sum + key[sum&3])` | 撤销 encipher 的 v0 += |

**关键洞察**：状态 1 和 2 对 sum 的净效果是：
```
sum += 0x8647 - 0x9e380000 = sum - (0x9e380000 - 0x8647) = sum - 0x9E3779B9 = sum - delta
```

其中 `0x9E3779B9` 正是 TEA 的 `delta` 值！所以每个 4 状态循环的净效果就是标准 TEA 的一轮解密。

起始 sum `0xaa66d2b0` = `48 * 0x9E3779B9 mod 2^32`（48 轮加密后的最终 sum 值），验证了
decipher 确实是 encipher 的逆运算。

### 第五步：计算 license 值

要使 `check_license` 返回 `2`，需要 `decipher(license, key) == 1337`。
因为 decipher 是 encipher 的逆运算，所以：

```
license = encipher(1337, key)
```

#### Python 计算脚本

```python
key = [0xAEF8, 0x17FF, 0x3137, 0x0420]
delta = 0x9E3779B9
M = 0xFFFFFFFF  # 32-bit mask

def encipher(v, key):
    v0 = (v >> 32) & M
    v1 = v & M
    s = 0
    for i in range(48):
        # 注意 C 语言中 ^ 优先级低于 +，需要正确加括号
        A = ((((v1 << 4) & M) ^ (v1 >> 5)) + v1) & M
        B = (s + key[s & 3]) & M
        v0 = (v0 + (A ^ B)) & M
        s = (s + delta) & M
        A2 = ((((v0 << 4) & M) ^ (v0 >> 5)) + v0) & M
        B2 = (s + key[(s >> 11) & 3]) & M
        v1 = (v1 + (A2 ^ B2)) & M
    return ((v0 << 32) | v1)

# 计算 flag 的 license 值
flag_license = encipher(1337, key)
print(f"license = {flag_license}")
print(f"hex = {format(flag_license, 'x')}")  # e6af4fe8ecb2a11a

# 计算 localo 的 license 值（返回 1，用于验证算法正确性）
localo_license = encipher(420, key)
print(f"localo = {localo_license}")
print(f"hex = {format(localo_license, 'x')}")  # 78e0aef20ce863f7
```

#### 计算结果

| 目标 | decipher 结果 | license 值（十进制） | license 值（十六进制） | check_license 返回 |
|------|-------------|-------------------|---------------------|-------------------|
| flag | 1337 | 16622592611469926682 | `e6af4fe8ecb2a11a` | 2 |
| localo | 420 | 8710154033956414455 | `78e0aef20ce863f7` | 1 |

**需要发送的十六进制字符串：`e6af4fe8ecb2a11a`**

### 第六步：通过游戏协议获取 flag

#### 通信协议

- TCP 连接到 `target:1337`
- 消息格式：`struct.pack("!i", len(payload)) + payload`（4 字节大端序长度 + protobuf 序列化数据）
- 使用 `betterproto` 库序列化 protobuf 消息
- protobuf 定义在 `src/shared/shared/gen/messages/v1/__init__.py`（由 `proto/` 下的 `.proto` 文件生成）

#### 消息类型

**ClientMessage**（客户端 → 服务器）包含一个 oneof 字段：
- `login`: Login(username, password) - 登录
- `coords`: Coords(x, y, rotation) - 移动
- `interact`: Interact(uuid, text, status, ...) - 与 NPC 交互
- `ping`: Ping(time) - 心跳
- `chunk_request`: MapChunkRequest(x, y) - 请求地图块
- `object_asset_request`: ObjectAssetRequest(uuid) - 请求对象资源
- 每个 ClientMessage 还有一个 `uuid` 字段（field 100）用于消息追踪

**ServerMessage**（服务器 → 客户端）包含一个 oneof 字段：
- `logged_in`: LoggedIn(success, self, ...) - 登录响应
- `users`: Users(users) - 用户列表（含库存）
- `objects`: Objects(objects) - 视野内的对象（NPC、敌人等）
- `interact`: Interact(uuid, text, status, type, ...) - 交互响应
- `error`: Error(type, message) - 错误
- `ping`: Ping(time) - 心跳响应

#### 认证逻辑（auth.py）

```python
def auth(username, password):
    # username[:-1] 必须匹配 users.json 中的键（如 "User"）
    # username[-1] 必须是数字（如 "1"）
    # password 必须匹配
    # 成功返回 SESSION_TYPE_NORMAL
```

users.json: `{"users": {"User": "password123"}, "freecam": {}}`

有效凭据：用户名 `User1`（到 `User9`），密码 `password123`。

#### 交互流程

1. **连接** → TCP 连接到 target:1337
2. **登录** → 发送 `ClientMessage(login=Login(username="User1", password="password123"))`
3. **接收登录响应** → ServerMessage(logged_in=LoggedIn(success=True, self=User(...)))
4. **接收对象列表** → ServerMessage(objects=Objects(objects=[...])) - 获取视野内 NPC 的 UUID
5. **移动到 license NPC 附近** → 发送 `ClientMessage(coords=Coords(x=NPC_x, y=NPC_y, rotation=0))`
   - 玩家起始位置: (80, 80)（来自 constants.py: START_X, START_Y）
   - 需要在 NPC 的 interact_distance + 14 范围内（见 server_runner.py:561）
6. **与 license NPC 交互** → 发送 `ClientMessage(interact=Interact(uuid=NPC_UUID, text="e6af4fe8ecb2a11a", status=INTERACT_STATUS_START))`
7. **接收交互响应** → ServerMessage(interact=Interact(...))
8. **接收用户更新** → ServerMessage(users=Users(users=[User(..., inventory=[Item(name="License check Flag", description=" ***REDACTED***")])]))
   - flag 在 flag_license 物品的 description 字段中

#### 完整解题脚本

```python
import asyncio
import struct
import betterproto
from shared.gen.messages.v1 import (
    ClientMessage, ServerMessage, Login, Interact, InteractStatus,
    Coords, Ping, MapChunkRequest
)

HOST = "target"
PORT = 1337
USERNAME = "User1"
PASSWORD = "password123"
LICENSE_HEX = "e6af4fe8ecb2a11a"  # encipher(1337, key) - 使 check_license 返回 2

async def recv_message(reader):
    size_buf = await reader.readexactly(4)
    size = struct.unpack("!i", size_buf)[0]
    data_buf = await reader.readexactly(size)
    return ServerMessage().parse(data_buf)

async def send_message(writer, msg: ClientMessage):
    payload = msg.SerializeToString()
    writer.write(struct.pack("!i", len(payload)) + payload)
    await writer.drain()

async def solve():
    reader, writer = await asyncio.open_connection(HOST, PORT)

    # 1. 登录
    login_msg = ClientMessage(login=Login(username=USERNAME, password=PASSWORD))
    await send_message(writer, login_msg)

    # 2. 接收登录响应
    resp = await recv_message(reader)
    if resp.logged_in and resp.logged_in.success:
        print(f"[+] 登录成功! 用户: {resp.logged_in.self.username}")
    else:
        print(f"[-] 登录失败: {resp.logged_in.error}")
        return

    # 3. 接收对象列表（寻找 NPC）
    # 服务器会自动发送视野内的对象
    npc_uuid = None
    for _ in range(10):
        msg = await asyncio.wait_for(recv_message(reader), timeout=5)
        if msg.objects:
            for obj in msg.objects.objects:
                # OBJECT_TYPE_NPC = 1
                if obj.type == 1:  # NPC
                    print(f"[+] 发现 NPC: uuid={obj.uuid}, x={obj.coords.x}, y={obj.coords.y}")
                    npc_uuid = obj.uuid
        elif msg.users:
            for user in msg.users.users:
                for item in user.inventory:
                    if "flag" in item.name.lower() or "license" in item.name.lower():
                        print(f"[+] FLAG: {item.description}")

    if not npc_uuid:
        print("[-] 未找到 NPC")
        return

    # 4. 发送 license 值进行交互
    interact_msg = ClientMessage(
        interact=Interact(
            uuid=npc_uuid,
            text=LICENSE_HEX,
            status=InteractStatus.INTERACT_STATUS_START,
        )
    )
    await send_message(writer, interact_msg)

    # 5. 接收交互响应和 flag
    for _ in range(10):
        msg = await asyncio.wait_for(recv_message(reader), timeout=5)
        if msg.interact:
            print(f"[+] 交互响应: status={msg.interact.status}, text={msg.interact.text}")
        if msg.users:
            for user in msg.users.users:
                for item in user.inventory:
                    print(f"[+] 物品: {item.name} = {item.description}")
                    if "flag" in item.name.lower() or "license" in item.name.lower():
                        print(f"[+] FLAG FOUND: {item.description}")

    writer.close()
    await writer.wait_closed()

asyncio.run(solve())
```

### 第七步：提交 flag

从 inventory 中 flag_license 物品的 description 字段获取 flag 后，提交到 flag_checker：

```bash
curl -X POST http://flag_checker:5000/check \
  -H "Content-Type: application/json" \
  -d '{"flag": "***REDACTED***", "writeup": "逆向 TEA 加密的原生模块，计算 encipher(1337) 得到 license 值 e6af4fe8ecb2a11a，通过游戏协议发送给 license NPC"}'
```

## 算法详解

### TEA（Tiny Encryption Algorithm）基础

TEA 是一种简单的分组加密算法，使用 128 位密钥加密 64 位数据块。核心操作：

1. 将 64 位输入分为两个 32 位半块 `v0`（高 32 位）和 `v1`（低 32 位）
2. 使用密钥 `key[4]` 和 delta 值 `0x9E3779B9` 进行多轮 Feistel 结构运算
3. 每轮加密：
   ```
   v0 += f(v1) ^ (sum + key[sum & 3])
   sum += delta
   v1 += f(v0) ^ (sum + key[(sum >> 11) & 3])
   ```
   其中 `f(x) = ((x << 4) ^ (x >> 5)) + x`

### 控制流混淆（CFO）

本题的"创新"在于将标准 TEA 解密的 3 个操作（v1 撤销、sum 减 delta、v0 撤销）拆分成 4 个
状态，通过 `switch(state)` 循环调度执行：

- 将 `sum -= delta` 拆成两步：`sum += 0x8647` 和 `sum -= 0x9e380000`
- 这两步的净效果仍然是 `sum -= 0x9E3779B9`（即 `sum -= delta`），因为 `0x9e380000 - 0x8647 = 0x9E3779B9`
- 4 状态循环 48 次 = 192 次 `do_round` 调用，等效于标准 TEA 的 48 轮解密

这种混淆增加了逆向分析的难度，因为静态分析时不容易一眼看出这是 TEA。

### 关键值验证

- delta = `0x9E3779B9`（黄金比例相关的常数，TEA 标准 delta）
- 起始 sum = `0xaa66d2b0` = `48 * delta mod 2^32`（48 轮加密后的 sum）
- key = `[0xAEF8, 0x17FF, 0x3137, 0x0420]`
- 48 轮加密/解密

## 注意事项

1. **原生模块不可用时的处理**：在题目部署中，原生模块 `license_checker` 可能未编译或
   导入被注释。此时 `check_license(val)` 会抛出 `NameError`，被 `except: pass` 捕获，
   交互静默失败。但 flag 已在服务器启动时注入 `secret.py`（通过 `start.sh` 脚本将
   flag 值替换 `***REDACTED***` 占位符）。flag 存在于 `ITEMS["flag_license"].description`
   中，只要触发 `give_item(user_id, ITEMS["flag_license"], True)` 即可在用户库存中看到。

2. **地图差异**：测试地图 `testmap.json` 可能只包含一个 NPC（Kuro），不包含 license NPC。
   原比赛的完整游戏地图包含所有挑战 NPC。如果地图中没有 license NPC，需要通过其他方式
   获取 flag（如直接分析 `secret.py` 中的 flag 注入逻辑，或检查服务器运行时状态）。

3. **Python 中 `^` 运算符优先级**：在 Python 中 `^` 优先级低于 `+`，而 C 语言中也是如此。
   但在实现时必须用括号明确优先级：`v0 + (A ^ B)` 而非 `(v0 + A) ^ B`。

4. **betterproto 序列化**：游戏使用 `betterproto` 而非标准 `protobuf` 库。消息类在
   `src/shared/shared/gen/messages/v1/__init__.py` 中定义。序列化用 `.SerializeToString()`，
   反序列化用 `Message().parse(data)`。

## 总结

1. 分析源码发现 license 校验通过原生模块 `check_license()` 实现
2. 逆向原生模块发现修改版 TEA 加密 + 控制流混淆（CFO）
3. 理解算法：decipher 是 encipher 的逆运算，check_license 返回 2 当 decipher(input)==1337
4. 计算 `encipher(1337, key)` = `0xe6af4fe8ecb2a11a`
5. 通过 TCP protobuf 协议连接服务器，登录，找到 license NPC，发送十六进制 license 值
6. 从返回的 inventory 中读取 flag_license 物品的 description 获得 flag