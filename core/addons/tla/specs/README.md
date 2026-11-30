# TLA+ 附加件（可选）

这是一个与业务无关的「有容量上限的资源池」骨架：请求、获得、释放、撤回，以及互斥与容量不变性。状态空间很小，几秒内应能跑完。

安装 [TLA+ tools](https://github.com/tlaplus/tlaplus/releases) 并确保 `tlc`、`tlc2` 或项目里的 `tools/tlc` 可用之后，`scripts/verify.sh` 会在发现 `*.tla` 与配套 `*.cfg` 时自动跑模型检查。规格可以放在 `spec/` 或 `specs/`（以及仓库里的其他目录）；项目里已有其中一个目录就沿用，不要并列建两套。

同一份模型可以配多份 cfg：`Foo.cfg` 会配对 `Foo.tla`，`FooFull.cfg`、`Foo.full.cfg`、`Foo-full.cfg` 也会。配对规则是「同一目录下，最长的 `.tla` 文件名前缀」。需要额外 TLC 参数时，在旁边放一份 sidecar，例如 `Foo.tlc-flags` 或 `FooFull.tlc-flags`，内容只允许白名单参数（常用的是 `-deadlock`）。verify 会给每次运行加上临时 `-metadir`，不会在仓库里留下 `states/`。

也可以手动执行：

```sh
tlc -config specs/ResourcePool.cfg specs/ResourcePool.tla
```

把常量与不变性改成你自己的关键流程，不要只保留这个示例。未开启 `.sstack/require-tlc` 时，工具未安装则 verify 会跳过这一步而不是失败。
