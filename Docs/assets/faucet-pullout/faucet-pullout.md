# 水龙头、抽拉喷头和把手

2026-11-13 开始制作，2026-11-16 使用 Blender 5.3.0 CLI 完成。沿用正式水槽的安装点，提供弯颈水龙头、可独立移动的喷头、右侧台面拨杆开关，以及归位和固定拉出两种软管展示形态。

## 交付文件

| 文件 | 用途 |
| --- | --- |
| [faucet-pullout.blend](../../../Assets/Kitchen/faucet-pullout.blend) | 可编辑的分件模型、UV、基础材质、定位点与软管形态键 |
| [faucet-pullout.glb](../../../Assets/Kitchen/faucet-pullout.glb) | Godot 导入资产，仅含本轮模型、节点和软管变形数据 |
| [build_faucet.py](../../../Tools/build_faucet.py) | 建模、几何检查、导出和预览脚本 |
| [龙头全貌](faucet-pullout-overview.png) | 弯管、喷头和独立把手的整体比例 |
| [喷嘴特写](faucet-nozzle-detail.png) | 侧面按钮、十八个出水小孔和中央收口圈 |
| [把手开启](faucet-handle-open.png) | 把手向玩家方向拨动后的姿态 |
| [归位玩家视角](faucet-docked-player.png) | 与正式水槽、台面和灰盒背景的配合 |
| [拉出清洁视角](faucet-pullout-clean.png) | 悬空喷头朝向近距离餐盘的固定展示姿态 |

## 尺寸与结构

| 部位 | 尺寸或做法 |
| --- | --- |
| 龙头高度 | 台面以上约 487.5 mm |
| 主底座 | 最大直径 82 mm，接触面位于根节点高度 |
| 弯颈管 | 外径 35 mm、内径 27 mm，有实际管壁和管腔 |
| 喷头外壳 | 最大直径 50 mm，独立于固定弯管和归位套圈 |
| 出水底片 | 直径 39 mm、厚 2 mm；十八个直径 2.3 mm 的小孔及一个中央孔，均为真实开孔 |
| 中央出水口 | 底片中央孔直径 13 mm，金属收口圈净口直径 12.6 mm |
| 喷头侧面按钮 | 14 × 6 × 32 mm，独立网格，预留朝 Blender 局部 +Y 的按压方向 |
| 抽拉软管 | 直径 9 mm；固定拉出展示形态的中心线长度约 1.079 m |
| 独立把手 | 底座直径 68 mm，中心在主底座右侧 145 mm |
| 把手转轴 | 高出台面 63 mm；握头顶端距转轴 122 mm |
| 把手角度 | 绕局部 X 轴由关闭 10° 转至开启 45°，向玩家方向拨动 |

模型共 **11,083 个源顶点、22,198 个三角形**，十八个网格、三个基础 PBR 材质。弯管和外壳使用缎面钢材质，装饰圈及接头更亮，软管、握头与按钮使用深灰橡胶材质。所有网格已展开 UV，无外部贴图依赖。

`.blend` 和 `.glb` 均以喷头归位、把手关闭、软管形态键为 0 的状态交付。喷头、拨杆与固定底座分开，可在后续接入时分别控制。

## 节点与安装

主要节点如下，固定金属件与密封圈省略部分子网格名称。

```text
Faucet_Assembly
├── Faucet_Base_Contact
├── Faucet_Base / Faucet_Neck / Spray_Dock_Collar
├── Spray_Dock
├── Spray_Inspection_Pose
├── Hose_Exit
├── Pullout_Hose
├── Spray_Head
│   ├── Hose_Attach
│   ├── Spray_Nozzle_Point
│   ├── Spray_Interaction
│   ├── Spray_Shell / Spray_Hose_Coupling
│   ├── Spray_Mode_Button
│   └── Spray_Outlet_Plate / Spray_Outlet_Rim / Spray_Aerator_Ring
└── Handle_Assembly
    ├── Handle_Base_Contact
    ├── Handle_Base / Handle_Valve_Body / Handle_Hinge
    └── Handle_Pivot
        ├── Handle_Lever
        ├── Handle_Grip
        └── Handle_Interaction
```

