# Android `qemu-aarch64` Superproject

这个仓库把原先已经验证过的 Android `qemu-user`
移植工作重组为一个干净的 superproject：

- 上游源码都放在 `third_party/`，并通过 git submodule 固定版本
- 本地新增内容都放在 `android/`
- 对 QEMU 原始源码的修改都通过 patch 应用，不直接把新增脚本塞进 QEMU 树

当前目标与原项目保持一致：

- Android 宿主 ABI：`x86_64`、`arm64-v8a`
- QEMU target 支持 `*-linux-user`，可一次构建多个 `qemu-*` 前端
- 最小验证：在 Android 设备上执行 `qemu-aarch64 --help` 和静态 `aarch64`
  Linux ELF

## 目录布局

- `third_party/qemu`: 上游 QEMU，固定到 `ac6721b88df944ade0048822b2b74210f543d656`
- `third_party/glib`: 上游 GLib，固定到 `a93782286e9d6928ca840ac43e95b466f40c7bac`
- `third_party/dtc`: QEMU internal `libfdt` 对应的 dtc 源码
- `third_party/keycodemapdb`: QEMU `--disable-download` 的 subproject 哨兵目录
- `third_party/berkeley-softfloat-3`, `third_party/berkeley-testfloat-3`: QEMU `tests/fp` 依赖
- `third_party/pcre2`, `third_party/libffi`, `third_party/zlib`: GLib 交叉依赖
- `third_party/proxy-libintl`: GLib 的 `intl` fallback
- `android/patches`: 对上游源码的 patch
- `android/scripts`: 本地构建、准备、验证脚本
- `android/tests`: guest 侧最小测试程序
- `out/`: 构建产物和安装前缀，默认不进版本控制

## 初始化

```sh
cd /path/to/android_qemu
rtk git submodule update --init --recursive
```

## 一键构建

构建 Android `x86_64` 宿主版本：

```sh
cd /path/to/android_qemu
rtk bash android/scripts/build-all.sh \
  --abi x86_64 \
  --ndk /path/to/android-ndk \
  --qemu-target aarch64-linux-user
```

构建两个宿主 ABI，并同时产出多个 `qemu-user` 前端，但跳过设备验证：

```sh
cd /path/to/android_qemu
rtk bash android/scripts/build-all.sh \
  --abi all \
  --ndk /path/to/android-ndk \
  --qemu-target arm-linux-user,aarch64-linux-user,x86_64-linux-user \
  --skip-adb
```

默认输出位置：

- 依赖安装前缀：`out/prefixes/android-<abi>`
- GLib 构建目录：`out/build/glib-<abi>`
- QEMU 构建目录：`out/build/qemu-user-<abi>`
- 打包产物目录：`dist/android-<abi>`
- `qemu-*`：`dist/android-<abi>/qemu-*`
- 设备侧依赖库：`dist/android-<abi>/lib`
- guest 测试程序：`out/guest/aarch64-linux/hello-aarch64-linux`

## 分步构建

先导出 NDK 路径：

```sh
export NDK=/path/to/android-ndk
```

先构建 Android 版依赖和 GLib：

```sh
cd /path/to/android_qemu
rtk bash android/scripts/build-glib.sh
```

再构建打过 patch 的 QEMU：

```sh
cd /path/to/android_qemu
rtk bash android/scripts/build-qemu-user.sh
```

如果只想跑 `configure`：

```sh
cd /path/to/android_qemu
CONFIGURE_ONLY=1 rtk bash android/scripts/build-qemu-user.sh
```

## 设备验证

先生成最小 guest：

```sh
cd /path/to/android_qemu
rtk bash android/scripts/build-aarch64-guest.sh
```

然后把宿主二进制和宿主库推到设备上验证：

```sh
cd /path/to/android_qemu
rtk bash android/scripts/adb-run-android-qemu-user.sh \
  --qemu dist/android-x86_64/qemu-aarch64 \
  --libdir dist/android-x86_64/lib \
  --guest out/guest/aarch64-linux/hello-aarch64-linux \
  --serial <adb-serial>
```

## 恢复到干净状态

如果想撤销已经应用到 `third_party/qemu` 的 patch，并清理本地构建结果：

```sh
cd /path/to/android_qemu
rtk bash android/scripts/reset-worktree.sh
```

如果还要连同 `third_party/qemu`、`third_party/glib` 里的意外本地修改一起丢弃：

```sh
cd /path/to/android_qemu
rtk bash android/scripts/reset-worktree.sh --hard
```

## 设计说明

### 1. 为什么还保留 QEMU patch

原项目里真正的 Android/Bionic 兼容修改都集中在 QEMU 源码本身。这部分在本仓库里被整理为：

- `android/patches/qemu-android-user.patch`

构建前通过 `android/scripts/apply-qemu-patches.sh` 应用到
`third_party/qemu`。

### 2. 为什么额外放了这些 QEMU subproject 依赖

QEMU 如果加 `--disable-download`，会要求 subproject 内容已经在源码树里就绪。

- `dtc`：当前最小链路仍然使用 QEMU internal `libfdt`
- `keycodemapdb`：QEMU `configure` 用它作为“subprojects 已存在”的检查哨兵
- `berkeley-softfloat-3`、`berkeley-testfloat-3`：当前 QEMU 版本的 `tests/fp` 子目录会引用它们

脚本会把它们以符号链接方式接到 `third_party/qemu/subprojects/` 下，
从而禁止在线下载，同时不修改上游 QEMU 提交历史。

### 3. GLib 依赖为什么单独构建

上游 GLib 默认会通过 Meson wrap 下载 `pcre2`、`libffi`、`zlib`、`proxy-libintl`。
这里改成：

- 这些依赖本身也用 git submodule 固定版本
- 先单独交叉构建并安装到同一个 Android 前缀
- GLib 再通过 `pkg-config` 从该前缀解析依赖
- `meson setup` 使用 `--wrap-mode=nodownload`，确保不走在线下载

### 4. 已知约束

- 当前仅实现并验证 `aarch64-linux-user`
- `libffi` 上游 git tag 不带生成后的 `configure`，首次构建会在
  `third_party/libffi` 里执行 `autoreconf -i`
- `third_party/qemu` 在应用 patch 后会是 dirty worktree，这属于预期行为
