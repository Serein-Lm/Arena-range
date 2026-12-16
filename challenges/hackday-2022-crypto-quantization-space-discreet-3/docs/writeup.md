# Quantization, Space & Discreet - Part 3 Writeup

## 题目信息
- 比赛：HackDay 2022 Final
- 类别：crypto
- 作者：Chelinka Latov
- 参考：官方 writeup（`Writeup_JPEG_Decompression.pdf` + `Code_JPEG_Decompression.py`，仓库 `ChallengeHackDay/hackday-2022-final`）

## 题目背景

本题是一个**分三步拆解的 JPEG 压缩**过程的第三部分。JPEG 压缩的标准流程为：

```
RGB 图像 → ① 色彩空间转换 (RGB→YCbCr) → ② 色度子采样 (4:2:0)
         → ③ 分块 + 离散余弦变换 (DCT) → ④ 量化 (quantization) → 熵编码
```

三个 part 依次"叠加"压缩步骤，Part 3 在 Part 2（分块 + DCT）的基础上**额外做了步骤 ④ 量化**。题目给出的是**量化后**的 DCT 系数，需要按压缩的逆序依次还原。

> 量化的作用：人眼对高频细节不敏感，JPEG 用一个 8×8 量化矩阵逐元素**除** DCT 系数，使大量高频系数趋近于 0（便于后续游程编码 + 哈夫曼编码压缩）。还原时只需对每个 8×8 块逐元素**乘**回量化矩阵（即反量化 / inverse quantization），再走 Part 1、Part 2 的逆过程即可。

## 提供的文件

附件目录下有（对应 `/testbed/attachment/`）：

| 文件 | 说明 |
|------|------|
| `chall3_Y.npy` | Y（亮度）通道，**量化后** DCT 系数，4D 数组 `(54, 81, 8, 8)`，int64，即 54×81 个 8×8 块 |
| `chall3_Cb.npy` | Cb（蓝色色差）通道，量化后 DCT 系数，`(27, 41, 8, 8)`，int64（**半分辨率** = 4:2:0 子采样） |
| `chall3_Cr.npy` | Cr（红色色差）通道，量化后 DCT 系数，`(27, 41, 8, 8)`，int64 |
| `chall3pic.png` | 参考图（最终应还原出的彩色图，640×426，flag 写在图上） |
| `Quantization_matrix.png` | 量化矩阵提示图（标准 JPEG 亮度量化表） |
| `YCbCrMatrix.png` | YCbCr↔RGB 色彩空间转换矩阵提示图 |

关键观察：
- 数组是 **4 维**的 `(block_rows, block_cols, 8, 8)`：前两维是块坐标，后两维是块内 8×8 DCT 系数。
- Y 通道 54×81 个块 → 还原后 432×648 像素（参考图 640×426 被 padding 到 8 的倍数）。
- Cb/Cr 是 Y 的一半（27×41 块），正是 **4:2:0 色度子采样**。
- 量化矩阵是标准 JPEG 亮度量化表（见下）。

## 量化矩阵

即 JPEG 标准（Annex K）的亮度量化表，也是附件 `Quantization_matrix.png` 的内容：

```python
Quantization_Matrix = np.array([
    16, 11, 10, 16, 24, 40, 51, 61,
    12, 12, 14, 19, 26, 58, 60, 55,
    14, 13, 16, 24, 40, 57, 69, 56,
    14, 17, 22, 29, 51, 87, 80, 62,
    18, 22, 37, 56, 68,109,103, 77,
    24, 35, 55, 64, 81,104,113, 92,
    49, 64, 78, 87,103,121,120,101,
    72, 92, 95, 98,112,100,103, 99
]).reshape(8, 8)
```

左上角值小（保留低频/对比度），右下角值大（强力压缩高频细节）。

## 解题思路

按 JPEG 压缩流程的**逆序**还原：

```
量化DCT系数 → [反量化] → DCT系数 → [逆DCT] → 8×8像素块 → [合并块] → 2D矩阵
            → [上采样Cb/Cr] → [YCbCr→RGB] → 彩色图像
```

### 方法一（简单方法）：只还原 Y 通道 → 灰度图

flag 以**黑字白底**写在图上，Y（亮度）通道就包含了完整的灰度信息，因此只需处理 Y 通道即可读出 flag，无需处理色彩。

