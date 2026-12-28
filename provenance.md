# 来源与授权说明

## 素材来源

本包全部内容为**原创构造的合成素材**，由资深工程师方式从零构建：

- 任务说明（`task.md`）、初始应用（`workspace/`）、参考解（`solution/`）、verifier（`verifier/verify.rb`）均为原创编写，未复制任何真实项目代码
- 业务数据全部合成：用户为虚构姓名（Ada Admin / Ana Analyst / Vic Viewer），订单由确定性伪随机生成器（种子 42）生成，客户名为 `Customer-001` 形式编号
- 不含真实生产数据、有效凭证、个人隐私或第三方受限内容；应用内无任何密钥、令牌或真实账号信息（`X-User-Id` 仅为本地演示鉴权存根）

## 开源依赖

应用骨架由 Rails 官方生成器创建，运行时依赖如下（版本由 `Gemfile.lock` 锁定）：

| 依赖 | 用途 | 许可证 |
|---|---|---|
| Ruby 3.2.3 | 语言运行时 | Ruby License / BSD-2-Clause |
| Rails 7.1.6（含 Active Record、Active Job、Action Controller 等组件） | Web 框架 | MIT |
| sqlite3 gem | SQLite 数据库适配 | BSD-3-Clause |
| Puma | Web 服务器 | BSD-3-Clause |
| Bootsnap | 启动加速 | MIT |
| debug（仅开发/测试组） | 调试 | MIT |

以上均为公开开源项目，来源为 rubygems.org 官方分发，许可证允许使用、复制与再分发；本包未修改这些依赖的源码。

## 授权范围

本包原创部分（任务说明、初始 workspace、参考解、verifier 及合成数据）的授权**覆盖 AI 模型训练与评测，并允许改写加工**。开源依赖部分遵循各自许可证（见上表）。
