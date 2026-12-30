---
name: gudao-game-feel
description: 调校《蛊道修仙》移动、攻击、架招、疾步、施蛊和单人对练的输入手感、反馈节奏与难度。适用于操作迟滞、打击感、攻防公平性和战斗平衡问题。
---

# 蛊道操作手感

按玩家的具体操作复现。区分没收到输入、条件阻止、结算延迟和反馈太晚。先看输入事件到起手、预警、有效帧、命中、收势、可再次操作的时间点，再决定改判定还是改表现。

## 分清三条路径

- [正式冒险](../../../godot/README.md#近战与反击) 经 Main 输入、Player、CombatFlow 和 CombatBalance。区分连续出拳的动作循环与命中连击。核对朝向、空挥、体力、伤势、被打断与重新输入。用 `combattest`、`balancetest`，涉及瞄准加 `limbtest`。
- [单人对练](../../../godot/README.md#演武场单人对练) 由 [DuelRules](../../../godot/scripts/actors/DuelRules.gd) 固定步判定。用 HZ 将 tick 换算为时间，再改窗口。验证换边、同拍命中、空挥、精准架招边界及倒地，不污染正式角色的费用、体力和技能槽。读 `dueltest` 的预设对局，脚本胜率仅代表这些打法。
- 催蛊从实例、快捷栏到 `cast_skill`，区分点按、按住、翻页、松开和失去焦点。喷射与对波看 StreamCombat、ElementJet、GuClash。检查真元扣除、命中与特效是否对应同一拍，覆盖 `multigutest`、`guvfxtest`。

用 `python -X utf8 tools/ai.py find basic_attack` 定位调用。每次只改变能验证假设的参数组，同一动作对照改前改后。测试窗口内、刚好边界、越界和中断；再换朝向或目标。权限、死亡、境界与资源约束沿用当前项目规则。自动输入可证明判定次序，主观手感要有实际试玩或清楚标明尚未体验。
