# 折纸林径 · Paper Trail

**一款面向耳电脑机接口交互场景设计的 3D 纸雕风格跑酷游戏。** 玩家通过左右动作切换跑道，使用确认动作与游戏交互，穿越不同地貌、选择冒险路线并进入新的周目。项目基于 Godot 和 GDScript 开发，支持独立键盘游玩，同时提供 Android 宿主应用的动作接入接口。

![折纸林径跑酷、路线选择与飞渡实机演示](docs/images/gameplay.gif)

## 项目亮点

- **程序化纸雕美术** — 利用 `SurfaceTool` 构建带厚度的纸片、折面和分层几何体，通过统一的纸张材质和低多边形造型实现村庄、植被、角色、宠物与大型地貌的风格一致性。
- **可复现的双路线地图** — 固定地图骨架结合种子驱动的场景装饰、障碍和拾取物分布。关卡按路段动态构建与回收，森林中可选择雪山路线或火山路线。
- **面向三动作输入的交互设计** — 将左右看、咬牙映射为游戏动作，采用集中式扫描菜单、翻越提示和购买／使用道具的二次确认，减少复杂的菜单操作。
- **具有约束的障碍生成** — 根据奔跑速度、障碍占用跑道及换道所需时间计算间隔，同时为火源、水源和翅膀保留可达的拾取路线。
- **完整的游戏循环** — 五种难度、金币和商店、三种技能道具、五种飞行宠物、历史纪录、暂停续玩，以及带有速度递增的多周目机制。
- **独立运行与宿主接入** — 游戏无需外部设备即可通过键盘体验。接入 Android 宿主后，可通过同一动作接口接收识别事件、同步扫描设置和处理连接状态。

## 场景展示

以下均为项目中由 Godot 实时渲染的截图。

| 村庄 | 沼泽 |
| :---: | :---: |
| ![村庄](docs/images/village.png) | ![沼泽](docs/images/marsh.png) |
| **小镇** | **雪山** |
| ![小镇](docs/images/town.png) | ![雪山](docs/images/snow.png) |
| **岩浆湖** | **星空** |
| ![岩岛飞渡](docs/images/lava-islands.png) | ![星空](docs/images/stars.png) |
| **浴火重生** | **森林路线选择** |
| ![浴火重生](docs/images/rebirth.png) | ![森林分叉](docs/images/fork.png) |
| **主菜单** | **宠物商店** |
| ![主菜单](docs/images/home.png) | ![宠物预览](docs/images/pet-shop.png) |

## 玩法与路线

共同路线为村庄 → 沼泽 → 小镇 → 森林。在森林中，玩家可以选择两个方向继续冒险。

| 雪山路线 | 火山路线 |
| --- | --- |
| 雪山关口 → 雪山 → 浮空遗迹 → 星空 | 灰烬山口 → 熔岩台地 → 岩浆湖 → 浴火重生 |
| 寒冷值逐渐累积，拾取火源降低寒冷值 | 炎热值逐渐累积，拾取水源降低炎热值 |
| 收集翅膀，在岛屿边缘自动飞渡 | 收集翅膀，跨越岩浆中的岩岛间隙 |

穿过星空终点或浴火重生的火焰后，玩家回到村庄开启下一周目，累计里程、血量和本局金币继续计算，后续周目提升奔跑速度。

普通障碍可以通过换道躲避。横跨三条跑道的特殊障碍需要根据屏幕中出现的动作提示翻越。护盾、吸金石和竹蜻蜓为玩家提供不同的辅助效果，金币可用于购买道具及宠物。

## 快速开始

### 运行环境

- Godot **4.7**（开发与验证使用 4.7.1）
- GDScript，Mobile 渲染器
- Windows 独立运行已验证，Android 使用 PCK 资源包接入宿主应用

下载或克隆仓库后，在 Godot 项目管理器中导入根目录的 `project.godot`，按 **F5** 启动。

```bash
git clone https://github.com/WoodenCatter/forest-runner.git
cd forest-runner
```

也可以使用 Godot 命令行运行项目（假设 `godot` 已加入 PATH）。

```bash
godot --path .
```

### 键盘与设备操作