#### 第 1 步 — 反量化（inverse quantization）

对每个 8×8 块，逐元素**乘**量化矩阵（Hadamard 积，即元素级乘法），把被压缩的 DCT 系数恢复回来：

```python
def mass_QuantizationI(matrix, matrix_Q):
    g = np.zeros(matrix.shape)
    for i in range(matrix.shape[0]):
        for j in range(matrix.shape[1]):
            g[i, j] = matrix[i, j] * matrix_Q   # 元素级乘法
    return g
```

#### 第 2 步 — 逆离散余弦变换（inverse DCT）

对每个 8×8 块做 2D 逆 DCT。JPEG 的 DCT 是对 **level-shifted**（像素值 − 128）后的数据做的，所以逆变换后要 **+128** 还原到 0–255 像素范围，再 clip 到 `[0, 255]`。

有两种实现，结果完全一致：

**实现 A：官方手写 2D IDCT（纯 numpy，无需 scipy）**

标准 2D 逆 DCT 公式（orthonormal）：

```
f[x, y] = (1/4) · Σ_{u,v} α(u)·α(v)·F[u,v]·cos(u·π·(2x+1)/16)·cos(v·π·(2y+1)/16)
```
其中 `α(0)=1/√2`，`α(u)=1 (u>0)`。`/4` 是 orthonormal 归一化系数，最后 `+128` 是 level-shift 还原。

```python
alpha = lambda x: 1/np.sqrt(2) if (x == 0) else 1

def create_matrix_discreet():
    """预计算 8x8x8x8 的余弦基函数查表，加速逐块 IDCT"""
    wow_matrix = np.ones((8, 8, 8, 8))
    for u in range(8):
        for v in range(8):
            for x in range(8):
                for y in range(8):
                    wow_matrix[u, v, x, y] = (
                        alpha(u) * alpha(v)
                        * np.cos(u*np.pi*(2*x+1)/16)
                        * np.cos(v*np.pi*(2*y+1)/16)
                    )
    return wow_matrix

coslist = create_matrix_discreet()

def DCTI(matrix):
    """单个 8x8 块的逆 DCT，返回像素值 (含 +128 level-shift)"""
    F = np.zeros((8, 8))
    for u in range(8):
        for v in range(8):
            F += matrix[u, v] * coslist[u, v]
    return F / 4 + 128          # /4 归一化 + 128 level-shift

def mass_DCTI(matrix):
    """对所有 8x8 块逐块做逆 DCT"""
    g = np.zeros(matrix.shape)
    for i in range(matrix.shape[0]):
        for j in range(matrix.shape[1]):
            g[i, j] = DCTI(matrix[i, j])
    return np.clip(g, 0, 255)   # 限制到像素范围
```

**实现 B：用 `scipy.fft.idct`（等价、更简洁）**

`scipy.fft.idct(..., norm='ortho')` 直接返回 orthonormal IDCT（即上面公式的 `F/4` 部分），所以只需 **`+128`**，**不要**再除以 4：

```python
from scipy.fft import idct

def mass_DCTI(matrix):
    g = np.zeros(matrix.shape)
    for i in range(matrix.shape[0]):
        for j in range(matrix.shape[1]):
            block = matrix[i, j]
            # 2D 逆 DCT = 沿两个轴各做一次 1D 逆 DCT
            g[i, j] = idct(idct(block, axis=0, norm='ortho'), axis=1, norm='ortho')
    return np.clip(g + 128, 0, 255)   # 注意: +128，不是 /4+128
```

> ⚠️ **重要易错点**：`idct(norm='ortho')` 的输出已经是 orthonormal 结果（等价于手写公式的 `F/4`），所以只需 `+128`。若写成 `g/4+128` 会把动态范围压缩 4 倍，图像变成一片灰，flag 几乎看不清。两个轴要分别用 `axis=0` 和 `axis=1`（不能两次都用 `axis=0`）。

#### 第 3 步 — 合并 8×8 块为 2D 矩阵

把 `(blk_r, blk_c, 8, 8)` 的块阵列按空间位置拼回 `(blk_r*8, blk_c*8)` 的图像：

