# Everflow Typst exam workspace

独立静态入口 /typst/，不修改 Aldine 或 BusyTeX。依赖 @jsfi/typst-wasm 0.1.0（Typst 0.15.1）和 exam-zh-next 0.1.0（MIT / MIT-0）。原始模板：https://typst.app/universe/package/exam-zh-next/ 。第三方许可随 npm 包与模板归档发布；CJK 字体附许可证。

运行 bash scripts/build-typst-browser.sh 生成同源编译资源和两个真实 PDF 的 Node 冒烟测试。通过后由 Pages 上传。使用本地 HTTP 服务打开 /typst/，不支持 file://。用户源文件仅存在浏览器，编译 Worker 不发送源码。

第一阶段仅支持单个 .typ 文件、学生/教师版、PDF 下载和预览、本地保存；未实现多文件工程、任意 Universe 包、Everflow LaTeX 转换、Aldine 编辑器内引擎切换。浏览器兼容性（尤其 iOS 内存和 PDF iframe）需另行测试。WASM 依赖较新，应先审核供应链及许可证；构建下载失败则应阻止部署，而非显示虚假成功。

## 原模板保护约定

原有 LaTeX 模板、题库数据、Aldine/BusyTeX 源码、已有工程及 IndexedDB 键均不修改。Typst 作为独立引擎，采用单独的 /typst/ 路由和存储键。原模板的外观及功能以后通过独立 .typ 适配层重建，不直接替换或覆盖 .tex/.cls/.sty；没有原版样张逐页对照验证前，不声称两种引擎排版一致。