根原点位于主底座与台面的接触面中心。安装时，将 `Faucet_Assembly` 放在 Blender 世界坐标 **`(0.16, 0.32, 0.90)`** / Godot 世界坐标 **`(0.16, 0.90, -0.32)`**，保持单位缩放和默认朝向。这与[正式水槽](../sink-countertop/sink-countertop.md)的 `Faucet_Mount` 一致。

`Handle_Assembly` 相对根节点向右偏移 0.145 m，安装后与水槽的 `Faucet_Switch_Mount` 对齐，即 Blender 世界坐标 `(0.305, 0.32, 0.90)`。保持整个龙头组合的相对位置，无需再单独给把手添加安装偏移。弯管后侧在窗台所在高度与灰盒窗台前缘保留约 7.5 mm 的间距。

下表的局部坐标以各节点的父节点为基准，单位为米。Blender 至 Godot 的坐标映射为 `(x, z, -y)`。

| 节点 | Blender 局部坐标 / 用途 |
| --- | --- |
| `Spray_Dock` | 相对根节点 `(-0.28, -0.27, 0.30)`，喷头归位姿态 |
| `Spray_Inspection_Pose` | 相对根节点保存固定近距离展示的位置和旋转，与软管展示形态配套 |
| `Hose_Exit` | 相对根节点 `(-0.28, -0.27, 0.34)`，固定弯管内部的软管出口 |
| `Hose_Attach` | 相对喷头 `(0, 0, 0.009)`，跟随喷头移动的接管点 |
| `Spray_Nozzle_Point` | 相对喷头 `(0, 0, -0.085)`，水流起点；方向见下文 |
| `Spray_Interaction` | 相对喷头 `(0, -0.025, -0.04)`，拿取交互定位 |
| `Handle_Pivot` | 相对把手根节点 `(0, 0, 0.063)`，控制拨杆和握头，底座及阀体不随转 |
| `Handle_Interaction` | 相对把手转轴 `(0, 0, 0.110)`，随拨杆移动的交互定位 |

喷嘴定位点已旋转 180°，其 **Blender 局部 +Z / Godot 局部 +Y** 指向出水方向。读取节点的世界变换来取得方向；例如 Godot 中可使用 `Spray_Nozzle_Point.global_basis.y.normalized()`。归位时水流朝世界下方，喷头转动后该方向随之改变。默认安装位置下，喷嘴定位点位于 Blender 世界坐标 `(-0.12, 0.05, 1.115)`。

## 软管展示形态与接入范围

`Pullout_Hose` 带一个名为 `Pullout_Inspection` 的形态键。值为 0 时软管收在弯管内；值为 1 时使用预设曲线连接固定出口与近距离喷头。

在 Godot 中复现两种姿态时，`Spray_Head`、`Spray_Dock` 和 `Spray_Inspection_Pose` 应继续共用同一父节点：

- **固定拉出展示：** 将 `Spray_Head.transform` 设为 `Spray_Inspection_Pose.transform`，并把软管的 `Pullout_Inspection` 混合形状值设为 1。
- **归位：** 将 `Spray_Head.transform` 设为 `Spray_Dock.transform`，并把该混合形状值设为 0。

这是两个配套的静态展示姿态。当前没有任意目标位置的软管自动跟随，也没有完整的抽出、回收动画；不能仅移动喷头就期待软管自动更新。形态键在 0 与 1 之间的插值尚未作为连续动画验收。后续需要根据 `Hose_Exit`、`Hose_Attach` 和玩家操作范围在 Godot 中更新软管曲线，并处理长度及碰撞。

把手可通过设置 `Handle_Pivot.rotation_degrees.x` 在 10° 至 45° 之间转动。模型只提供部件、转轴与角度约定，未绑定水流状态。侧面按钮同样只提供独立模型及按压方向，模式切换、按压表现和交互判定待接入。

本次没有实现水流、冲洗判定、输入、碰撞、音效或完整玩法。近距离预览使用悬空喷头，不包含手部模型。游戏内需单独配置灯光和环境。

## 验证

