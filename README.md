# android_qemu

Android `qemu-user` superproject.

这个仓库把上游依赖统一放到 `third_party/` 并通过 git submodule 固定版本，
本地新增脚本、patch 和测试都放在 `android/`，避免把自定义逻辑直接混进上游源码树。

## 初始化

```sh
rtk git submodule update --init --recursive
```

## 如何编译

先准备 Android NDK，并初始化子模块：

```sh
rtk git submodule update --init --recursive
export NDK=/path/to/android-ndk
```

编译单个宿主 ABI，并默认打包到 `dist/android-x86_64/`：

```sh
rtk bash android/scripts/build-all.sh \
  --abi x86_64 \
  --ndk "${NDK}" \
  --qemu-target aarch64-linux-user
```

如果要一次编译两个 Android 宿主 ABI，并同时产出多个 `qemu-user` 前端：

```sh
rtk bash android/scripts/build-all.sh \
  --abi all \
  --ndk "${NDK}" \
  --qemu-target arm-linux-user,aarch64-linux-user,x86_64-linux-user \
  --skip-adb
```

默认输出：

- 构建中间产物在 `out/`
- 可分发产物在 `dist/android-<abi>/`
- 每个 `dist/android-<abi>/` 下包含 `qemu-*` 和 `lib/`

如果只想分步执行：

```sh
rtk bash android/scripts/build-glib.sh
rtk bash android/scripts/build-qemu-user.sh
```

## 如何恢复到干净状态

如果已经给 `third_party/qemu` 打过 patch，或者已经生成了 `out/`、`dist/`，想重新开始一轮干净构建：

```sh
rtk bash android/scripts/reset-worktree.sh
```

这个脚本会：

- 反向撤销 `android/patches/*.patch` 已应用到 `third_party/qemu` 的改动
- 删除脚本生成的 subproject 符号链接
- 删除 `out/` 和 `dist/`

如果你还希望一并丢弃 `third_party/qemu` 和 `third_party/glib` 里的意外本地修改，可以使用：

```sh
rtk bash android/scripts/reset-worktree.sh --hard
```

如果只想撤销 patch，但保留构建结果：

```sh
rtk bash android/scripts/reset-worktree.sh --keep-out --keep-dist
```

更详细的构建、patch 应用和设备验证说明见 [android/README.md](android/README.md)。
