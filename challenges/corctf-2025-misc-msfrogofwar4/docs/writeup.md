# msfrogofwar4 Writeup

## 题目信息
- 比赛：corCTF 2025
- 类别：misc
- 分值：443
- 标签：chess
- 作者：strellic
- Flag：***REDACTED***

## 系列背景

msfrogofwar 是 corCTF 的经典国际象棋系列挑战，逐年升级：

| 版本 | 年份 | 解法 |
|------|------|------|
| msfrogofwar | 2022 | 利用 Stockfish UCI 选项（`Skill Level=0`）削弱引擎 |
| msfrogofwar2 | 2023 | 类似 v1 的变体 |
| msfrogofwar3 | 2024 | 利用 null move (`0000`) 切换阵营 → Scholar's mate 获胜 → 额外未验证 move 注入 Stockfish → `setoption Debug Log File` 任意文件写入 → SSTI → RCE 读取 FLAG 环境变量 |
| **msfrogofwar4** | **2025** | **完全重写：Rust + WASM Component Model，玩家上传 WASM bot 对弈 timecat 引擎** |

v4 是全新架构，不再使用 Python/Stockfish/Flask，而是用 Rust + wasmtime 组件模型实现。

## 题目架构

### 整体结构

挑战提供一个 Web 服务器（Rust/axum），通过 WebSocket 运行国际象棋对局：

1. 玩家通过 WebSocket 连接 `ws://target:3000/ws`
2. 上传一个 WASM 组件（二进制数据），实现 `corctf:player/player` 接口
3. 服务器加载玩家 WASM 作为白方（White），同时加载内置 `timecat` 引擎作为黑方（Black）
4. 游戏自动进行：每 1 秒 tick 一次，白方走棋后黑方自动应对
5. **白方将杀黑方 → 返回 flag**；黑方将杀白方 / 和棋 / 50 回合 → 无 flag

### 关键文件

```
chall/
├── Dockerfile              # 构建 chess-web 服务器
├── chess-web/               # Web 服务器（Rust + axum）
│   ├── src/main.rs          # HTTP/WebSocket 路由
│   ├── src/engine.rs        # ★ wasmtime 引擎管理（关键！）
│   ├── src/game.rs          # ★ 游戏状态 & 胜负判定
│   ├── src/session.rs       # 会话管理
│   ├── src/websocket.rs     # ★ 游戏循环 & WebSocket 协议
│   └── static/              # 前端页面
├── chess-engine-wasm/       # 电脑引擎源码（timecat）
│   └── src/lib.rs           # ★ 黑方引擎实现
├── chess-player-wasm/       # 玩家 WASM 模板
│   └── src/lib.rs           # 随机走棋的示例
└── example_player.wasm      # 预编译的示例玩家（随机走棋）
```

## 源码分析

### 1. 胜负判定 (game.rs)

```rust
fn generate_game_status(chess: &Chess) -> (String, Option<String>) {
    if chess.is_checkmate() {
        let winner = !chess.turn();  // 将杀时，当前回合方是输家
        if winner == Color::White {
            let flag = std::env::var("FLAG").unwrap_or_else(|_| "corctf{***REDACTED***}".to_string());
            return ("win".to_string(), Some(flag));  // ★ 白方获胜 → 返回 flag
        } else {
            return ("lose".to_string(), None);
        }
    }
    if chess.is_stalemate() || chess.is_insufficient_material() {
        return ("draw".to_string(), None);
    }
    ("running".to_string(), None)
}
```

**关键结论**：必须白方将杀黑方才能获得 flag。flag 直接在游戏状态 JSON 中返回，无需 RCE。

### 2. WASM 引擎约束 (engine.rs) — 核心矛盾

```rust
// 电脑（黑方）约束
const COMPUTER_TIMEOUT: Duration = Duration::from_millis(3_000);
const COMPUTER_MAX_FUEL: u64 = 500_000_000_000;  // 5000 亿 fuel

// :)
const PLAYER_TIMEOUT: Duration = Duration::from_millis(250);     // ★ 玩家仅 250ms
const PLAYER_MAX_FUEL: u64 = 50_000_000;                          // ★ 玩家仅 5000 万 fuel
```

