# 来源与授权说明

## 素材来源

本包全部内容为**原创构造的合成素材**，从零构建：

- 任务说明（`task.md`）、初始应用（`workspace/`）、参考解（`solution/`）、verifier（`verifier/verify.rb`）均为原创编写，未复制任何真实项目代码
- 业务数据全部合成：用户为虚构姓名（Ada Admin / Ana Analyst / Vic Viewer），订单由确定性伪随机生成器（种子 42）生成，客户名为 `Customer-001` 形式编号
- 不含真实生产数据、有效凭证、个人隐私或第三方受限内容；包内不含任何密钥文件（`config/master.key`、运行时 `tmp/local_secret.txt` 均已排除，`config/credentials.yml.enc` 为 Rails 生成的加密空凭证，无 master.key 不可解密）；`X-User-Id` 仅为本地演示鉴权存根

## 开源依赖

应用骨架由 Rails 官方生成器创建，运行时依赖如下（版本由 `Gemfile.lock` 锁定）：

| 依赖 | 用途 | 许可证 |
|---|---|---|
| Ruby 3.2.3 | 语言运行时 | Ruby License / BSD-2-Clause |
| Rails 7.1.6（含 Active Record、Active Job、Action Controller 等组件） | Web 框架 | MIT |
| sqlite3 gem | SQLite 数据库适配 | BSD-3-Clause |
| Puma | Web 服务器 | BSD-3-Clause |
| Bootsnap | 启动加速 | MIT |
| debug（仅开发/测试组） | 调试 | Ruby / BSD-2-Clause |

以上为主要依赖；全部 gem（含传递依赖）逐项清单见下。均为公开开源项目，来源为 rubygems.org 官方分发；本包未修改这些依赖的源码。


### 全部 gem 许可证清单（Gemfile.lock，共 70 个）

| gem | 版本 | 许可证 |
|---|---|---|
| actioncable | 7.1.6 | MIT |
| actionmailbox | 7.1.6 | MIT |
| actionmailer | 7.1.6 | MIT |
| actionpack | 7.1.6 | MIT |
| actiontext | 7.1.6 | MIT |
| actionview | 7.1.6 | MIT |
| activejob | 7.1.6 | MIT |
| activemodel | 7.1.6 | MIT |
| activerecord | 7.1.6 | MIT |
| activestorage | 7.1.6 | MIT |
| activesupport | 7.1.6 | MIT |
| base64 | 0.3.0 | Ruby, BSD-2-Clause |
| benchmark | 0.5.0 | Ruby, BSD-2-Clause |
| bigdecimal | 4.1.4 | Ruby, BSD-2-Clause |
| bootsnap | 1.27.1 | MIT |
| builder | 3.3.0 | MIT |
| cgi | 0.5.2 | Ruby, BSD-2-Clause |
| concurrent-ruby | 1.3.8 | MIT |
| connection_pool | 3.0.3 | MIT |
| crass | 1.0.10 | MIT |
| date | 3.7.1 | Ruby, BSD-2-Clause |
| debug | 1.13.3 | Ruby, BSD-2-Clause |
| drb | 2.3.2 | Ruby, BSD-2-Clause |
| erb | 6.1.0 | Ruby, BSD-2-Clause |
| erubi | 1.13.1 | MIT |
| globalid | 1.5.0 | MIT |
| i18n | 1.15.2 | MIT |
| io-console | 0.9.6 | Ruby, BSD-2-Clause |
| irb | 1.19.0 | Ruby, BSD-2-Clause |
| logger | 1.7.0 | Ruby, BSD-2-Clause |
| loofah | 2.25.3 | MIT |
| mail | 2.9.1 | MIT |
| marcel | 1.2.1 | MIT, Apache-2.0 |
| mini_mime | 1.1.5 | MIT |
| minitest | 6.1.0 | MIT |
| msgpack | 1.8.8 | Apache-2.0 |
| mutex_m | 0.3.0 | Ruby, BSD-2-Clause |
| net-imap | 0.6.10 | Ruby, BSD-2-Clause |
| net-pop | 0.1.2 | Ruby, BSD-2-Clause |
| net-protocol | 0.4.0 | Ruby, BSD-2-Clause |
| net-smtp | 0.5.2 | Ruby, BSD-2-Clause |
| nio4r | 2.8.1 | MIT, BSD-2-Clause |
| nokogiri | 1.19.8 | MIT |
| pp | 0.6.4 | Ruby, BSD-2-Clause |
| prettyprint | 0.2.1 | Ruby, BSD-2-Clause |
| prism | 2.3.0 | MIT |
| puma | 8.2.1 | BSD-3-Clause |
| racc | 1.8.1 | Ruby, BSD-2-Clause |
| rack | 3.2.9 | MIT |
| rack-session | 2.1.2 | MIT |
| rack-test | 2.3.0 | MIT |
| rackup | 2.3.1 | MIT |
| rails | 7.1.6 | MIT |
| rails-dom-testing | 2.3.0 | MIT |
| rails-html-sanitizer | 1.7.2 | MIT |
| railties | 7.1.6 | MIT |
| rake | 13.4.2 | MIT |
| rbs | 4.1.3 | BSD-2-Clause, Ruby |
| rdoc | 8.2.0 | Ruby, GPL-2.0-only |
| reline | 0.8.0 | Ruby |
| securerandom | 0.4.1 | Ruby, BSD-2-Clause |
| sqlite3 | 2.11.0 | BSD-3-Clause |
| thor | 1.5.0 | MIT |
| timeout | 0.6.1 | Ruby, BSD-2-Clause |
| tsort | 0.2.0 | Ruby, BSD-2-Clause |
| tzinfo | 2.0.6 | MIT |
| tzinfo-data | 1.2026.6 | MIT |
| websocket-driver | 0.9.2 | Apache-2.0 |
| websocket-extensions | 0.3.0 | Apache-2.0 |
| zeitwerk | 2.8.4 | MIT |

注：清单与 `Gemfile.lock` 的 specs 独立 gem 数对齐（70 个，含多平台新增的 tzinfo-data）；`BUNDLED WITH` 的 bundler 2.4.19 不是 specs 中的 gem，未列入清单。nokogiri 内置 libxml2 / libxslt（均为 MIT 许可证）；rdoc 为 Ruby/GPL-2.0-only 双许可证，可按 Ruby 许可证使用；debug 许可证以 gemspec 为准（Ruby/BSD-2-Clause）。
## 授权范围

本包原创部分（任务说明、初始 workspace、参考解、verifier 及合成数据）的授权**覆盖 AI 模型训练与评测，并允许改写加工**。开源依赖部分遵循各自许可证（见上表）。
