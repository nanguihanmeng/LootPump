# Loot Pump Pro Max Ultra

《饥荒联机版》的 Loot Pump 维护项目。把拾物泵放在物品和容器附近，开泵后即可收纳地面物品。`LootPump` 是 GitHub 仓库名，`Loot Pump Pro Max Ultra` 是修订版预定的工坊标题，`Loot Pump` 是游戏模组列表中的名称。

## 本地使用

将所需评审分支作为本地模组放到《饥荒联机版》的 `mods` 目录。在独立测试世界启用，进入世界后制作拾物泵。原版和修订版共用同一个预制体，同一世界只启用其中之一。

配方需要由炼金引擎解锁，材料为 1 个齿轮、1 个旋转的风扇和 2 个电子元件。

- **只收纳箱内已有物品**默认关闭。先放入一件样品，泵才会向该容器存入同种物品。取走最后一件样品后，停止向该容器投递。
- 两组排除开关默认关闭。可以分别排除螨地爬、薇机人和称手遥控器，以及猪皮、生高脚鸟蛋和芝士蛋糕（粉末蛋糕）。

## 来源与贡献

原版工坊条目为 Loot Pump（ID `2208128427`）。工坊页面列名为 Gleenus、Ako 和 Catherine，原版 `modinfo.lua` 署名为 Gleenus、Catherine 和 Jess。 [原版工坊](https://steamcommunity.com/sharedfiles/filedetails/?id=2208128427) · [非商业许可与版权归属](LICENSE) · [贡献指南](CONTRIBUTING.md)

## 离线复验

在仓库根目录用 Lua 5.1 执行 `lua tests/stack_rollback.lua`，核对投递前目标检查和分堆失败后的数量。

`lua tests/routing.lua` 核对保鲜、农机可用性、容量和零延迟播出种子的保护。

`python tests/build_placer_animations.py` 从原版提交重建动画并比对现有 ZIP。用 `--source` 指定原版 ZIP，可在浅克隆中复验。加 `--write` 才会写出成品。