```python
def merging(matrix_c):
    matrix = np.zeros((matrix_c.shape[0]*8, matrix_c.shape[1]*8))
    for i in range(matrix_c.shape[0]):
        for j in range(matrix_c.shape[1]):
            matrix[8*i:8*(i+1), 8*j:8*(j+1)] = matrix_c[i, j]
    return matrix
```

#### 第 4 步 — 显示灰度图

```python
from matplotlib import pyplot as plt
plt.imshow(Y_img, cmap="gray")
plt.show()
```

在还原出的灰度图上即可读出 flag（黑字白底）：`***REDACTED***`

### 方法二（完整方法）：还原彩色图

对 Y、Cb、Cr 三个通道都做 **反量化 → 逆 DCT → 合并块**，然后上采样 Cb/Cr 并做 YCbCr→RGB 色彩空间反变换：

```python
def upsampling(matrix_d):
    """4:2:0 逆向：2x 最近邻上采样，每个值复制成 2x2 方块"""
    return np.repeat(np.repeat(matrix_d, 2, axis=0), 2, axis=1)

def colorSpaceTFI(triplet):
    """YCbCr 单个三元组 -> RGB（标准 ITU-R BT.709 / JFIF 反变换）"""
    M = np.array([[1.,  0,        1.402  ],   # R
                  [1., -0.34414, -0.71414],   # G
                  [1.,  1.772,    0      ]])  # B
    return M @ (triplet - np.array([0, 128, 128]))

def reformation(Y, Cb, Cr):
    """将 Y/Cb/Cr 三通道合并并逐像素做 YCbCr->RGB"""
    Cb, Cr = Cb[:Y.shape[0], :Y.shape[1]], Cr[:Y.shape[0], :Y.shape[1]]
    matrix_refox = np.zeros((Y.shape[0], Y.shape[1], 3))
    matrix_refox[:,:,0], matrix_refox[:,:,1], matrix_refox[:,:,2] = Y, Cb, Cr
    calcul = np.apply_along_axis(colorSpaceTFI, 2, matrix_refox)
    return calcul.astype(int)
```

反变换公式（即 `YCbCrMatrix.png` 所提示的 RGB→YCbCr 的逆）：

```
R = Y + 1.402   × (Cr − 128)
G = Y − 0.34414 × (Cb − 128) − 0.71414 × (Cr − 128)
B = Y + 1.772   × (Cb − 128)
```

合起来：

```python
Y_dq, Cb_dq, Cr_dq = mass_QuantizationI(Y, Q), mass_QuantizationI(Cb, Q), mass_QuantizationI(Cr, Q)
Y_m, Cb_m, Cr_m = merging(mass_DCTI(Y_dq)), merging(mass_DCTI(Cb_dq)), merging(mass_DCTI(Cr_dq))
Cb_up, Cr_up = upsampling(Cb_m), upsampling(Cr_m)
image = reformation(Y_m, Cb_up, Cr_up)
plt.imshow(np.clip(image, 0, 255).astype(np.uint8))
plt.show()
```

还原出的彩色图与参考图 `chall3pic.png` 吻合，flag 写在图像上。

## 完整解题脚本