| 键盘 | 设备动作 | 跑酷时 | 菜单时 |
| --- | --- | --- | --- |
| ← | 左看 | 向左换道 | 改变扫描方向 |
| → | 右看 | 向右换道 | 改变扫描方向 |
| Space / Enter | 咬牙 | 暂停／按提示交互 | 确认当前高亮项 |

独立运行默认采用自动扫描菜单，可等待目标按钮高亮后再确认，也可用鼠标点击当前高亮按钮。宿主应用可以提供扫描间隔与操作模式设置。游戏中遇到森林分叉或翻越障碍时，按屏幕提示执行对应动作。

### 配置参数

| 参数 | 位置 | 当前默认值 |
| --- | --- | --- |
| 首周目基础跑速 | [`run_model.gd`](game/run_model.gd) — `SPEED` | 10 米/秒 |
| 基础障碍间距 | [`run_model.gd`](game/run_model.gd) — `OBSTACLE_SPACING` | 36 米 |
| 周目速度增量 | [`run_model.gd`](game/run_model.gd) — `LAP_SPEED_STEP` | 8% |
| 主菜单演示跑速 | [`paper_home_demo.gd`](game/paper_home_demo.gd) — `RUN_SPEED` | 5.5 米/秒 |

实际障碍间隔还考虑前后障碍的尺寸、连续换道需求和特殊地形的留白。

## 技术结构

```text
forest-runner/
├── project.godot
├── main.tscn
├── game/                  # 玩法、3D 场景、角色、UI 和输入适配
│   ├── main.gd            # 游戏状态、菜单、道具交易与存档协调
│   ├── run_model.gd       # 距离推进、碰撞、道具及障碍调度
│   ├── paper_route.gd     # 路线、地形与分支
│   ├── paper_brush.gd     # 纸片几何构建
│   ├── paper_world.gd     # 场景路块管理
│   ├── paper_session_world.gd
│   ├── paper_hud.gd
│   ├── scan_menu.gd
│   ├── action_input.gd    # 键盘与宿主动作入口
│   └── save_store.gd      # 本地存档
├── assets/                # 字体、图标与着色器
├── docs/images/           # 游戏展示截图
├── tests/                 # 关卡布局回归检查
└── export_presets.cfg
```

### 架构设计

- **逻辑和表现分离**。纯 GDScript 的 `RunModel` 管理跑道、碰撞、随机生成及游戏状态，场景层根据该状态更新 3D 模型与界面，使关卡规则可以脱离渲染器进行测试。
- **统一动作入口**。`action_input.gd` 将键盘和宿主的动作事件映射到相同的游戏逻辑，使用事件 ID 去重，并按照宿主输入代次丢弃恢复前的陈旧事件。设备断连以及应用失去焦点时可以暂停游戏。
- **存档一致性**。金币、库存、宠物、纪录与当前局进度统一写入本地 profile，使用 SHA-256 校验和、临时文件与有效备份支持保存验证及损坏恢复。

### 回归验证

运行以下无界面检查，验证 64 个随机种子、两条路线、两种难度与两个周目组合而成的 **512 组地图布局**。检查包含障碍间距、金币和道具位置、关键补给的可达性、关卡序列化恢复及真实拾取逻辑。

```bash
godot --headless --path . --script tests/route_layout_check.gd
```

## Android 宿主接入

项目提供名为 `Android PCK` 的 Godot 导出预设。使用编辑器导出 Pack/ZIP，或通过命令行生成资源包。

```bash
godot --headless --path . --export-pack "Android PCK" PaperTrail.pck
```

Android 宿主应用负责耳电信号采集与动作识别，游戏通过 `InputDsGameBridge` singleton 接收 `classification_received` 信号。事件包含 `action` 与 `event_id`，支持的动作是 `look_left`、`look_right` 和 `clench`。接口还支持宿主扫描设置、设备断连、输入代次与返回宿主。

该资源包用于集成游戏场景与逻辑，宿主应用中的设备接入和识别模型属于独立组件。

## 资源与鸣谢

- 纸雕美术的设计参考 [papercraft](https://github.com/xikhar/papercraft)，项目中的场景几何与角色由 GDScript 实现。
- 中文字体使用 [霞鹜文楷屏幕阅读版](https://github.com/lxgw/LxgwWenKai-Screen)，遵循 SIL Open Font License 1.1。完整许可证与来源见 [字体资源说明](assets/fonts/README.md)。