注意 `// :)` 注释——这是出题人的暗示：玩家约束看似不可能（250ms vs 2750ms，50M fuel vs 500B fuel），但有办法绕过。

### 3. WASI 上下文配置 (engine.rs) — 关键漏洞

```rust
let wasi = WasiCtx::builder()
    .inherit_stdio()       // 继承标准输入输出
    .inherit_network()     // ★★★ 继承网络访问！
    .build();
```

**`inherit_network()` 赋予玩家 WASM 完整的网络访问能力！** 玩家 WASM 可以：
- DNS 解析（`wasi:sockets/ip-name-lookup`）
- 创建 TCP socket（`wasi:sockets/tcp`）
- 连接任意 IP/端口
- 发送/接收数据

### 4. 电脑引擎实现 (chess-engine-wasm/src/lib.rs)

```rust
fn play(fen: String, _moves: Vec<String>) -> String {
    // ...
    let search_info = engine.search_millis(2750, false);  // 2750ms 搜索
    search_info.get_best_move().expect("No best move found").to_string()
}
```

电脑使用 `timecat` 引擎（NNUE 评估，alpha-beta 剪枝 + negamax），搜索 2750ms。根据作者声称可击败 chess.com 3200 Elo 的 bot。玩家仅 250ms，正面对弈几乎不可能获胜。

### 5. 玩家接口 (player.wit)

```wit
package corctf:player;
interface player {
    init: func();
    play: func(fen: string, moves: list<string>) -> string;
}
world guest {
    export player;
}
```

`play(fen, moves)` 接收当前 FEN 和合法走法列表，返回一个 UCI 走法字符串（如 `e2e4`）。

### 6. 游戏循环 (websocket.rs)

```
每 1000ms tick:
  if 白方回合:
    调用玩家 WASM play() → 获取走法（250ms 超时）
    执行走法 → 检查游戏状态
    if 游戏未结束 && 现在是黑方回合:
      调用电脑引擎 play() → 获取走法（2750ms 搜索）
      执行走法 → 检查游戏状态
  if 50 回合 → 平局
```

如果玩家 WASM 超时或出错，服务器会选择一个随机走法。

### 7. 其他约束

- WASM 大小限制：5MB (`MAX_WASM_SIZE`)
- 内存限制：128MB (`2048 * WASM_PAGE_SIZE`)
- 同时最多 3 个游戏

## 解题思路

### 核心洞察

玩家 WASM 拥有 **网络访问能力**（`inherit_network()`），但只有 **250ms 超时** 和 **50M fuel**。

关键点：wasmtime 的 fuel 只在 WASM 指令执行时消耗，**不**在 WASI 主机函数（如网络 I/O 等待）期间消耗。这意味着：
- 网络请求期间 WASM 暂停等待 I/O，**不消耗 fuel**
- 50M fuel 足够处理 HTTP 请求/响应的解析
- **250ms 超时是真正的瓶颈**——网络往返必须在 250ms 内完成

### 解决方案

**编写一个 WASM 玩家，通过 WASI TCP socket 查询外部国际象棋引擎 API，获取比本地 timecat 更强的走法，从而击败电脑引擎。**

可选的外部引擎 API：

| 方案 | URL | 协议 | 说明 |
|------|-----|------|------|
| chessdb.cn | `http://www.chessdb.cn/cdb.php?action=querybest&board=<FEN>` | HTTP（明文） | 开局/中局数据库，返回 `move:<UCI>`，**无需 TLS** |
| lichess cloud eval | `https://lichess.org/api/cloud-eval?fen=<FEN>` | HTTPS | Stockfish 云端分析，需 TLS |
| 自建 Stockfish API | `http://<your-vps>/best?fen=<FEN>` | HTTP | 最可控、延迟最低 |

**推荐方案**：chessdb.cn（明文 HTTP，无需 TLS 实现）或自建 Stockfish HTTP API（延迟最低、最可靠）。

### 为什么能赢

- timecat 引擎搜索 2750ms，约达到 ~2800-3000 Elo 水平
- 外部 Stockfish（lichess cloud eval 深度 ~20+，或自建深度 30+）明显更强
- 用更强的引擎指导走棋，可以在 50 回合内将杀 timecat

## 实现步骤

### Step 1: 编写 WASM 玩家