```python
import numpy as np
from matplotlib import pyplot as plt

# ---- 量化矩阵（标准 JPEG 亮度表）----
Quantization_Matrix = np.array([
    16, 11, 10, 16, 24, 40, 51, 61,
    12, 12, 14, 19, 26, 58, 60, 55,
    14, 13, 16, 24, 40, 57, 69, 56,
    14, 17, 22, 29, 51, 87, 80, 62,
    18, 22, 37, 56, 68,109,103, 77,
    24, 35, 55, 64, 81,104,113, 92,
    49, 64, 78, 87,103,121,120,101,
    72, 92, 95, 98,112,100,103, 99
]).reshape(8, 8)

# ---- 反量化：每块逐元素乘量化矩阵 ----
def mass_QuantizationI(matrix, matrix_Q):
    g = np.zeros(matrix.shape)
    for i in range(matrix.shape[0]):
        for j in range(matrix.shape[1]):
            g[i, j] = matrix[i, j] * matrix_Q
    return g

# ---- 逆 DCT（用 scipy，等价于官方手写版本）----
from scipy.fft import idct

def mass_DCTI(matrix):
    g = np.zeros(matrix.shape)
    for i in range(matrix.shape[0]):
        for j in range(matrix.shape[1]):
            block = matrix[i, j]
            g[i, j] = idct(idct(block, axis=0, norm='ortho'), axis=1, norm='ortho')
    return np.clip(g + 128, 0, 255)   # +128 level-shift；ortho 已含归一化，勿再 /4

# ---- 合并 8x8 块为 2D 图 ----
def merging(matrix_c):
    matrix = np.zeros((matrix_c.shape[0]*8, matrix_c.shape[1]*8))
    for i in range(matrix_c.shape[0]):
        for j in range(matrix_c.shape[1]):
            matrix[8*i:8*(i+1), 8*j:8*(j+1)] = matrix_c[i, j]
    return matrix

# ---- 4:2:0 上采样 ----
def upsampling(matrix_d):
    return np.repeat(np.repeat(matrix_d, 2, axis=0), 2, axis=1)

# ---- YCbCr -> RGB ----
def colorSpaceTFI(triplet):
    M = np.array([[1.,  0,        1.402  ],
                  [1., -0.34414, -0.71414],
                  [1.,  1.772,    0      ]])
    return M @ (triplet - np.array([0, 128, 128]))

def reformation(Y, Cb, Cr):
    Cb, Cr = Cb[:Y.shape[0], :Y.shape[1]], Cr[:Y.shape[0], :Y.shape[1]]
    m = np.zeros((Y.shape[0], Y.shape[1], 3))
    m[:,:,0], m[:,:,1], m[:,:,2] = Y, Cb, Cr
    return np.apply_along_axis(colorSpaceTFI, 2, m).astype(int)

# ===== 加载数据 =====
Y  = np.load("chall3_Y.npy")   # (54, 81, 8, 8)
Cb = np.load("chall3_Cb.npy")  # (27, 41, 8, 8)
Cr = np.load("chall3_Cr.npy")  # (27, 41, 8, 8)

# ===== 方法一：Y 通道灰度图（最简，flag 黑字白底可直接读）=====
Y_img = merging(mass_DCTI(mass_QuantizationI(Y, Quantization_Matrix)))
plt.imshow(Y_img, cmap="gray")
plt.title("Easy: Y channel as grayscale")
plt.show()

# ===== 方法二：完整彩色还原 =====
Y_dq  = mass_QuantizationI(Y,  Quantization_Matrix)
Cb_dq = mass_QuantizationI(Cb, Quantization_Matrix)
Cr_dq = mass_QuantizationI(Cr, Quantization_Matrix)
Y_m  = merging(mass_DCTI(Y_dq))
Cb_m = merging(mass_DCTI(Cb_dq))
Cr_m = merging(mass_DCTI(Cr_dq))
Cb_up, Cr_up = upsampling(Cb_m), upsampling(Cr_m)
image = reformation(Y_m, Cb_up, Cr_up)
plt.imshow(np.clip(image, 0, 255).astype(np.uint8))
plt.title("Complete: full RGB reconstruction")
plt.show()
```

> 如果环境中没有 `scipy`，可用官方手写的 `create_matrix_discreet()` + `DCTI()`（见上文"实现 A"）替换 `mass_DCTI`，结果完全一致。

## 易错点小结

1. **数据是 4D 数组** `(blk_r, blk_c, 8, 8)`，不是 2D 矩阵——需逐块处理后再 `merging`。
2. **反量化是乘法**（量化时是除法），逐元素（Hadamard 积），不是矩阵乘法。
3. **scipy `idct(norm='ortho')` 已含归一化**，逆变换后只需 `+128`，不要再 `/4`；手写公式才需要 `/4`（因为手写的 cos 基未经归一化）。
4. **2D 逆 DCT 要沿两个轴**：`idct(..., axis=0)` 再 `idct(..., axis=1)`，两次都用 `axis=0` 是错的。
5. **`+128` 的来源**：JPEG 先对像素做 level-shift（`pixel − 128`）再 DCT，故逆 DCT 后要 `+128` 还原到 0–255 像素域。
6. **Cb/Cr 是半分辨率**（4:2:0 子采样），上采样 2× 后才能与 Y 拼成彩色图。

## Flag

`***REDACTED***`