# 落地订单白板

2026-12-07根据用户提供的02-85.jpg，用Blender 5.3.0 CLI制作并通过用户验收。银色边框、黑色粉末喷涂支架、侧面旋钮、两根横撑和四组双轮脚轮；尺寸按照片比例估计，不作为原产品实测尺寸。原参考图不作为材质或外部依赖。

## 文件

| 文件 | 用途 |
| --- | --- |
| [mobile-whiteboard.blend](../../../Assets/Props/mobile-whiteboard.blend) | 可编辑独立源模型，含独立资产与预览布光集合 |
| [mobile-whiteboard.glb](../../../Assets/Props/mobile-whiteboard.glb) | 仅模型、层级、UV与6种材质，不导出预览相机、灯光和地面 |
| [mobile-whiteboard.glb.import](../../../Assets/Props/mobile-whiteboard.glb.import) | Godot导入配置，随GLB保留 |
| [build_mobile_whiteboard.py](../../../Tools/build_mobile_whiteboard.py) | 重建、几何核对、GLB导出和四视角预览 |
| [整体预览](mobile-whiteboard-overview.png) | 最终Blender原生渲染 |
| [旋钮细节](mobile-whiteboard-knob.png) | 轴套、支架封口与手调旋钮 |
| [厨房实际摆放](../../scenes/kitchen-game/step38-whiteboard-kitchen.png) | Godot F5原生画面，双面订单内容由运行界面接入 |

## 几何与层级

模型以米为单位，原点在地面中央；Blender Z向上、−Y为正面，导出Godot后Y向上、+Z为正面。板面外框1.20×0.72米，整体宽1.354米、深约0.487米、高1.475米。34个网格、27060个三角面、6种PBR材质；实体部分检查闭合、正体积、非退化面及单位缩放，书写面为有明确正反法线的独立平面。

- `Mobile_Whiteboard`：资产根节点和地面原点。
- `Board_Pivot`：距地1.115米、沿局部X的侧轴中心，组织板体、铝框、角盖和书写面。
- `Writing_Surface_Front`／`Back`：各1.172×0.692米，独立0～1 UV且从各自外侧观看正向；材质槽0可替换显示内容。
- `Stand_Assembly`与`Caster_01`～`04`：支架、轴套、旋钮与四组脚轮；未制作转动动画或运行时推移玩法。

## 场景接入

[Godot布局](../../../Scenes/kitchen-demo.tscn)中的`Models/OrderWhiteboard`位于(1.95,0,0.45)，Y旋转−90°，在沥水架右侧朝向操作区。对应Blender总场景位置(1.95,−0.45,0)、Z旋转−90°；[Blender总场景](../../../Assets/Scenes/kitchen-demo.blend)、[Blender组装器](../../../Tools/build_kitchen_scene.py)和[Godot组装器](../../../Tools/build_kitchen_demo.gd)已同步，原墙上夹板不再实例化。

F5由[订单界面](../../../Scripts/UI/order_interface.gd)把1400×826视口纹理绑定到两个原书写面的独立材质，显示同一本单；F6保持空白。`blocks_player`使原三角面查询体同时加入行走阻挡层，保留支架开口，不创建额外粗盒。2米内实际首命中白板后E打开订单详情，Tab仍可全局查看。

## 重建与检查

在仓库根目录运行：

```powershell
& 'D:\Blender\blender.exe' --background --factory-startup --threads 8 --python-exit-code 1 --python Tools/build_mobile_whiteboard.py
& 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe' --headless --editor --path . --quit
```

生成器只覆盖独立白板blend／GLB和忽略的Temp/mobile-whiteboard预览，不改厨房或玩法文件。更改尺寸、层级或摆放时，另同步厨房总场景、两份组装器与运行绑定，保护手工玩法入口。

本次完成Blender四视角渲染、GLB内容与Godot导入核对，厨房集成通过原生图形订单验证、行走阻挡／通道及当前编辑器F5检查。用户于2026-12-07验收；测试与范围见[progress.md](../../memory-bank/progress.md)，性能与第二台机器仍按后续计划验证。
