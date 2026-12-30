# Loot Pump Pro Max Ultra

《饥荒联机版》的 Loot Pump 维护项目。把拾物泵放在物品和容器附近，开泵后即可收纳地面物品。`LootPump` 是 GitHub 仓库名，`Loot Pump Pro Max Ultra` 是修订版预定的工坊标题，`Loot Pump` 是游戏模组列表中的名称。

## 本地使用

将所需评审分支作为本地模组放到《饥荒联机版》的 `mods` 目录。在独立测试世界启用，进入世界后制作拾物泵。原版和修订版共用同一个预制体，同一世界只启用其中之一。

配方需要由炼金引擎解锁，材料为 1 个齿轮、1 个旋转的风扇和 2 个电子元件。

## 常用世界设置

- 地面物品掉落后默认等待 1 秒，开泵 1 秒后进行首扫，随后默认每 0.5 秒扫描一次。可分别调整掉落等待和扫描间隔。
- 拾取与投递分区默认关闭。打开后，内圈拾取，内外圈之间投递。内圈默认为外圈半径的 50%。
- 默认收纳整堆，按容器可用容量入箱。满箱接力默认关闭。开启后，泵可每次向满箱旁投一件普通物品，供另一台泵接力。
- 与 Farm Automat 联用时，肥料和作物种子默认分别送往施肥机和播种机。对应机型未加载或关闭该项分流时，肥料进入普通分类，种子进入食物分类。机型已加载但附近没有合格目标或目标均已满时，对应物品留在地上。食物只进保鲜容器，盐盒优先，其次冰箱。 [Farm Automat](https://steamcommunity.com/sharedfiles/filedetails/?id=3680319852)
- 支持游戏原生的吹箭、火焰吹箭、催眠吹箭和雷电吹箭。经收纳后取出，仍使用原生的发射和消耗机制。
- 世界里的物品名和制作说明默认英文，也可选择简体中文，重新加载世界后生效。英文的物品名为 `Loot Pump`，简体中文为「拾物泵」。模组菜单跟随游戏界面语言。

## 来源与贡献

原版工坊条目为 Loot Pump（ID `2208128427`）。工坊页面列名为 Gleenus、Ako 和 Catherine，原版 `modinfo.lua` 署名为 Gleenus、Catherine 和 Jess。 [原版工坊](https://steamcommunity.com/sharedfiles/filedetails/?id=2208128427) · [非商业许可与版权归属](LICENSE) · [贡献指南](CONTRIBUTING.md)

## 离线复验

在仓库根目录用 Lua 5.1 执行 `lua tests/stack_rollback.lua`，核对投递前目标检查和分堆失败后的数量。

`lua tests/routing.lua` 核对保鲜、农机可用性、容量和零延迟播出种子的保护。

`python tests/build_placer_animations.py` 从原版提交重建动画并比对现有 ZIP。用 `--source` 指定原版 ZIP，可在浅克隆中复验。加 `--write` 才会写出成品。
