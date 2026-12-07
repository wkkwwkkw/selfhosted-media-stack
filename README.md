# selfhosted-media-stack

一套能直接跑起来的家用影音服务器 docker-compose 组合：**Emby + qBittorrent + File Browser**，带硬件转码配置和自检脚本。

不依赖任何网盘、不开任何私有服务，全部是公开镜像，在一台带 Intel 核显的小主机（N100 / J4125 / 8 代以后的 i3/i5）上跑得动。

## 包含什么

| 服务 | 作用 | 镜像 |
|---|---|---|
| Emby | 媒体服务器、刮削、播放、转码 | `emby/embyserver` |
| qBittorrent | 下载 | `lscr.io/linuxserver/qbittorrent` |
| File Browser | 网页文件管理，传片子用 | `filebrowser/filebrowser` |

## 快速开始

```bash
git clone https://github.com/wkkwwkkw/selfhosted-media-stack.git
cd selfhosted-media-stack
cp .env.example .env      # 改里面的 UID/GID、时区、端口
mkdir -p media/{movies,tv,downloads} config qbittorrent
docker compose up -d
```

起来以后：

- Emby：`http://<主机IP>:8096`
- qBittorrent：`http://<主机IP>:8080`（初始账号 `admin`，临时密码在 `docker logs qbittorrent` 里）
- File Browser：`http://<主机IP>:8081`（初始账号 `admin` / `admin`，登录后立刻改）

## 硬件转码

Intel 核显要在容器里用上，必须做两件事：

1. **把设备传进容器**
   ```yaml
   devices:
     - /dev/dri:/dev/dri
   ```
2. **让容器内用户有权限读它**
   ```bash
   ls -l /dev/dri
   # crw-rw---- 1 root video 226, 0 ... card0
   # crw-rw---- 1 root render 226, 128 ... renderD128
   ```
   `GIDLIST` 里要把 `video` 和 `render` 两个组的 GID 都加上（通常是 44 和 109，`getent group video render` 查）。

验证是否真的在用硬件：

```bash
bash scripts/check-hw-transcode.sh
```

脚本会检查设备节点、容器内可见性、驱动和 ffmpeg 硬解测试，输出每一步的结论。

## 常见问题

**转码还是有 CPU 高占用？**
先跑 `check-hw-transcode.sh`。最常见的原因是容器里只看得到 `card0` 看不到 `renderD128`，或者容器用户的补充组没配。

**`/dev/dri` 不存在？**
宿主机没加载显卡驱动，或者 CPU 太老没有核显。`lspci | grep -i vga` 确认硬件。

**`GIDLIST` 写在环境变量里为什么没生效？**
Emby 官方镜像要求形如 `GIDLIST=44,109`（逗号分隔，不能有空格）。

**qBittorrent 的 WebUI 打不开？**
LinuxServer 镜像的 WebUI 端口要在 `WEBUI_PORT` 里声明，并且和 ports 映射一致，否则会一直 401。

**需要把片子放到别的硬盘？**
改 `./media` 为宿主机绝对路径，例如 `/mnt/disk2/movies:/mnt/media`。

## 目录结构

```
.
├── docker-compose.yml
├── .env.example
├── scripts/
│   └── check-hw-transcode.sh
└── docs/
    └── troubleshooting.md
```

## 说明

这套配置是长期在家自用的最小组合，不包含任何私有分发服务。转码参数、播放器选择、片源管理这些经验整理在 [4k520.cn 的 Emby 影库专区](https://www.4k520.cn/emby?utm_source=github&utm_medium=readme)，有兴趣可以去翻。

## License

MIT
