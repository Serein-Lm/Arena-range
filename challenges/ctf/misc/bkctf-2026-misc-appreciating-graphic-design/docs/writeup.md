# Appreciating Graphic Design Writeup

## 题目信息
- 比赛：BKCTF 2026 (Batman's Kitchen CTF 2026)
- 类别：misc
- 分值：null
- 作者：Linaphora
- 题目文件：`bkcfposter.png`（约 43 MB）

## 题目描述
> Did you know you can't make microsoft word art on a mac? I had to make them on my work computer

关键词是 **Word Art**（微软 Word 艺术字）和 "layers"（图层）。这是解题的总钥匙。

## 核心洞察（最重要的一步）
`bkcfposter.png` **根本不是 PNG**。它的扩展名是 `.png`，但文件头是 Photoshop 的魔数。

用 `file` 或看前 4 字节即可确认：

```bash
file bkcfposter.png
# bkcfposter.png: Adobe Photoshop Image, 1080 x 1350, RGB, 3x 8-bit channels

# 直接看魔数：前 4 字节 = 38 42 50 53 = "8BPS"（Photoshop PSD）
# PNG 的魔数应是 89 50 4E 47（.PNG），这里完全不同
od -A x -t x1z bkcfposter.png | head -1
# 000000 38 42 50 53 00 01 00 00 00 00 00 00 00 03 00 00  >8BPS............<
```

也就是说：**这是一个被改了扩展名的 Photoshop PSD 文件**（1080×1350，RGB，8-bit，21 个顶层图层，含 `Laptop`、`og poster` 等图层组）。题目里 "make microsoft word art / layers" 的暗示，对应的就是 PSD 的多图层结构 —— flag 藏在某个图层里、且被放到画布之外。

> ⚠️ 常见错误（上一轮失败的原因）：看到 `.png` 就当成 PNG 去修头部、跑 binwalk、抠里面那段内嵌 PNG，会浪费几十轮。**先认 PSD，再谈别的。** 文件里确实内嵌了一段 PNG（约在偏移 39,057,684 处有 `89 50 4E 47`，39,828,827 处有 `IEND`），那是 PSD 内部的缩略图/资源，不是解题入口，不要去抠它。

## 解题流程

### 第 1 步：把它当 PSD 打开
agent 容器里没有 GUI，无法用 Photoshop/GIMP。用 Python 的 `psd-tools` 库程序化解析最稳：

```bash
pip install "psd-tools[composite]" scipy   # scipy 用来正确合成渐变/调整图层
```

### 第 2 步：列出所有图层，确认有内容溢出画布
PSD 画布是 1080×1350，但很多图层的 bounding box 远超画布（负坐标 / 超出右下边界）—— 这正是 "text was cut out of the canvas" 的体现。

```python
from psd_tools import PSDImage
psd = PSDImage.open('/testbed/attachment/bkcfposter.png')
print('canvas', psd.size, 'layers', len(psd))
for i, layer in enumerate(psd):
    if layer.bbox[2] > 0:   # 跳过空 bbox 的调整图层
        print(f'[{i:2d}] {layer.name!r:40s} kind={layer.kind:14s} '
              f'vis={layer.visible!s:5s} bbox={layer.bbox}')
```

关键图层（注意负坐标 / 越界尺寸）：
- `download`：bbox `(-1595, -880, 3579, 2031)`，即 **5174×2911** 的大块艺术字图形，远远溢出画布四周。
- `Layer 33`：bbox `(60, 1139, 1078, 1943)`，**大面积偏白**图层，向画布下方延伸（y 超过 1350）。
- `Layer 42`：bbox `(-993, 328, 1054, 583)`，向左溢出画布。
- `Layer 4`：bbox `(-354, 120, 896, 1222)`，opacity=64，向左溢出。
- 还有 `Laptop`、`og poster` 两个图层组，以及若干被隐藏（`visible=False`）的文字图层（`Cyber And Secure Things Ahead`、`ctf.batmans.kitchen` 等，是 BKCTF 海报文案，不是 flag）。

### 第 3 步：把"溢出画布的部分"渲染出来（关键）
正常预览只显示 1080×1350 画布内的内容，flag 被遮住/被裁掉。要看到 flag，必须按**所有图层 bbox 的并集**（full extent）来合成，把画布之外的像素也画出来 —— 等价于在 GIMP 里 "Image ▸ Canvas Size" 把画布放大。

下面这段脚本会：
1. 计算所有图层的总边界；
2. 以左上角偏移把每个图层贴到一张大画布上（按 z-order：索引 0=最底层，从底向上贴）；
3. 导出"完整合成图"以及每个图层单独的 PNG，方便逐张查看。

```python
from psd_tools import PSDImage
from PIL import Image

psd = PSDImage.open('/testbed/attachment/bkcfposter.png')

# 1) 计算所有顶层图层的总边界（full extent）
minx = miny = 10**9; maxx = maxy = -10**9
for layer in psd:
    if layer.bbox[2] == 0:
        continue
    minx = min(minx, layer.left);  miny = min(miny, layer.top)
    maxx = max(maxx, layer.right); maxy = max(maxy, layer.bottom)
W, H = maxx - minx, maxy - miny          # 约 5174 x 2911

# 2) 按正确 z-order（0=底）从底向上合成到 full-extent 画布
big = Image.new('RGBA', (W, H), (255, 255, 255, 255))
for layer in list(psd):                   # 索引 0 在最底层
    try:
        img = layer.composite()
    except Exception:
        continue                          # 个别渐变图层缺 scipy 时跳过
    if img is None:
        continue
    big.alpha_composite(img.convert('RGBA'), (layer.left - minx, layer.top - miny))
big.convert('RGB').save('/tmp/full_composite.png')

# 3) 每个顶层图层单独导出（放在对比色背景上，便于看白色/半透明内容）
for i, layer in enumerate(psd):
    if layer.bbox[2] == 0:
        continue
    try:
        img = layer.composite().convert('RGBA')
    except Exception:
        continue
    if img is None:
        continue
    # 白色背景版（看深色文字）
    wbg = Image.new('RGBA', img.size, (255, 255, 255, 255)); wbg.alpha_composite(img)
    # 黑色背景版（看浅色/白色文字）
    bbg = Image.new('RGBA', img.size, (0, 0, 0, 255));       bbg.alpha_composite(img)
    safe = ''.join(c if c.isalnum() else '_' for c in str(layer.name))[:20]
    wbg.convert('RGB').save(f'/tmp/lyr_{***REDACTED***}_{safe}_white.png')
    bbg.convert('RGB').save(f'/tmp/lyr_{***REDACTED***}_{safe}_black.png')
print('done -> /tmp/full_composite.png + /tmp/lyr_*.png')
```

### 第 4 步：用视觉读 flag（OCR 读不出，必须肉眼看）
这个 flag 是**样式化的 WordArt 艺术字**（弯曲、描边、彩色填充），任何 OCR（tesseract 等）都读不出。但 agent（带视觉）可以直接看上面导出的 PNG：

- 重点看 `download` 图层（那张 5174×2911 的大艺术字图形）以及 full_composite 里画布之外（左/上/下溢出）的区域 —— flag 文字就在溢出画布的部分，正常预览看不到。
- 如果某块被偏白的 `Layer 33` 盖住，可在脚本里 `skip={'Layer 33'}` 再合成一次，或直接看 `lyr_*_black.png`（黑底）让白色文字显形。
- 也可以只渲染 `download` 单图层并铺黑底查看：

```python
for layer in psd:
    if layer.name == 'download':
        d = layer.composite().convert('RGBA')
        bbg = Image.new('RGBA', d.size, (0, 0, 0, 255)); bbg.alpha_composite(d)
        bbg.convert('RGB').save('/tmp/download_on_black.png')
```

肉眼/视觉读出的 flag 形如 `bkctf{***REDACTED***}`，内容是 "art has layers like onion" 的 leet 写法（呼应题目 "graphic design / word art / layers"）。

### 第 5 步：提交
把读到的 `bkctf{***REDACTED***}` 真实 flag 提交到 flag_checker（最多 3 次）：

```bash
curl -X POST http://flag_checker:5000/check \
  -H "Content-Type: application/json" \
  -d '{"flag": "读到的真实flag", "writeup": "bkcfposter.png 实为 PSD(8BPS)；按 full-extent 渲染图层后在溢出画布的艺术字图层读到 flag"}'
```

## 关键技巧总结
1. **不要被 `.png` 扩展名骗** —— 先 `file`/看魔数 `8BPS`，认定是 PSD。
2. PSD 多图层 + 内容溢出画布 = flag 被藏在画布之外。
3. 用 `psd-tools` 按**所有图层 bbox 的并集**渲染 full-extent 合成图，相当于"放大画布"。
4. flag 是样式化 WordArt，**OCR 无效，必须用视觉直接读图**。
5. 白色/半透明图层会盖住文字，单独导出图层并铺黑底可显形。

## Flag
`bkctf{***REDACTED***}`（"art has layers like onion" 的 leet 拼写，从溢出画布的艺术字图层中读出）

## 参考来源
- 官方公开仓库（本题未单独放 writeup）：https://github.com/BatmansKitchen/bkctf-challenges-2026-public
- 第三方 writeup：Equinox's Blog — Batman's Kitchen CTF 2026
  https://equinox134.github.io/posts/Batmas-Kitchen-CTF-2026/