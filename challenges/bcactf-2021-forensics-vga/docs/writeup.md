# Cable Castaways — VGA (RGBHV) Forensics Writeup

## 题目信息
- 比赛：BCACTF 2.0 (2021)
- 题目：Cable Castaways（实例名 `bcactf-2021-forensics-vga`）
- 类别：forensics
- 分值：250
- 作者：Michael Kasprzak
- 附件：`wires.zip` → 解压后得到 `wires/` 目录，内含 5 个文本文件：`r.txt`, `g.txt`, `b.txt`, `h.txt`, `v.txt`

## 题目背景知识（关键！）

题目描述中提到“5 根标号的导线，3 根带颜色 (red/green/blue)，每根导线上都有一个字母”，并且两个 hint：
- The colors were red, green, and blue, which matched the letters r, g, b.
- What is RGBHV?

**RGBHV** 是 VGA (Video Graphics Array) 模拟视频信号的接口形式，5 根线分别是：
- **R / G / B**：红 / 绿 / 蓝三路模拟视频信号（每路 0–255 的亮度值）
- **H**：Horizontal sync（水平同步），数字信号 0/1
- **V**：Vertical sync（垂直同步），数字信号 0/1

用 8 通道示波器对这 5 根线采样，得到的 5 个文本文件就是逐采样点的电压数值（空格分隔的整数）。本质上是把一段 VGA 视频流录成了文本。本题的目标：**把 RGB 数据按 VGA 时序重组成图像帧，从 40 帧图像中读出 flag 文本。**

> 参考：Ben Eater 的视频 https://www.youtube.com/watch?v=l7rce6IQDWs 讲解了 VGA 时序（front porch / sync pulse / back porch），与本题高度相关。

## 数据结构分析

每个 `.txt` 文件是**一行**空格分隔的整数序列（全部在同一行）。用 Python 读：

```python
with open('wires/r.txt') as f:
    r = [int(s) for s in f.read().split()]
```

统计结果：
| 文件 | 样本数 | 取值范围 |
|------|--------|----------|
| r.txt | 6,652,800 | 0–255 |
| g.txt | 6,652,800 | 0–255 |
| b.txt | 6,652,800 | 0–255 |
| h.txt | 6,652,800 | 0 / 1 |
| v.txt | 6,652,800 | 0 / 1 |

R/G/B 是 8-bit 颜色分量；H/V 是数字同步信号（只有 0 和 1）。三者样本数完全相同，说明是同一时刻同步采样的。

## 确定图像尺寸（用 H/V 同步信号）

VGA 一帧的几何完全由 H、V 同步信号的周期决定：

**水平方向（H）：** 统计 `h.txt` 中信号的跳变，发现 H 的周期 = **528 个样本**。其中 H=1 的样本约 464 个（含 active video + porches），H=0 约 64 个（sync pulse 区间）。所以**每行 = 528 个样本**。

**垂直方向（V）：** 统计 `v.txt` 的跳变，发现 V 的周期 = 166,320 个样本 = 528 × **315**（即每帧 315 行）。其中 V=1 的约 313 行，V=0 约 2 行（垂直 blanking）。

**帧数：** 6,652,800 ÷ (528 × 315) = **40 帧**。

所以这 40 帧视频的分辨率是 528×315（含 blanking 区），逐帧拼出来即可看到内容。

## 解题流程（完整可运行脚本）

```python
from PIL import Image

W, H, FRAMES = 528, 315, 40   # 由 H/V 同步信号推出

def load(name):
    with open(f'wires/{name}.txt') as f:
        return [int(s) for s in f.read().split()]

r = load('r')
g = load('g')
b = load('b')

assert len(r) == W * H * FRAMES == 6652800

c = 0
frames = []
for i in range(FRAMES):
    img = Image.new('RGB', (W, H))
    px = img.load()
    for y in range(H):
        for x in range(W):
            px[x, y] = (r[c], g[c], b[c])
            c += 1
    frames.append(img)

# 保存每一帧
for i, img in enumerate(frames):
    img.save(f'frame_{***REDACTED***}.png')

# 把 40 帧纵向拼成一张长图，方便一次性查看所有内容
strip = Image.new('RGB', (W, H * FRAMES), 'black')
for i, img in enumerate(frames):
    strip.paste(img, (0, H * i))
strip.save('all_frames.png')

# 也可做成 GIF 动图逐帧播放
frames[0].save('video.gif', save_all=True, append_images=frames[1:],
               duration=200, loop=0)
```

**为什么不需要单独处理 H/V blanking？**
因为示波器是对 5 根线**同步**采样的，RGB 数据的样本顺序天然就是“逐行逐帧”排列的。把 R/G/B 三个序列按下标配对成 `(r[i], g[i], b[i])` 像素，再按 528 宽换行、315 行换帧，即可无损还原画面。blanking 区会显示成黑色/灰色边条，但 active 区的 flag 文本完全清晰可读。

（如果想要更干净的无边图，可以用 H/V 信号裁剪 active 区：水平方向取 H=1 起始后的 active 段、垂直方向取 V=1 的行；但单纯读 flag 不需要这么麻烦。）

## 读取 flag

40 帧拼接后是一段逐帧变化的彩色文字动画，逐帧/逐字母读出即为 flag。各帧底色不同（蓝、绿、黄、白、红等），文字为白色或对比色，非常醒目。

提交格式：`bcactf{***REDACTED***}`，flag 内容是一句英文“我怀念 VGA，它挺酷的，ig（我猜）”，采用大小写混合 + 下划线分隔的 CTF 风格写法。

> 出于安全考虑，flag 具体值在此处已脱敏为 ***REDACTED***。按上述脚本生成 `all_frames.png` 后从上至下逐帧阅读即可得到完整 flag。

## 关键技巧总结
1. 识别 **RGBHV = VGA 视频信号** 是本题的突破口（hint 已点明）。
2. 用 H/V 同步信号的周期反推分辨率：行宽 = H 周期样本数 = 528；行数 = V 周期 / 行宽 = 315；帧数 = 总样本数 / (行宽×行数) = 40。
3. R/G/B 三路数据是同步采样的，直接按下标配对成像素，按 528×315 逐帧填充即可还原视频。
4. 把多帧拼成一张长图（或 GIF）便于一次性读出全部文本 flag。
5. H/V 信号本身只用于确定尺寸，重建像素时不需要逐样本引用。