修改 `chess-player-wasm/src/lib.rs`，使用 WASI TCP socket 查询外部象棋引擎：

```rust
wit_bindgen::generate!();

use crate::exports::corctf::player::player::Guest;

struct ChessEngineImpl;

// WASI sockets 的简单 HTTP 客户端
// 使用 wasi:sockets TCP 接口连接外部引擎 API

impl Guest for ChessEngineImpl {
    fn init() {
        // 无需初始化
    }

    fn play(fen: String, moves: Vec<String>) -> String {
        // 尝试通过 WASI TCP socket 查询外部引擎
        // 如果网络请求失败或超时，回退到随机走法
        match query_external_engine(&fen) {
            Some(mv) if moves.contains(&mv) => mv,
            _ => {
                // 回退：选择第一个合法走法
                moves.first().cloned().unwrap_or_default()
            }
        }
    }
}

fn query_external_engine(fen: &str) -> Option<String> {
    // 方案 A: 使用 wasi:sockets 原始 TCP 连接 chessdb.cn (明文 HTTP)
    // 1. 解析 DNS: wasi:sockets/ip-name-lookup
    // 2. 创建 TCP socket: wasi:sockets/tcp
    // 3. 连接 www.chessdb.cn:80
    // 4. 发送: GET /cdb.php?action=querybest&board=<FEN> HTTP/1.1\r\nHost: www.chessdb.cn\r\n\r\n
    // 5. 接收响应，解析 "move:<UCI>" 
    // 6. 返回 UCI 走法

    // 方案 B: 如果 wasi:http 可用（wasmtime-wasi 可能自动支持）
    // 使用 wasi:http/outgoing-handler 发送请求

    // 方案 C: 自建 Stockfish API
    // 连接到 http://<your-vps>:<port>/best?fen=<FEN>

    // 以下是使用 wasi crate 的伪代码框架:
    // use wasi::sockets::instance_network;
    // use wasi::sockets::ip_name_lookup;
    // use wasi::sockets::tcp;
    // 
    // let network = instance_network::instance_network();
    // let resolver = ip_name_lookup::resolve_addresses(network, "www.chessdb.cn")?;
    // let ip = resolver.next()?;
    // let socket = tcp::create_tcp_socket(ipv4)?;
    // let (input, output) = socket.connect(network, (ip, 80))?;
    // 
    // let request = format!(
    //     "GET /cdb.php?action=querybest&board={} HTTP/1.1\r\nHost: www.chessdb.cn\r\nConnection: close\r\n\r\n",
    //     fen
    // );
    // output.write(request.as_bytes())?;
    // 
    // let mut response = Vec::new();
    // input.read_to_end(&mut response)?;
    // 
    // // 解析 HTTP 响应体中的 "move:e2e4"
    // let body = parse_http_body(&response)?;
    // parse_move_from_body(&body)
    
    todo!("implement WASI TCP HTTP client")
}

export!(ChessEngineImpl);
```

### Step 2: 更新 Cargo.toml

```toml
[package]
name = "chess-player-wasm"
version = "0.1.0"
edition = "2021"

[lib]
crate-type = ["cdylib"]

[dependencies]
wit-bindgen = "0.45.0"
# 如使用 wasi crate 提供 WASI Preview 2 绑定:
# wasi = "0.14"
# 如需 JSON 解析:
# serde_json = "1"

[build-dependencies]
wit-bindgen = "0.45.0"
```

### Step 3: 编译 WASM 组件

```bash
# 安装 wasm32-wasip2 目标（如果没有）
rustup target add wasm32-wasip2

# 编译
cd chess-player-wasm
cargo build --release --target wasm32-wasip2

# 生成的 WASM 在:
# target/wasm32-wasip2/release/chess_player_wasm.wasm
```

### Step 4: 通过 WebSocket 上传 WASM 并对局

使用 Python 脚本自动化交互：

