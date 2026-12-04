# maimai Timing Align

maimai Timing Align 是一个用于将 maimai 游玩录屏与对应录音对齐的本地 Web 工具。用户导入录屏和音频后，后端分析音频匹配证据并提供候选位置；用户可预览、微调时间位置与混音参数，确认后导出对齐视频。

## 项目组成

- `frontend/`：Vue 3 + TypeScript 单页应用，提供素材管理、分析结果、预览、时间微调和导出操作。该目录是独立 Git 仓库，详见 [前端说明](frontend/README.md)。
- `backend/`：ASP.NET Core Web API，负责媒体探测与存储、音频对齐分析、作业管理、试听混音和视频导出。该目录是独立 Git 仓库，详见 [后端说明](backend/README.md)。
- `MaimaiTimingAlign.sln`：后端 Visual Studio solution。
- `BACKEND_API.md`：HTTP API 参考。
- `PLAN.md`：项目实施规划。

根目录、前端和后端分别维护独立 Git 历史。根仓库通过 Git submodule 引用前后端仓库，项目级说明和协作文档保存在根仓库中。

## 环境要求

- Windows（当前开发配置）
- .NET 9 SDK
- Bun
- FFmpeg 和 ffprobe，并确保命令可在终端中执行

## 本地运行

根目录的 `dev.config.json` 统一配置后端与前端开发端口。启动整个项目：

```powershell
.\dev.ps1
```

首次运行可安装前端依赖后启动：

```powershell
.\dev.ps1 -Install
```

默认后端监听 `http://localhost:5236`，前端监听 `http://localhost:5173`；Vite 的 `/api` 代理会自动指向配置的后端端口。也可继续按 `backend/README.md` 和 `frontend/README.md` 分别启动服务。

## 常用检查

在 `frontend/` 执行：

```powershell
bun run check
bun run build
```

在 `backend/` 执行：

```powershell
dotnet build src/MaimaiTimingAlign.Api/backend.csproj
```

## 工作流程

1. 上传录屏视频和对应的录音素材。
2. 选择分析范围和匹配算法，提交分析任务。
3. 检查候选位置及其匹配证据，试听对齐效果并调整位置、范围或音量。
4. 确认位置后提交导出任务并下载生成的视频。

时间范围使用微秒表示；具体请求、响应、任务状态和错误说明见 [后端 API 文档](BACKEND_API.md)。

## 数据与配置

媒体文件和任务状态由后端在本地处理。不要将个人媒体文件、构建产物、依赖目录或本机 IDE 状态提交到仓库。Web 运行配置和启动配置分别位于 `backend/src/MaimaiTimingAlign.Api/` 下的 `appsettings*.json` 和 `Properties/launchSettings.json`。

## 仓库布局

本项目有三个独立 Git 仓库：项目根仓库、`frontend/` 和 `backend/`。分别进入对应目录执行 Git 命令；根仓库通过 `.gitmodules` 使用相对地址引用同一 GitHub 组织下的 `frontend` 和 `backend` 仓库。完整克隆请使用 `git clone --recurse-submodules <根仓库地址>`。