- 检查十八个网格的闭合性、非退化面和朝外法线；用射线抽查底片中央孔及一个外围小孔保持畅通。
- 检查主底座与独立把手的安装点，喷头默认位置与归位节点一致。
- 在玩家相机下检查归位和固定拉出构图；拉出状态的喷嘴射线命中餐盘正面，喷嘴至盘面约 12.2 cm。
- 对固定拉出曲线逐段检查，软管中心线未穿过餐盘；此项不是完整软管体积碰撞或动态模拟验证。
- Godot 4.7.2 通过 `GLTFDocument` 成功读取并实例化 GLB，验证 31 个节点、18 个网格、22,198 个三角形、UV、法线、软管混合形状及喷头定位层级。
- 在 Godot 中验证把手由 10° 转至 45° 后握头朝玩家移动，底座保持固定；喷头移动至展示节点后，喷嘴方向随之更新。

`01_Faucet_Asset` 为正式资产集合，`90_Preview_Studio` 的相机、灯光和地面不进入 GLB。操作区预览临时加载了正式水槽和餐盘，其他背景仍使用灰盒；这些内容不包含在本轮龙头 GLB 中。原灰盒文件保持原样，正式操作区整体组装仍待进行。

## 重建

在项目根目录运行，会覆盖本组合的 `.blend`、`.glb` 和五张预览。脚本依赖已交付的灰盒、水槽和标准餐盘源文件，用它们生成集成预览。手动编辑模型后，应先保存编辑版本再重建。

```powershell
& 'D:\Blender\blender.exe' --background --factory-startup --python-exit-code 1 --python 'Tools/build_faucet.py'
```

## 可玩入口接入补充（2026-11-24）

上文仍描述原资产和固定展示姿态。第 10 步可玩入口现已使用 world_cleaning_tools.gd 包装实际 Spray_Head，移除旧头部环境形状并随原模型拿取；手位姿态单独设置，不复用餐盘方向。运行时以 16 段圆柱和实际 Hose_Exit／Hose_Attach 更新曲线，各段仅缩放局部 Y；已修正世界轴缩放导致的异常长条。归回恢复原模型软管。

## 普通模式操作补充（2026-11-26，已验收）

持喷头时普通模式可按住左键，对准中央准星第一处已放置餐具的真实命中，实际 Spray_Nozzle_Point 指向该点；保留左右手和视觉软管，松开回原手位，普通 E 按目标与空手情况拿取餐具或归回喷头。世界交互和距喷头原位均限制为 1.5 米，并检查工具目标空间与近裁剪。F 沉浸保留，沉浸旋转改为中键或 Q/E。尚无出水、龙头开关、完整软管长度或避障；本轮未修改原模型和生成器，预览见 [可玩入口说明](../../scenes/kitchen-game/kitchen-game.md)。

沉浸中喷头与海绵一样自由跟随光标，左键主动命中时从持有侧瞄准，F 才恢复搬运手位。现有检查证明管段连接与横截面正常，尚无长度限制、餐具／环境避障或真实供水，不把历史固定预览的无相交结果当作动态软管已验证。原 .blend、GLB 和生成器未修改。现行操作和预览见 [可玩入口说明](../../scenes/kitchen-game/kitchen-game.md)。

## 龙头开关接入补充（第 20 步，2026-11-30 已验收）

以上为各资产／工具阶段的历史范围。当前手工玩法入口使用 [faucet_switch.gd](../../../Scripts/Interaction/faucet_switch.gd) 包装原 Handle_Assembly，维持世界姿态；原 GLB、Blender 源文件与生成器未修改。固定底座和阀体不旋转，原 Handle_Pivot 的本地 X 在关闭 10°／开启 45°之间用 0.18 秒动作切换，反复新按下可改变方向。运行时删除旧环境快照里的全部把手形状，并同步原网格的真实三角面，避免开关转动后残留旧遮挡。

空手或普通搬运时，2 米内第一处真实命中为把手才显示“水龙头 · E 开启／关闭”；E 单次切换优先于工具归回，保留手中原物品，长按不重复。沉浸 E 仍旋转餐具，F 与暂停恢复保留开关状态，重新进入玩法初始关闭。Esc／失焦冻结未完成的把手动作，明确继续后完成。独立 F6 仍展示资产默认关闭姿态。