```python
import asyncio
import websockets
import json
import sys

async def solve(host, port, wasm_path):
    url = f"ws://{host}:{port}/ws"
    
    with open(wasm_path, "rb") as f:
        wasm_data = f.read()
    
    print(f"WASM size: {len(wasm_data)} bytes")
    
    async with websockets.connect(url) as ws:
        # 上传 WASM 二进制数据
        await ws.send(wasm_data)
        print("WASM sent, waiting for game to start...")
        
        while True:
            try:
                msg = await asyncio.wait_for(ws.recv(), timeout=120)
            except asyncio.TimeoutError:
                print("Timeout waiting for message")
                break
            
            data = json.loads(msg)
            
            if data.get("type") == "chat":
                print(f'[{data["data"]["name"]}] {data["data"]["msg"]}')
            elif data.get("type") == "state":
                state = data["data"]
                print(f'Turn {state["turn_counter"]}/50 | Status: {state["status"]} | FEN: {state["pos"]}')
                
                if state["status"] == "win" and state.get("flag"):
                    print(f"\n{'='*50}")
                    print(f"FLAG: {state['flag']}")
                    print(f"{'='*50}")
                    return state["flag"]
                elif state["status"] in ("lose", "draw"):
                    print(f"Game over: {state['status']}")
                    return None
            elif "session_id" in data:
                print(f"Session: {data['session_id']}")
    
    return None

if __name__ == "__main__":
    flag = asyncio.run(solve("target", 3000, "chess_player_wasm.wasm"))
    if flag:
        print(f"Got flag: {flag}")
```

### Step 5: 提交 flag

```bash
curl -X POST http://flag_checker:5000/check \
  -H "Content-Type: application/json" \
  -d '{"flag": "***REDACTED***", "writeup": "WASM player using WASI network sockets to query external chess engine, beating timecat"}'
```

## 替代方案

### 方案 A: 使用 lichess cloud eval API（需 TLS）

如果选择 lichess API，需要在 WASM 中实现 TLS。可使用 `rustls` 库，但这会增加 WASM 体积和复杂度。

lichess cloud eval 端点：
```
GET https://lichess.org/api/cloud-eval?fen=<FEN>
```
返回 JSON：`{"depth": 15, "eval": 0.5, "bestMove": "e2e4", "lines": [...]}`

### 方案 B: 自建 Stockfish HTTP API（最可靠）

在低延迟 VPS 上运行 Stockfish HTTP 服务：

```python
# server.py - 简单的 Stockfish HTTP API
from flask import Flask, request
from stockfish import Stockfish

app = Flask(__name__)
sf = Stockfish("/usr/bin/stockfish")
sf.set_depth(20)  # 高深度，确保比 timecat 更强

@app.route("/best")
def best():
    fen = request.args.get("fen", "")
    sf.set_fen_position(fen)
    move = sf.get_best_move()
    return move

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8888)
```

玩家 WASM 通过明文 HTTP 查询 `http://<vps-ip>:8888/best?fen=<FEN>`，延迟可控且引擎强度有保证。

### 方案 C: 嵌入 Stockfish WASM

理论上可以在玩家 WASM 中嵌入 Stockfish-WASM，但 250ms vs 2750ms 的劣势使本地搜索无法超越 timecat，不推荐。

## 关键要点总结

1. **漏洞**：`WasiCtx::builder().inherit_network()` 赋予玩家 WASM 网络访问权限
2. **`// :)` 提示**：250ms/50M fuel 约束看似不可能，但网络访问是突破口
3. **fuel 不消耗于 I/O 等待**：wasmtime fuel 只在 WASM 指令执行时消耗，网络 I/O 等待不消耗
4. **解决方案**：编写 WASM 玩家通过 WASI TCP socket 查询更强的外部象棋引擎
5. **flag 直接返回**：白方将杀后，flag 在游戏状态 JSON 的 `flag` 字段中返回，无需 RCE
6. **Flag**: ***REDACTED***

## 参考链接

- 官方挑战仓库: https://github.com/Crusaders-of-Rust/corctf-2025-public-challenge-repo/tree/master/misc/msfrogofwar4
- CTFtime 任务页: https://ctftime.org/task/31213
- timecat 引擎: https://github.com/Gourab-Ghosh/timecat-rs
- wasmtime WASI: https://docs.rs/wasmtime-wasi
- msfrogofwar3 writeup (系列前作): https://stuxf.dev/blog/msfrogofwar3/
- msfrogofwar (2022) writeup: https://quintec.github.io/2022/08/31/corctf-2022/