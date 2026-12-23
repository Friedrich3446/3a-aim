# 3a-aim · 三A三力之 Aim（目标驱动力）梳理

一个**可安装的追问技能**：帮正在或打算创新创业的人，把「我想做点什么」问成「我非做不可、非我莫属」。

它不评判值不值得（那是你自己的判断），只在一个接一个的问题里，帮你说清三件事：

- **愿景使命**（价值驱动）——你想为谁解决什么，这件事为什么非做不可；
- **战略定位**（战略驱动）——你选哪条路，凭什么不是别人；
- **资源禀赋**（业务驱动）——你手里有什么，为什么非你莫属。

最后做一次 Aim 内部合一性检验，产出一份经你本人确认的《Aim 清单（建议稿）》。

> 这个仓库是 3a-aim 的**发布与安装入口**。技能本身只在你的 agent 里本地运行：不联网、不埋点、不上传任何内容。

---

## 安装

**Windows**（PowerShell 5.1 及以上）

```powershell
irm https://raw.githubusercontent.com/Friedrich3446/3a-aim/main/install.ps1 | iex
```

**macOS / Linux**

```bash
curl -fsSL https://raw.githubusercontent.com/Friedrich3446/3a-aim/main/install.sh | bash
```

默认装到 `~/.dsh/skills/3a-aim`（Windows：`%USERPROFILE%\.dsh\skills\3a-aim`）。

**手动安装**

1. 到 [最新 Release](https://github.com/Friedrich3446/3a-aim/releases/latest) 下载 `3a-aim.zip`；
2. 解压出 `3a-aim/` 文件夹，放进你的 skills 目录（DSH 是 `~/.dsh/skills`，其他 agent 用它自己的目录）；
3. 或下载 `3a-aim-single.md`——只支持单文件提示词的 agent，把整段贴进系统提示词。

**装好后验证**：说一句

> 我们做了两年了，说不清愿景和战略，你帮我理一理。

它应该**只回你一个问题**。如果它先自我介绍、先报「我分六步来问」、或者一次抛两三个问题——那不是这个版本该有的样子（回一句「一次只问一个，也别跟我说步骤」能拉回来）。

## 更新

**同一条安装命令就是更新命令。** 它永远取 latest release，不锁版本号：

```powershell
irm https://raw.githubusercontent.com/Friedrich3446/3a-aim/main/install.ps1 | iex
```

把安装脚本另存到本地后，还可以带参数用（Windows）：

| 命令 | 作用 |
|---|---|
| `powershell -ExecutionPolicy Bypass -File .\install.ps1` | 安装／升级到最新版（覆盖旧版） |
| `powershell -ExecutionPolicy Bypass -File .\install.ps1 -Check` | 只看：已装版本 vs 最新版本 |
| `powershell -ExecutionPolicy Bypass -File .\install.ps1 -AutoUpdate` | 注册每天 09:00 自动检查更新的计划任务（`3a-aim-update`） |
| `powershell -ExecutionPolicy Bypass -File .\install.ps1 -RemoveAutoUpdate` | 取消每日自动更新 |
| `powershell -ExecutionPolicy Bypass -File .\install.ps1 -Uninstall` | 卸载 |
| `powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target D:\my\skills` | 装到指定 skills 目录 |

macOS / Linux 的 `install.sh` 支持 `--check`、`--uninstall`、`--target <skills目录>`。

更新完，重开一个会话就能用上新版本。

## 怎么用

- 直接说你想做的事（「我想做一个……」「我们做了两年了……」），它就开始问第一个问题。
- **一次只问一个问题**；不报步骤、不报进度、不解释为什么这么问。
- 你答得含糊、数字对不上、只有主张没有根据时，它会**向你要一份现成的材料**（BP、申报书、会议记录、台账、报道、合同、照片等）——一次只要一样，而且只在你答完当前问题之后要。
- 不知道就说「不知道」，它会换一种问法，不会替你编答案。
- 出稿前它会一条一条跟你确认。只有你明确说「可以」，清单才从「建议稿（未确认）」落成 1.0。

更细的试用步骤见 [试用.md](试用.md)。

## 包里有什么

```
3a-aim/
  SKILL.md                     技能主文件：工作流程、纪律与边界
  references/
    口径-Aim.md                 口径：三个二级指标、评估标准、合一性四连线
    三级指标生成规则.md          怎么为这一次业务生成具体、可验证的三级指标
    工具选择表.md                什么时候用哪个追问工具、什么时候别用
    洞察-矛盾分层.md             现象 / 次要矛盾 / 主要矛盾：先定位，再追问
    案例库.md                    模糊时用的「镜子」，不是建议
  templates/
    aim清单（建议稿）.md         最终交付模板
```

## 版本

当前版本 **0.3.1**。完整更新记录见 [CHANGELOG.md](CHANGELOG.md)。

## 隐私

- **技能不联网、无遥测。** 它只在你的 agent 里读写对话和本地文件；你的对话、上传的材料、生成的清单，都不会上传到这个仓库或任何其他地方。
- **这个仓库只放分发物。** 技能、模板、安装脚本、单文件版；内部开发笔记、试跑记录、评估数据不在这里。
- **请不要在 Issues 里贴真实材料。** 反馈问题时只说现象（它问了什么、你觉得哪里不对）即可；公司名、人名、联系方式、财务数据请先删掉，或私信作者。
- **安装脚本只做三件事**：从本仓库的 Release 下载 `3a-aim.zip`、校验 SHA256、解压到你的 skills 目录。`-AutoUpdate` 是你自己选择开启的每日检查。

## 常见问题

**装了不触发？** 说一句跟「想做什么」有关的话（「我想做一个……」），或直接点名「用 3a-aim」。

**它一次问了好几个问题？** 回一句「一次只问一个，也别跟我说步骤」。

**怎么确认装的是哪版？** 运行 `install.ps1 -Check`（另存后带参数运行），或看 `~/.dsh/skills/3a-aim/VERSION`。