FAUCET_SWITCH_OK 无头／图形及 6 项相关回归、导入和启动通过。归档 [关闭](../../scenes/kitchen-game/step20-closed.png)、[开启](../../scenes/kitchen-game/step20-open.png)和[暂停](../../scenes/kitchen-game/step20-paused.png)画面；检查方法见 [进度记录](../../memory-bank/progress.md)。第 21 步才接入归位水流，当前无真实供水或去污，完整软管长度与避障仍待后续。

## 归位出水接入补充（第 21 步，2026-11-30 已验收）

以上保留资产及第 20 步以前的历史范围。当前由 [faucet_water.gd](../../../Scripts/Tools/faucet_water.gd) 读取 FaucetSwitch 的同一开关，原喷头在 home_parent 且完整世界姿态等于 home_pose 时才视为归位。开关开启则从原 Spray_Nozzle_Point 世界位置沿其 +Y 持续出水，拿起停止固定水，成功归回后按原开关恢复；失败归回不出固定水，开关不随拿取或 F 改变。

水流查询最长 1.5 米、掩码 13 并排除原喷头，截于首个真实表面；复用单水柱及落点水纹，不复制原模型。新增 [水流着色器](../../../Shaders/faucet_water.gdshader) 的动画由可暂停物理时钟推进，Esc／失焦冻结，明确继续后恢复。固定水流留在背景渲染层，F 沉浸时随环境模糊。水纹是落点表现，不是清洗泡沫。

FAUCET_WATER_OK 无头／图形、原生像素对照、4 项相关回归及导入启动通过。查看 [关闭](../../scenes/kitchen-game/step21-off.png)、[出水](../../scenes/kitchen-game/step21-on.png)、[归回恢复](../../scenes/kitchen-game/step21-returned-on.png)及[暂停](../../scenes/kitchen-game/step21-paused.png)。本步未修改 Blender／GLB／生成器；海绵润湿、手持喷水及去污分别按后续计划实施，软管完整长度与避障仍未实现。

## 归位水流的润湿查询（第22步，2026-11-30已验收）

当前水流在可见圆台上新增只查询的 Area3D（物理层7／64、掩码0，不监测重叠），停水时禁用查询层。瞄准水流使用世界首命中和2米范围，实际实体／G查询仍保留掩码13；它不会成为刚体障碍或放置落点。持海绵瞄准并按住左键后，原海绵经过空间检查进入水流，真实接触才记录湿润，水流截在海绵表面。原喷嘴、单水柱与水纹、暂停冻结及归位开关逻辑保留。

润湿由DishCarry取得有效意图和真实工具接触后设置同一ToolState.sponge_is_wet，FaucetWater不自动把偶然接触判为湿润。实现与预览见[海绵接入说明](../sponge-standard/sponge-standard.md)和[玩法入口](../../scenes/kitchen-game/kitchen-game.md)；第23步手持水流不启用润湿查询层。原模型、生成器和固定展示器未改。

## 手持喷水与有限软管（第23步，2026-11-30已验收）

运行时继续使用同一原Spray_Head／Spray_Nozzle_Point和开关、水柱／水纹。普通主动使用已放餐具，沉浸主动使用当前餐具；相机距喷头原位1.5米内、开水、有效接触、真实喷嘴到接触点首命中及可用软管曲线同时通过才出水。关水／超距／受阻提示原因；松键、离面、旋转、F停流，暂停冻结，恢复不续用旧左键。有效归回后按原开关恢复固定流，不复制喷头或水流。

动态软管由原Hose_Exit连接原Hose_Attach，16段圆柱仅缩放本地Y；候选曲线累计长度最多2米，以半径6.5 mm球沿真实显示段检查餐具避让。闲置／自由喷头超出长度时只收限喷头位置，不移动玩家；找不到有效避让路线时不能喷水。此为运行脚本约束，原模型的1.079米固定展示形态不变，完整环境碰撞与绳索动力学仍未实现。

沉浸时同一水柱／水纹、喷头及软管保持清晰，退出恢复原渲染层；持海绵的归位水流仍随背景模糊。HELD_SPRAYER_OK无头／图形、9项相关回归、导入及启动通过，画面见[普通双持喷水](../../scenes/kitchen-game/step23-world-two-hands.png)、[杯内](../../scenes/kitchen-game/step23-close-mug.png)和[归回](../../scenes/kitchen-game/step23-returned-docked.png)。原资产／生成器与F6未改，喷水不改变餐具清洁度。
