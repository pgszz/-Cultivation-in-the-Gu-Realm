---
name: gudao-performance
description: 诊断与优化《蛊道修仙》Godot 4.3 的启动、掉帧、移动卡顿、地表查询、天气和绘制开销。使用同场景基线、真实窗口指标和行为回归判断改动。
---

# 蛊道性能优化

## 选可重复的场景

从[性能采样说明](../../../docs/development/开发检查清单.md#五域窗口采样)和 [PerformanceTests.gd](../../../godot/tests/PerformanceTests.gd) 确认当前预算。先录改前基线，改后复用相同参数。窗口保持前台，串行运行，记录分辨率、渲染器、CPU、GPU、驱动、垂直同步、帧率上限和采样时长。并行出图、失焦或切换设备的结果标为受干扰。

| 症状 | 从仓库根目录执行 | 先查什么 |
| --- | --- | --- |
| 选角到入场长 | `python -X utf8 tools/ai.py check perftest` | 对照日志中 WORLD 各阶段、冷帧和进入后的稳定帧，独立计算资源导入耗时 |
| 行走、缩放、跨区、航海卡顿 | `python -X utf8 tools/ai.py check 多场景` | 按场景看 P95、最长帧、绘制次数、块重建和滚轮后峰值 |
| 只有天气切换或暴雨时掉帧 | `python -X utf8 tools/ai.py check weatherperf` | 分开看晴昼、晴夜与五种恶劣天气，检查铺满视口的绘制和粒子 |
| 碰撞、小地图或块缓存 | `python -X utf8 tools/ai.py check worldquerytest rendertest` | 核对候选命中顺序、视野外变更、静止帧复用、读档恢复 |

## 判断改动是否值得保留

- 从慢场景找一个能被测量证伪的原因。怀疑每帧全表扫描时先量调用频率和候选数，怀疑绘制时对照可见对象、draws 与画面覆盖。单看节点数无法区分两者。
- 索引或缓存需覆盖生成、移动、破坏、修复、换层和读档的失效路径。核对碰撞边缘、迷雾、目标顺序和实机同地点截图。降低画质、删效果、改变模拟时间或削减采样不能证明同等画质提速。
- 用 `python -X utf8 tools/ai.py review 新批次 --before 旧批次` 对照同名场景。查完整配置、实际样本数、全画质、执行成功和预算达标四项。小幅变化或冷帧异常时重测相同场景，保留回退样本。给出受益场景、变差场景、瓶颈证据与验证范围。
- 测导入速度用同一 `--source-project` 分别跑 `tools/check_game.py --checks` 和带 `--reuse-imports` 的版本，对照 `ready_seconds` 及输入摘要。区分开发测试等待和玩家加载。
