# 常见问题

## Emby 容器起来了但打不开 8096

`network_mode: host` 时端口由 Emby 自己监听，检查宿主机防火墙：

```bash
sudo ss -lntp | grep 8096
sudo ufw allow 8096/tcp    # 如果用 ufw
```

## 播放提示「没有兼容的流」，一直转码

这通常是客户端不支持该编码，或者服务端判断要转码。先看 Emby 后台的播放信息，确认是 Direct Play 还是 Transcoding。如果是转码，且 CPU 占用很高，说明硬解没生效，跑 `scripts/check-hw-transcode.sh`。

## 硬解开了但 HDR 片源一放就卡

HDR 转 SDR 的色调映射非常吃算力。软件映射在 4K 下基本跑不动（很多核显也一样）。两个方向：

1. 让播放器自己做映射（客户端支持 HDR 直通时）
2. 降低目标码率，或者干脆不转码，直连原片

## qBittorrent 登录后立刻被踢回来

WebUI 端口不一致。`WEBUI_PORT` 环境变量和 `ports:` 映射必须是同一个端口号，LinuxServer 镜像靠这个做反向代理。

## File Browser 第一次登录改不了密码

默认账号密码是 `admin/admin`，登录后右上角设置里改。如果通过反向代理访问，记得在设置里把 `Base URL` 配成对应的子路径。

## 中文文件名乱码

容器 locale 问题。LinuxServer 镜像默认是 `en_US.UTF-8`，一般在 compose 里加：

```yaml
environment:
  - LC_ALL=zh_CN.UTF-8
  - LANG=zh_CN.UTF-8
```

宿主机也要有对应 locale，`locale -a | grep zh_CN` 确认。

## 多个容器都要读同一个媒体目录，权限怎么设

统一用宿主机的一个普通用户（比如 `media`，UID 1000），所有容器都设 `PUID=1000 PGID=1000`，目录 `chown -R 1000:1000 media`。别用 root 跑容器。

## 想加自动更新

```yaml
  watchtower:
    image: containrrr/watchtower
    volumes:
      - /var/run/docker.sock:/var/run/docker.sock
    command: --interval 86400 --cleanup
    restart: unless-stopped
```

注意：自动更新可能带来版本回退或不兼容，生产环境建议先看发布说明，或者固定镜像 tag。
