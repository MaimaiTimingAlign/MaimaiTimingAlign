# 街机手元音频对齐：后端接口文档

本地开发地址：`http://localhost:5236/api`。下文路径均相对此地址。除上传外，POST 请求体使用 `application/json`，字段名采用 `camelCase`。所有 ID 都是 UUID。可直接编辑的请求示例见 [backend/backend.http](backend/backend.http)。

| 方法 | 路径 | 用途 | 成功响应 |
| --- | --- | --- | --- |
| POST | `/media?name=文件名` | 上传一份素材并探测 | `201` 媒体信息 |
| GET | `/media/{id}` | 查询已上传素材的探测结果 | `200` 媒体信息 |
| GET | `/media/{id}/file` | 读取原始文件，供播放器使用 | `200` 文件，支持字节范围请求 |
| POST | `/analyses` | 提交对齐分析 | `202` 任务 ID |
| GET | `/jobs/{id}` | 查询分析或导出任务 | `200` 任务状态和结果 |
| DELETE | `/jobs/{id}` | 请求取消任务 | `200` 当前任务状态 |
| POST | `/previews` | 生成一段混音试听 | `200 audio/wav` |
| POST | `/exports` | 确认混音并导出整段录像 | `202` 任务 ID |
| GET | `/exports/{id}/file` | 下载成功导出的成片，ID 为导出任务 ID | `200 video/mp4`，支持字节范围请求 |

