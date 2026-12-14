# tools 说明

`makepri.exe` 是 Microsoft Windows SDK 自带的资源索引工具，受 Microsoft 许可约束，**本项目不再分发**。

## 获取方式

1. 安装 Windows SDK（Visual Studio Installer 中勾选「Windows 10/11 SDK」或单独下载 SDK 安装包）。
2. 安装后 `makepri.exe` 通常位于：

   ```text
   C:\Program Files (x86)\Windows Kits\10\bin\<SDK 版本>\x64\makepri.exe
   ```

3. `build-src\build.ps1` 与 `extract-official.ps1` 会自动在 `Windows Kits\10\bin` 下查找最新版本的 `x64\makepri.exe`，也可以用 `-MakePri` 显式指定：

   ```powershell
   .\build-src\build.ps1 -MakePri "C:\Program Files (x86)\Windows Kits\10\bin\10.0.26100.0\x64\makepri.exe"
   ```

本项目的构建与验证使用 Windows SDK 10.0.28000.0 x64 中的 `makepri.exe`；其他版本生成的 PRI 二进制格式可能不同，建议使用该版本或自行验证构建结果。
