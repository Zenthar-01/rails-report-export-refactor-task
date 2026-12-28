# Rails 单体 · 报表模块重构迁移 — 任务包

一题完整的「重构迁移」开发任务：把 Rails 单体应用里同步生成的销售报表导出，迁移为后台任务异步生成，导出格式与权限保持不变，大报表不再阻塞/超时。

## 目录

| 路径 | 内容 |
|---|---|
| `task.md` | 任务说明：背景、目标、约束、完成定义、多轮反馈修改点、验收标准 |
| `workspace/` | 初始 Rails 应用（同步导出、大报表阻塞可复现、权限逻辑、合成种子数据） |
| `solution/` | 参考解完整应用（Active Job 后台生成 + 状态查询/下载接口） |
| `verifier/verify.rb` | 自动化验收脚本：初始 workspace 上失败，参考解上全部通过 |
| `provenance.md` | 来源与授权说明、开源依赖清单与许可证 |
| `verification.log` | 真实运行记录（环境版本、初始失败、参考解通过、服务器冒烟测试） |

## 环境

- Ruby 3.2.3、Rails 7.1.6、SQLite 3.45.1（构建与验证环境，见 `verification.log`）
- 依赖由各应用的 `Gemfile` / `Gemfile.lock` 锁定，无需外部服务（数据库为本地 SQLite，后台任务用 Rails 自带 async 适配器）

## 运行初始应用（复现问题）

```bash
cd workspace
bin/setup-app            # bundle install + db:prepare + db:seed
bin/rails server         # 默认 http://localhost:3000
curl -H "X-User-Id: 2" http://localhost:3000/reports/sales -o sales.csv   # 同步生成，3000 行约阻塞 3 秒+
```

种子数据：3 个用户（1=admin、2=analyst、3=viewer）、3000 条合成订单，确定性生成（随机种子 42）。

## 运行参考解

```bash
cd solution
bin/setup-app
bin/rails server
curl -X POST -H "X-User-Id: 2" http://localhost:3000/report_exports        # 202，立即返回
curl -H "X-User-Id: 2" http://localhost:3000/report_exports/1               # 轮询状态
curl -H "X-User-Id: 2" http://localhost:3000/report_exports/1/download -o sales.csv
```

## 运行 verifier

```bash
cd workspace && bin/rails db:prepare && bin/rails db:seed && bin/rails runner ../verifier/verify.rb   # 预期失败（exit 1）
cd ../solution && bin/rails db:prepare && bin/rails db:seed && bin/rails runner ../verifier/verify.rb # 预期 22/22 通过（exit 0）
```

verifier 校验真实行为：任务是否真入队、创建请求内未生成（防假异步）、状态流转含 processing（生成期间经状态接口轮询观测）/failed（通用注入生成失败）、CSV 与独立构造期望逐字节一致、权限拒绝（含状态查询越权）、新增订单能出现在新导出里（防硬编码）、旧同步接口不再阻塞。Job 经 ActiveJob 反序列化执行，传 AR 对象/关键字参数、改生成器签名、用 update_columns 改状态、导出模型改名或自建逐字节一致生成器的正确实现不误杀。

环境要求：Linux/macOS/Windows 均可，Ruby 3.2.3（Gemfile 锁定），`bin/setup-app` 为 bash 脚本（Windows 请用 Git Bash/WSL 或逐条执行其中命令）；Gemfile.lock 已含 x86_64-linux、x64-mingw-ucrt、arm64-darwin 等多平台。