Web API 仍按素材 ID 接收请求；本机文件路径不属于 HTTP 协议。桌面宿主可直接引用共享类库，入口和文件生命周期见 [后端说明](backend/README.md#直接调用-core)。

## 1. 上传录像和音源

分别调用 `POST /media`。每次请求的 `Content-Type` 必须是 `application/octet-stream`，请求体直接放文件字节，不使用 `multipart/form-data`。可选查询参数 `name` 是显示文件名；含特殊字符时应做 URL 编码。默认单文件上限为 16 GiB，可用 `Media:MaxUploadBytes` 配置。

```bash
curl -H "Content-Type: application/octet-stream" --data-binary "@recording.mp4" "http://localhost:5236/api/media?name=recording.mp4"
curl -H "Content-Type: application/octet-stream" --data-binary "@song.flac" "http://localhost:5236/api/media?name=song.flac"
```

成功返回 `201 Created`，`Location` 指向 `/api/media/{id}`。保存两次响应的 `id`，后续分别作为 `videoId` 和 `sourceId`。两份素材都必须有可解码的音轨；用作 `videoId` 的素材还必须有视频流，封面图片不算视频流。

| 媒体信息字段 | 含义 |
| --- | --- |
| `id`、`name`、`contentType` | 素材 ID、文件名、读取原文件时的 MIME 类型 |
| `durationUs`、`timestampOriginUs` | 素材时长、容器原始起始时间戳，单位均为微秒。提交选区时从素材的 `0` 起算，无需加上 `timestampOriginUs` |
| `audioIndex`、`videoIndex` | 后端选用的音频流、视频流索引；纯音频素材的 `videoIndex` 为 `null` |
| `streams[]` | 每条流包含 `index`、`type`、`codec`、原始 `startUs`、`durationUs`、`sampleRate`、`channels`、`width`、`height`、`attachedPicture`（是否封面）、`default`（是否默认流）。不适用或未知的数值可为 `null` |

## 2. 提交分析

`POST /analyses` 请求示例：在录像第 30 秒至末尾搜索，使用音源第 10 至 110 秒的片段。

```json
{
  "videoId": "00000000-0000-0000-0000-000000000001",
  "sourceId": "00000000-0000-0000-0000-000000000002",
  "videoRange": { "startUs": 30000000 },
  "sourceRange": { "startUs": 10000000, "endUs": 110000000 },
  "algorithm": "combined"
}
```

- `videoId`、`sourceId` 必填。`algorithm` 可选：`fingerprint`（频谱峰值指纹）、`bands`（分频带匹配）、`combined`（默认，合并两种算法的证据）。
- 所有 `*Us` 时间值都是**整数微秒**，1 毫秒 = 1,000 微秒。选区为左闭右开区间 `[startUs, endUs)`，必须满足 `0 ≤ startUs < endUs ≤ 素材时长`。省略或传 `null` 的起点、终点分别取 `0`、素材末尾；整个选区省略即使用整段素材。
- `videoRange` 仅限制搜索范围；`sourceRange` 同时决定分析片段和最终插入的内容。更换素材、选区或算法后应重新提交分析。

分析和导出都返回 `202 Accepted`：响应体形如 `{"id":"00000000-0000-0000-0000-000000000003"}`，`Location` 指向 `/api/jobs/{id}`。此时任务已入队，结果需查询任务取得。

## 3. 查询任务与选择候选

`GET /jobs/{id}` 返回任务快照：

```json
{
  "id": "00000000-0000-0000-0000-000000000003",
  "kind": "analysis",
  "status": "running",
  "progress": 42,
  "error": null,
  "analysis": null,
  "downloadUrl": null
}
```

`kind` 为 `analysis` 或 `export`。`progress` 为 0 至 100 的整数，成功时为 100。轮询直到进入终态：`succeeded`、`failed` 或 `cancelled`。其他状态为 `queued`（排队）、`running`（运行中）、`cancelling`（正在取消）。`DELETE /jobs/{id}` 返回相同结构；已结束的任务保持原状态。任务记录保存在内存中，服务重启后无法再查询旧任务。

分析成功时读取 `analysis`：`settings` 是本次分析参数，`videoRange`、`sourceRange` 是补全起止点后的实际选区，均含 `startUs`、`endUs` 和 `durationUs`。`candidates` 按评分从高到低排列，最多 3 项，`selectedCandidateId` 默认指向首项。没有可信匹配时，任务仍是 `succeeded`，但 `candidates` 为空数组、`selectedCandidateId` 为 `null`，`diagnostic` 给出提示。

| 候选字段 | 含义 |
| --- | --- |
| `id`、`videoStartUs` | 候选 ID，以及**音源选区第一刻在原录像上的落点**。例如 `200000000` 表示放在录像 `03:20`，无需再加录像搜索起点 |
| `sourceCoverage` | 有证据的区间数组，各项含 `startUs`、`endUs`、`durationUs`，使用**音源原始时间线** |
| `matchedUs`、`sourceDurationUs` | 去重后的匹配覆盖时长、所选音源时长；两者之比可显示为覆盖率 |
| `score`、`algorithms` | 排序分数（不代表正确概率），以及为该候选提供证据的算法名数组 |
| `status`、`tailMatched` | `complete`（完整匹配）、`partial`（部分匹配）或 `needsReview`（偏移不一致或依靠按键节奏，需试听确认）；`tailMatched` 表示音源选区尾段是否有证据 |
| `earlyLateDifferenceUs` | 后段偏移减去前段偏移，保留正负号；缺少前段或后段证据时为 `null` |
| `fitsVideo` | 能否直接试听或导出。录像开始前的音源会自动跳过。整段落在录像之前或末尾超出录像时为 `false` |

在 `combined` 模式下，常规匹配没有候选时，后端会比较多个片段的起音节奏。若少数落点有跨片段的证据，且明显强于其余重复节拍，返回 `algorithms: ["rhythm"]` 的待确认候选。同等可信的节奏候选中优先保留可直接试听的落点。负的 `videoStartUs` 表示录像开始时音源选区已在播放。例如 `-1080000` 表示从录像零点开始混音，并跳过所选音源开头的 1.08 秒。

## 4. 试听与微调

`POST /previews` 同步返回音频，不创建任务。将候选的 `videoStartUs` 加上用户的微调量，连同本次分析的 `sourceRange` 放入 `mix`。接口不接收候选 ID，也支持直接指定人工落点。

```json
{
  "mix": {
    "videoId": "00000000-0000-0000-0000-000000000001",
    "sourceId": "00000000-0000-0000-0000-000000000002",
    "sourceRange": { "startUs": 10000000, "endUs": 110000000 },
    "videoStartUs": 200000000,
    "liveGain": 0.5,
    "sourceGain": 1
  },
  "checkpoint": "late",
  "durationUs": 8000000
}
```

**混音参数**中 `videoId`、`sourceId`、`videoStartUs` 必填。省略 `sourceRange` 会使用整段音源。`liveGain`（现场原声）和 `sourceGain`（清晰曲目）均为线性倍率，范围 `0` 至 `16`，默认 `1`，`0` 表示静音。两路增益只在插入区间生效，区间外保留现场原声。传入候选的有符号落点和原始音源选区即可，后端在试听和导出时自动跳过录像开始前的部分。插入终点须大于零且在录像时长以内，否则返回 `422`。

**试听位置**：`checkpoint` 默认为 `early`（从插入起点开始），`late` 从插入区间靠近末尾处开始。也可传顶层 `startUs` 指定录像时间线上的任意有效起点，它优先于 `checkpoint`。`durationUs` 默认为 8 秒，必须大于 0 且不超过 30 秒；遇到录像末尾会缩短。

上例把音源 `00:10–01:50` 放入录像 `03:20–05:00`，尾段试听返回录像 `04:52–05:00` 的混音。响应体是 WAV 字节，响应头 `X-Video-Start-Us` 和 `X-Video-End-Us` 给出实际试听区间，播放器可据此定位画面。切换候选、微调落点和调音量只需重新请求试听。

## 5. 确认导出与下载

`POST /exports` 传入刚试听的同一份 `mix`，并显式设置 `confirmed: true`：

```json
{
  "confirmed": true,
  "mix": {
    "videoId": "00000000-0000-0000-0000-000000000001",
    "sourceId": "00000000-0000-0000-0000-000000000002",
    "sourceRange": { "startUs": 10000000, "endUs": 110000000 },
    "videoStartUs": 200000000,
    "liveGain": 0.5,
    "sourceGain": 1
  }
}
```

使用返回的**导出任务 ID** 查询 `/jobs/{id}`。成功时，`downloadUrl` 为 `/api/exports/{id}/file`，可直接相对服务根地址访问，无需再拼 `/api`。下载文件名为 `aligned.mp4`，包含整段录像；录像搜索选区和试听区间均不会裁切成片。

## 错误处理

| HTTP 状态 | 客户端处理 |
| --- | --- |
| `400` | 检查 JSON 语法、字段类型和必填字段 |
| `404` | 任务不存在，或请求下载的成片尚不存在 |
| `413` / `415` | 分别表示请求体过大、请求媒体类型不受支持。上传要发原始字节，分析、试听和导出要发 JSON |
| `422` | 读取响应体**文本**获取原因，例如未知媒体 ID、缺少可解码音轨、选区越界、插入内容放不下或未确认导出 |
| `429` | 分析与导出的共享队列已满，稍后重新提交 |

任务入队后发生的处理错误记录在任务快照里：查询本身仍返回 `200`，应检查 `status === "failed"` 并显示 `error`。取消或失败的导出不会提供 `downloadUrl`。
