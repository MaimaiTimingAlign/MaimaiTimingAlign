# maimai Timing Align

maimai Timing Align 是一个用于将 maimai 游玩录像与对应录音对齐的本地工具，提供 Web 和 Windows 桌面版。导入录像和音源后，可分析候选位置、同步试听、微调落点与双轨增益，确认后导出整段录像。

## 项目组成

- `frontend/`：Vue 3 + TypeScript 单页应用，提供素材管理、分析结果、预览、时间微调和导出操作。该目录是独立 Git 仓库，详见 [前端说明](frontend/README.md)。
- `backend/`：ASP.NET Core Web API，负责媒体探测与存储、音频对齐分析、作业管理、试听混音和视频导出。该目录是独立 Git 仓库，详见 [后端说明](backend/README.md)。
- `wpf/`：Windows 桌面端，直接引用共享 Core，读取本地原文件。
- `MaimaiTimingAlign.sln`：Core、Web API 和 WPF 的 Visual Studio solution。
- `BACKEND_API.md`：HTTP API 参考。
- `PLAN.md`：项目实施规划。

根目录、前端和后端分别维护独立 Git 历史。根仓库通过 Git submodule 引用前后端仓库，项目级说明和协作文档保存在根仓库中。

## 环境要求

- Windows（当前开发配置）
- .NET 9 SDK
- Bun
- Web 后端：FFmpeg 和 ffprobe，并确保命令可在终端中执行；桌面版可使用随包文件或通过 `PATH` 查找

## Windows 桌面版

开发运行：`dotnet run --project wpf/MaimaiTimingAlign.WPF.csproj`。程序优先使用可执行文件旁 `ffmpeg/` 内的 `ffmpeg.exe`、`ffprobe.exe`，其次从 `PATH` 查找。桌面版无需启动 Web 服务，也无需安装 Bun。分析、试听 WAV 及导出由共享 Core 处理；试听临时文件使用 Windows 用户临时目录。Windows 10 上的录像、音源及混音试听均使用随程序分发的 LibVLC；无需安装 VLC 或升级 Windows Media Player。分发时请保留 `libvlc/` 目录及其插件。

发布时使用静态 FFmpeg 发行包，准备 `ffmpeg.exe`、`ffprobe.exe` 和 `LICENSE`。`-FfmpegDirectory` 填写这两个 exe 所在目录；也可填写包含 `bin/` 子目录的发行包根目录。发布包会记录 `ffmpeg -version` 输出作为版本来源信息。例如：

```powershell
.\wpf\publish.ps1 -FfmpegDirectory 'C:\tools\ffmpeg-release'
```

默认生成 `wpf/bin/publish/win-x64/`，目标机器需要 .NET 9 **Windows Desktop Runtime**；加 `-SelfContained` 则随包携带运行时。分发整个目录，保留 `ffmpeg/` 中的许可与来源信息，并按所选 FFmpeg 发行版的条款提供对应源码。运行 `MaimaiTimingAlign.WPF.exe` 即可，无需全局 FFmpeg。

## Web 本地运行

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
