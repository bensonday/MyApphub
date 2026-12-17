# AppHub 上传

双击 `dist/AppHubUploader.app`，将 IPA 或 APK 拖进窗口，点击「上传」。窗口会调用仓库现有的 `cli/bin/apphub`，沿用 CLI 的管理 Token 和上传校验逻辑。代理默认开启，地址为 `http://127.0.0.1:12334`，可在窗口里关闭或修改。

首次构建：

```bash
cd cli/MacApp
./script/build_and_run.sh
```

如 `cli/bin/apphub` 不存在，先在 `cli` 目录运行 `make build`。本 App 必须保留在当前仓库的 `cli/MacApp` 目录，才能定位到 `cli/bin/apphub`。
