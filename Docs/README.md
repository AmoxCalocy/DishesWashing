# 《洗碗时光》文档导航

核心设计、实施计划、进度与架构文档保存在 `memory-bank/`；各模型的交付说明与预览图放在 `assets/` 对应文件夹中；已组装场景的说明与预览放在 `scenes/`；场景参考图放在 `references/`。

当前第1～41步及结算页锁定、柔和光照、中键双轴反转已验收，下一步为第42步首次教学。F5从主菜单开始，当前操作与新增预览见[可玩入口](scenes/kitchen-game/kitchen-game.md)，实际验证与用户确认见[开发进度](memory-bank/progress.md)。下方各步验证说明保留其历史范围，当前行为以上述入口、最新进度和架构为准。

## 核心文档

| 文档 | 内容 |
| --- | --- |
| [游戏设计文档](memory-bank/game-design-document.md) | 游戏目标、WASD 与鼠标视角、清洗流程和验收规则 |
| [技术栈](memory-bank/tech-stack.md) | 技术方案与制作流程 |
| [实施计划](memory-bank/implementation-plan.md) | 分步开发指令与每步验证条件 |
| [开发进度](memory-bank/progress.md) | 已完成工作、用户验收记录与当前进度 |
| [项目架构](memory-bank/architecture.md) | 当前文件职责、生成依赖与架构洞察 |
| [厨房资产计划](kitchen-asset-plan.md) | 建模优先级、交付进度与操作区灰盒说明 |

## 数据层验证

第31步附着泡沫已于2026-12-03通过用户验收：[泡沫专项](../Tools/verify_attached_foam.gd)验证原表面显示、固定区域上限、权重汇总、真实湿海绵擦动与中断保留。泡沫不计入污渍清洁度，本步喷水不冲净；第32步接定点冲泡沫。操作及实际结果见[可玩入口](scenes/kitchen-game/kitchen-game.md)和[开发进度](memory-bank/progress.md)。

追加可读性调整已接入：稀疏半透明小簇、大小气泡及受光细节、两态局部脏／净／未知反馈。[可读性专项](../Tools/verify_foam_readability.gd)通过真实擦洗检查满量泡沫下的观察空隙、污渍对比和提示清除；图形检查须串行运行。最新34份验证脚本、71个唯一GDScript UID、4个着色器UID和18个输入映射，用户已于2026-12-03确认验收通过。

沉浸海绵追加可见命中白点、同一可见表面8毫米范围的辅助命中和慢速鼠标计时修正；按住左键可从餐具外移入或离面再移回继续擦，静止与遮挡无进度。[海绵命中专项](../Tools/verify_sponge_aim.gd)检查真实首表面、两手盘杯、低频移动及中断；操作见[可玩入口](scenes/kitchen-game/kitchen-game.md)。

最新残渣清洗由易到难为洗洁精＋湿海绵、湿海绵、喷头，默认0.75／0.50／0.30量／秒；施液湿海绵清油渍保持0.50。实际施液资格只加速该件残渣，现有[擦油专项](../Tools/verify_oil_cleaning.gd)追加难度与隔离检查，详情见开发进度。

第31步及以上追加调整已于2026-12-03通过用户验收。代表图归档：[餐盘泡沫](scenes/kitchen-game/step31-plate-foam.png)、[杯内泡沫](scenes/kitchen-game/step31-mug-foam.png)、[局部仍脏](scenes/kitchen-game/step31-local-dirty.png)、[局部已净](scenes/kitchen-game/step31-local-clean.png)、[餐盘命中白点](scenes/kitchen-game/step31-plate-aim.png)及[杯内命中白点](scenes/kitchen-game/step31-mug-aim.png)。下一步为第32步定点冲泡沫。

第 3、4 步已通过用户验收。[独立状态验证脚本](../Tools/verify_runtime_state.gd)检查共享配置、运行数据隔离和新建状态初始值；[清洁度验证脚本](../Tools/verify_cleanliness.gd)检查加权结果、零污渍、上下限、泡沫独立及实际 95% 门槛。

[进度记录](memory-bank/progress.md)包含运行命令与验收来源，[架构说明](memory-bank/architecture.md)列出配置、状态、清洁度接口及验证文件职责。第25步已绑定独立生产清洁状态及显示，订单状态尚未接入。

## 输入与界面验证

第 5 步已通过用户验收。[输入验证脚本](../Tools/verify_game_input.gd)检查键鼠映射、上下文分派、准星和 GUI 事件消费；[可玩入口说明](scenes/kitchen-game/kitchen-game.md)记录 F5 准星、Esc 菜单、鼠标捕获与失焦检查。

## 行走与碰撞验证

第 6 步已通过用户验收。[行走验证脚本](../Tools/verify_player_movement.gd)加载真实可玩场景，检查安全出生、WASD、斜向速度、相机水平朝向、物理频率、模式限制和厨房碰撞。运行命令和结果来源见 [progress.md](memory-bank/progress.md)。

## 鼠标观察与右键放大验证

第 7 步及追加右键放大已通过用户验收。[鼠标观察验证脚本](../Tools/verify_mouse_look.gd)检查直接看向、水平转身、俯仰、边走边转、恢复捕获和旧展示器回归，并覆盖右键按住放大、松开及中断后复原。F5 中空手、只持工具或测试持瓶时右键临时放大；持餐具时不旋转或放大。第 16 步已统一两态中键旋转，沉浸另保留 Q/E；持瓶仍由脚本构造上下文。

## 盘杯与目标识别验证

第 8 步已通过用户验收。[盘杯验证脚本](../Tools/verify_dish_targeting.gd)检查独立身份、真实表面与法线、杯内和孔洞、架槽、托盘及水槽内腔、距离、遮挡和展示器隔离。F5 走近左侧托盘，准星分别显示“餐盘 1”“餐盘 2”“马克杯”；当前范围为 2 米，覆盖地面餐具，超距、遮挡、菜单和失焦后清除目标。文件职责与碰撞分层见 [架构说明](memory-bank/architecture.md)，命令与验收来源见 [进度记录](memory-bank/progress.md)。

## 托盘初始点与架位验证

第 9 步建立注册器，第 12 步按用户修正移除两个固定水槽位及标记。[正式布局](../Resources/Kitchen/kitchen-layout.tres)现为 3 个托盘初始点和 8 个架位，固定放置目标只保留沥水架。[槽位专项](../Tools/verify_kitchen_slots.gd)检查 11 项完整姿态、独立占用、实际承托与网格穿插、无水槽固定标记、施液意图及展示器隔离。水槽使用 G 物理松手，已移除预览，F6 原展示布置保持不变；G 物理松手及固定架位确认已于第 14 步验收，泵压仍待后续。

## 双持与沉浸操作验证

第 10 步及追加需求已通过用户验收。[搬运专项](../Tools/verify_dish_carry.gd)检查当前来源占用、原实例、安全位置、近裁剪和障碍；[双持专项](../Tools/verify_dual_wield.gd)检查左右手顺序、餐具加工具、F、中键与 Q/E、两工具自由移动及 E 归回。沉浸工具不自动吸附，按 F 才回固定手位；背景模糊已于第 17 步验收，第 14 步已改为 G 物理松手，归位／手持供水及软管长度／餐具避让已接入，实际去污和完整环境软管物理仍待后续。现行操作、图形预览和命令见 [可玩入口说明](scenes/kitchen-game/kitchen-game.md)。

第 15 步于 2026-11-27 通过用户验收。[F 切换专项](../Tools/verify_close_transition.gd)覆盖盘杯、两工具、左右手顺序与五组站位／朝向共 40 组往返，以及真实空间／路径、原实例／状态／视角保留、喷头范围、重复输入和进入／退出中断。F 返回须取得新的安全姿态，受阻保留沉浸，自由工具不挡住另一手返回。专项与 7 项相关回归、导入、默认启动和图形检查通过，成功标识 CLOSE_TRANSITION_OK；第 18 步起 Esc／失焦会冻结当前 F，明确继续后再完成原目的模式。

## 餐具旋转与滚轮验证

第 16 步及普通中键修正于 2026-11-27 通过用户验收。普通与沉浸统一用中键拖动旋转，普通只操作 1／2 当前餐具；沉浸 Q/E 保留。滚轮仅沉浸调距，每格 0.02 m，盘 0.40～0.56 m、杯 0.36～0.52 m，默认 0.45 m；旋转／调距检查真实空间与近裁剪，F 往返保留所选距离／角度，调整后需重新按左键使用工具。

[旋转与调距专项](../Tools/verify_dish_manipulation.gd)覆盖 8 组盘杯／工具／手位、正反面与杯内、倾斜工具接触、障碍、中断及 30／120 Hz Q/E。实施阶段专项及 7 项回归、导入、默认启动和图形检查通过；中键修正后重跑专项、输入、镜头及图形，成功标识 DISH_MANIPULATION_OK。[中键右手旋转](scenes/kitchen-game/step16-selected-right.png)、[盘背最近距离](scenes/kitchen-game/step16-plate-near-back.png)和[杯内最近距离](scenes/kitchen-game/step16-mug-near-inside.png)保留当时画面。

## 沉浸背景模糊验证

第 17 步于 2026-11-27 通过用户验收。Compatibility 下随 F 约 0.2 秒淡入／淡出背景模糊，原餐具、工具与 HUD 清晰；相机位置、朝向、FOV 和真实交互保持原规则，退出恢复原渲染层并停止额外视口。

[模糊专项](../Tools/verify_immersion_focus.gd)及 7 项相关回归、导入、启动通过；图形模式另通过 12 组工具／站位／距离及 2 组透明材质／尺寸对照，成功标识 IMMERSION_FOCUS_OK。[清晰对照](scenes/kitchen-game/step17-focus-reference.png)、[模糊餐盘](scenes/kitchen-game/step17-focus-plate.png)、[杯内与喷头](scenes/kitchen-game/step17-focus-mug.png)和[透明边缘夹具](scenes/kitchen-game/step17-focus-alpha.png)可供比较。第 17 步 2026-11-27 初测 GPU 渲染均值约 0.587→0.984 ms（1080p／RTX 2080 Ti／关闭垂直同步，各 30 帧），完整环境与方法见[性能记录](scenes/kitchen-game/step17-render-timing.json)和[进度记录](memory-bank/progress.md)；第 18 步未重测性能，现行暂停也会冻结模糊 Tween。

## 暂停与失焦验证

第 18 步于 2026-11-30 通过用户验收。Esc／失焦冻结行走、自由刚体、F／模糊过渡和工具动作，菜单保持响应；Esc 或继续按钮明确恢复，重新获得焦点不自动继续，旧移动、使用及旋转不续用。工具保留当前姿态，软管先同步当前端点再冻结。

[暂停专项](../Tools/verify_game_pause.gd)及 11 项相关回归、导入、启动和图形检查通过；工具修正后重跑专项及搬运／双持／普通工具，成功标识 GAME_PAUSE_OK。[进入途中](scenes/kitchen-game/step18-entry-paused.png)、[沉浸工具](scenes/kitchen-game/step18-close-paused.png)和[退出途中](scenes/kitchen-game/step18-exit-paused.png)可供对照，命令和来源见[可玩入口](scenes/kitchen-game/kitchen-game.md)及[进度](memory-bank/progress.md)。

## 湿海绵擦油渍（第30步，2026-12-03已验收）

第1～31步及追加需求已通过用户验收。先向该件实际施液并归瓶，再拿湿海绵有效擦动，可逐区清除盘正背与杯内油渍；默认0.5量／秒，同件资格不耗尽、不跨件。普通持续接触，沉浸须新光标移动；干海绵、未施液、沉浸静止和喷水均不除油。操作见[可玩入口](scenes/kitchen-game/kitchen-game.md)，自动／图形结果及用户验收分别见[开发进度](memory-bank/progress.md)。

[擦油专项](../Tools/verify_oil_cleaning.gd)无头／Compatibility图形输出OIL_CLEANING_OK，12项相关无头回归、最终导入及启动通过；覆盖实际泵压／润湿／擦洗、14区域与7油区原生渐淡、左右手／两态／30及120 Hz、真实杯沿遮挡、独立状态及中断保留。当前31份验证脚本、68个唯一GDScript UID、3个着色器UID和18个输入映射；第31步附着泡沫现已验收，下一项为第32步定点冲泡沫。

30张原生图留在忽略的Temp，归档[盘面半量](scenes/kitchen-game/step30-plate-half.png)、[盘背清除](scenes/kitchen-game/step30-plate-back-clean.png)、[杯底清除](scenes/kitchen-game/step30-mug-bottom-clean.png)、[普通杯壁](scenes/kitchen-game/step30-world-mug-wall.png)、[沉浸静止](scenes/kitchen-game/step30-stationary.png)及[失焦暂停](scenes/kitchen-game/step30-paused.png)，与最终原捕获SHA256一致。以下保留各步历史验证范围，当前擦油行为以本节与最新进度为准。

## 单次泵压施液（第29步，2026-12-01已验收）

E拿起原泵瓶后，瞄准已放置的餐盘或马克杯，点击左键触发一次完整原泵压动画与绿色短流。实际原喷嘴出液命中该件时，HUD增加“已施液”，清洁度和污渍保持原量；资格只属于该件，归瓶和再次拿餐具后仍保留。长按不连续泵压，动画中连点不重启或排队，重新点击可再次泵压但不会叠加清洁进度。擦油渍为第30步。

[施液专项](../Tools/verify_soap_application.gd)无头／Compatibility图形输出SOAP_APPLICATION_OK，16项相关无头回归通过；覆盖两盘一杯／30及120 Hz、原动画／动态碰撞／原生流体像素、真实首表面与出液路径、状态与数据隔离、暂停／失焦／E归位及F／G保留。图形加-- --capture，18张图写入忽略的Temp；用户于2026-12-01确认第29步验证通过，已验收范围为第1～29步，详见[进度记录](memory-bank/progress.md)。

验收归档：[餐盘出液](scenes/kitchen-game/step29-plate-dose.png)、[杯壁出液](scenes/kitchen-game/step29-mug-dose.png)、[餐盘已施液](scenes/kitchen-game/step29-plate-applied.png)、[马克杯已施液](scenes/kitchen-game/step29-mug-applied.png)、[喷嘴路径阻挡](scenes/kitchen-game/step29-blocked-nozzle.png)及[出液中失焦暂停](scenes/kitchen-game/step29-paused.png)。导入与默认启动通过，第29步验收时有30份验证脚本、67个唯一GDScript UID、3个着色器UID及18个输入映射；第31步附着泡沫现已验收，下一项为第32步定点冲泡沫。

## 单独拿取泵瓶（第28步，2026-12-01已验收）

空手走近原洗洁精泵瓶，瞄准瓶身按E拿起；持瓶可WASD移动、鼠标环顾和右键放大，不能同持餐具／工具或F进入沉浸。原瓶位中心出现在画面内、距离1.5米内、无遮挡且原位未被物品占用时，按E恢复完整原姿态。持瓶时瞄准龙头按E也只请求归位，不切换供水。Q和G不放瓶，泵压施液为第29步。

[拿瓶专项](../Tools/verify_soap_bottle.gd)检查实际首命中、原件身份／RID／网格、旧环境碰撞移除、双手互斥、拒绝原因、行走／环顾／放大和暂停恢复；图形运行加-- --capture，成功标识SOAP_BOTTLE_OK，无头／Compatibility图形、14项相关无头回归、导入和默认启动已通过，用户于2026-12-01确认第28步验证通过。6张原生画面留在Temp并归档：[原位](scenes/kitchen-game/step28-home.png)、[持瓶](scenes/kitchen-game/step28-held.png)、[归位](scenes/kitchen-game/step28-returned.png)、[超距拒绝](scenes/kitchen-game/step28-out-of-range.png)、[Esc暂停](scenes/kitchen-game/step28-paused-30.png)及[失焦暂停](scenes/kitchen-game/step28-paused-120.png)。第28步验收时有29份验证脚本、65个唯一GDScript UID、3个着色器UID及18个输入映射；第29步单次泵压施液已验收，第31步附着泡沫现已验收，下一项为第32步定点冲泡沫，结果详见[进度记录](memory-bank/progress.md)。

## 湿海绵清残渣验证

第27步于2026-12-01通过用户验收。F5先将原海绵主动放入实际水流润湿；普通模式瞄准已放餐具残渣按住左键持续擦动，沉浸模式须按住左键并实际移动鼠标。初始速率0.5量／秒，为喷水的一半；关水后已有湿润资格仍有效。干燥、未命中和沉浸静止均不去污并提示，油渍、施液和泡沫仍待后续。

[擦洗专项](../Tools/verify_sponge_cleaning.gd)无头／Compatibility图形均输出SPONGE_CLEANING_OK，12项相关无头回归、导入及默认启动通过。覆盖真实润湿、盘正背／杯内7个残渣与7个油渍隔离、两态／左右手、60 Hz鼠标配合30／120 Hz物理、实际像素渐淡、遮挡／范围及暂停／F／G保留。14张捕获留在Temp，归档[盘面半量](scenes/kitchen-game/step27-plate-half.png)、[盘面清除](scenes/kitchen-game/step27-plate-clean.png)、[盘背清除](scenes/kitchen-game/step27-plate-back-clean.png)、[杯底清除](scenes/kitchen-game/step27-mug-clean.png)、[普通杯内](scenes/kitchen-game/step27-world-mug-clean.png)和[沉浸静止](scenes/kitchen-game/step27-stationary.png)。第27步时有28份验证脚本、63个唯一GDScript UID、3个着色器UID、18个输入映射；第28步独占拿瓶／E归位现已验收，第29步单次泵压施液已验收，第31步附着泡沫现已验收，下一项为第32步定点冲泡沫。以下历史段落保留各步当时范围。

## 喷水清残渣验证

第26步于2026-12-01通过用户验收。F5现可使用原手持喷头在普通／沉浸模式实际清除命中区域的残渣，按有效接触时间减少权威剩余量，外观与清洁度同步。油渍、其他区域、泡沫、施液及占用不变；海绵去污为第27步，归位水流不自动洗餐具。

[喷水清洗专项](../Tools/verify_spray_cleaning.gd)无头／Compatibility图形均输出SPRAY_CLEANING_OK，12项相关无头回归、导入和默认启动通过。覆盖盘背／杯内、两模式／左右手、30／120 Hz实际时间、关水／超距／遮挡／无区域、状态错配、暂停和F／旋转／G／再拿取。15张捕获保留于Temp，归档[普通盘面](scenes/kitchen-game/step26-world-plate-clean.png)、[普通杯内](scenes/kitchen-game/step26-world-mug-clean.png)、[盘面半量](scenes/kitchen-game/step26-plate-half.png)、[盘面清除](scenes/kitchen-game/step26-plate-clean.png)、[盘背清除](scenes/kitchen-game/step26-plate-back-clean.png)和[杯底清除](scenes/kitchen-game/step26-mug-clean.png)。第26步时有27份验证脚本、62个唯一GDScript UID、3个着色器UID、18个输入映射；第27步已接入湿海绵清残渣并验收。

## 区域渐淡与清洁度验证

第25步于2026-12-01通过用户验收。三件原餐具各自创建匹配正式布局的独立DishState，区域材质、HUD和架位规则共用同一权威状态；按region_id读取剩余量驱动区域整体渐淡，显示当前／目标餐具的整件清洁度及实际95%达标提示。94.9%即使显示95%仍不可入架，缺失／错配状态继续拒绝。

[渐淡专项](../Tools/verify_stain_fading.gd)无头／图形均输出STAIN_FADING_OK，14项相关回归及导入／启动通过；第25步时有26份验证脚本、60个GDScript UID、3个着色器UID和18个输入映射。13张图写入Temp，归档[普通目标半量](scenes/kitchen-game/step25-world-half.png)、[单区满量](scenes/kitchen-game/step25-plate-full.png)、[单区半量](scenes/kitchen-game/step25-plate-half.png)、[单区清零](scenes/kitchen-game/step25-plate-zero.png)、[杯内半量](scenes/kitchen-game/step25-mug-half.png)及[显示95%仍拒绝](scenes/kitchen-game/step25-rounded95-rejected.png)。以上为第25步当时范围；第26步起正常F5已能喷水清残渣，湿海绵清洗为第27步。

## 污渍区域验证

第24步已于2026-11-30通过用户验收。每盘正背各4块，杯底2块及内壁4块，两类分别关联区域ID、初始量和原可见表面。污渍贴合原三角面并随餐具旋转／下落；普通及工具区域识别保留首命中，不穿过盘面、杯壁或前景物体，沉浸中清晰显示。

[污渍专项](../Tools/verify_stain_regions.gd)无头／图形输出STAIN_REGIONS_OK，14种区域真实光标／工具及原生像素、9项相关回归、导入／启动和实际编辑器F5通过。捕获7张，归档[普通托盘](scenes/kitchen-game/step24-world.png)、[盘正面](scenes/kitchen-game/step24-plate-front.png)、[盘背](scenes/kitchen-game/step24-plate-back.png)、[杯内](scenes/kitchen-game/step24-mug-inside.png)和[暂停](scenes/kitchen-game/step24-paused.png)。以上为第24步历史范围；第25步已绑定生产清洁状态、区域渐淡与清洁度显示，第26步喷水清残渣已验收，第27步湿海绵清残渣已验收，第28步独占拿瓶／E归位已验收，第29步单次泵压施液已验收，第31步附着泡沫现已验收，下一项为第32步定点冲泡沫。

## 手持喷头供水验证

第23步已于2026-11-30通过用户验收。普通／沉浸须开水、相机距喷头原位1.5米内、主动使用并有效命中餐具；原喷嘴连接同一次接触点，水路和最长2米的餐具避让软管同时有效才喷水。松键、离面、旋转、F停水，关水／超距提示；暂停冻结，恢复需新按左键，归回按原开关恢复固定水流。第23步当时喷水不改变清洁度，第26步已接入有效喷水清残渣。

[手持喷水专项](../Tools/verify_held_sprayer.gd) 无头／图形输出HELD_SPRAYER_OK，9项相关回归、导入及默认启动通过；当前编辑器类型报错已修复并实际F5复查。共捕获19张并归档6张：[普通双持](scenes/kitchen-game/step23-world-two-hands.png)、[沉浸杯内](scenes/kitchen-game/step23-close-mug.png)、[盘背](scenes/kitchen-game/step23-close-plate-back.png)、[超距](scenes/kitchen-game/step23-out-of-range.png)、[暂停](scenes/kitchen-game/step23-paused.png)和[归回](scenes/kitchen-game/step23-returned-docked.png)。第24步污渍区域已验收，第25步区域渐淡与清洁度显示已验收，第26步喷水清残渣已验收，第27步湿海绵清残渣已验收，第28步独占拿瓶／E归位已验收，第29步单次泵压施液已验收，第31步附着泡沫现已验收，下一项为第32步定点冲泡沫。

## 海绵润湿验证

第22步于2026-11-30通过用户验收。持原海绵瞄准实际归位水流并按住左键，空间允许且真实接触才变湿；HUD显示干燥／湿润，归回、换工具、拿餐具、F和暂停后保留，新玩法实例恢复干燥。仅开水、瞄准、未主动操作的接触、关水、遮挡、超距或伸不进去均不判湿，润湿不误拿餐具。

[润湿专项](../Tools/verify_sponge_wetting.gd) 无头／图形均输出 SPONGE_WETTING_OK，10项相关回归及导入启动通过。归档 [干燥](scenes/kitchen-game/step22-dry-left.png)、[左手润湿](scenes/kitchen-game/step22-wet-left.png)、[右手润湿](scenes/kitchen-game/step22-wet-right.png)和[暂停](scenes/kitchen-game/step22-paused.png)。原资产、生成器、F6与输入映射未改；湿润不代表餐具已洗净，未知清洁度仍不能入架。第23步已接入手持喷水，第24步污渍区域已验收，第25步区域渐淡与清洁度显示已验收，第26步喷水清残渣已验收，第27步湿海绵清残渣已验收，第28步独占拿瓶／E归位已验收，第29步单次泵压施液已验收，第31步附着泡沫现已验收，下一项为第32步定点冲泡沫。

## 归位出水验证

第 21 步于 2026-11-30 通过用户验收。[出水专项](../Tools/verify_faucet_water.gd) 在无头／图形均输出 FAUCET_WATER_OK，开关、完整暂停、普通工具和模糊状态 4 项回归、导入及启动通过。读取原开关，原喷头完整归位才持续出水；拿起停止固定水流，归回按开关恢复，不复制喷头或水流。

水从实际喷嘴沿 +Y 截于首个真实表面，水柱／落点水纹动画使用可暂停时钟，原生像素对照确认流动、暂停不动。归档 [关闭](scenes/kitchen-game/step21-off.png)、[出水](scenes/kitchen-game/step21-on.png)、[归回恢复](scenes/kitchen-game/step21-returned-on.png)和[暂停](scenes/kitchen-game/step21-paused.png)；原资产、生成器、F6 和输入映射未改。第23步已接入手持喷水，第24步污渍区域已验收，第25步区域渐淡与清洁度显示已验收，第26步喷水清残渣已验收，第27步湿海绵清残渣已验收，第28步独占拿瓶／E归位已验收，第29步单次泵压施液已验收，第31步附着泡沫现已验收，下一项为第32步定点冲泡沫。

## 龙头开关验证

第 20 步于 2026-11-30 通过用户验收。每次进入玩法初始关闭，普通空手／搬运时瞄准把手显示 E 开启／关闭提示；单次按下切换并驱动原拨杆从 10°转到 45°，长按不重复。瞄准开关的 E 优先于工具归回，保留手中物品；实际首表面、2 米范围和模式均重查，沉浸 E 仍旋转餐具。暂停冻结把手，继续和 F 往返保留状态。

[龙头专项](../Tools/verify_faucet_switch.gd) 在无头／图形均输出 FAUCET_SWITCH_OK，6 项相关回归、导入及默认启动通过。归档 [关闭](scenes/kitchen-game/step20-closed.png)、[开启](scenes/kitchen-game/step20-open.png)和[暂停](scenes/kitchen-game/step20-paused.png)；原模型、生成器与 F6 独立展示保持原样。第 21 步已接入归位水流，第23步已接入手持喷水，第24步污渍区域已验收，第25步区域渐淡与清洁度显示已验收，第26步喷水清残渣已验收，第27步湿海绵清残渣已验收，第28步独占拿瓶／E归位已验收，第29步单次泵压施液已验收，第31步附着泡沫现已验收，下一项为第32步定点冲泡沫。

## 实体工具与表面接触验证

第 19 步于 2026-11-30 通过用户验收。[接触专项](../Tools/verify_tool_contact.gd)覆盖8组盘杯／工具／手位，验证普通接触、E 拿取／归回、F 原实例往返、沉浸正反面／杯内、自由移动和输入中断；使用独立模型三角面核对公共接触点、法线与实际喷嘴方向。沉浸射线已修复为完整前景掩码，环境和未持工具遮挡，手中工具排除自身。

专项（无头／图形）、8 项相关回归、导入及启动检查通过，成功标识 TOOL_CONTACT_OK。[普通海绵](scenes/kitchen-game/step19-world-sponge.png)、[普通喷头](scenes/kitchen-game/step19-world-sprayer.png)、[餐盘背面](scenes/kitchen-game/step19-close-plate-back.png)和[杯内接触](scenes/kitchen-game/step19-close-mug-inside.png)已归档。后续清洗仅消费 contact_active 有效时的同一次命中；本步未接入出水或去污。第 20、21 步已接入龙头开关及归位出水，第23步已接入手持喷水，第24步污渍区域已验收，第25步区域渐淡与清洁度显示已验收，第26步喷水清残渣已验收，第27步湿海绵清残渣已验收，第28步独占拿瓶／E归位已验收，第29步单次泵压施液已验收，第31步附着泡沫现已验收，下一项为第32步定点冲泡沫。

## 普通模式工具操作验证

2026-11-26 追加需求已通过用户验收。[普通工具专项](../Tools/verify_world_tool_use.gd)检查两工具和左右手、已放置盘杯接触、占用不变、持续瞄准、行走／观察、遮挡、距离、菜单／失焦和 F 共存。持工具后按住左键操作，松开回原手位；E 对准餐具且有空手时拿取，其他持工具情形尝试归回。沉浸拖动旋转已改为中键，右键不再旋转；新增映射及按钮隔离由输入与双持专项覆盖。以上为当时动作与接触验收范围；当前喷水及湿海绵清残渣已由第26、27步接入。

## 餐具松手、固定架位与无预览验证

第 1～29 步及追加需求已验收；第 14 步按用户修正取消普通 Q 返回和全部落位预览，改为 G 物理松手。台面、托盘、地面与水槽共用重力／碰撞，只有沥水架保留固定完整姿态；F、中键／滚轮、模糊、完整暂停及工具接触回归均已通过，第 20、21 步已接入龙头开关及归位出水，第23步已接入手持喷水，第24步污渍区域已验收，第25步区域渐淡与清洁度显示已验收，第26步喷水清残渣已验收，第27步湿海绵清残渣已验收，第28步独占拿瓶／E归位已验收，第29步单次泵压施液已验收，第31步附着泡沫现已验收，下一项为第32步定点冲泡沫。

| 检查 | 当前范围 |
| --- | --- |
| [G 松手专项](../Tools/verify_dish_drop.gd) | 盘杯下落与再次拿取、物理开口、原身份／状态、双手、重复请求、菜单／沉浸／过渡、工具及 F；DISH_DROP_OK |
| [固定架位专项](../Tools/verify_dish_placement.gd) | G 提交 8 架位、完整姿态与占用、未知／未达实际 95% 拒绝；DISH_PLACEMENT_OK |
| [物理堆放专项](../Tools/verify_basin_stacking.gd) | 两盘一杯重力、陶瓷碰撞、盆内叠放与再次拿取；BASIN_STACKING_OK |
| [原预览专项](../Tools/verify_placement_preview.gd) | 保留文件名，现验证幽灵与绿／红标签已删除、瞄准不提交／预留、展示器独立；PLACEMENT_PREVIEW_OK |
| [共用注册规则](../Tools/verify_placement_rules.gd) | 完整姿态、类型／尺寸／占用、真实空间、实际 95%／泡沫／未知状态和选中手位；PLACEMENT_RULES_OK |

当前27份验证脚本、62个唯一GDScript UID，另有3个着色器UID；输入映射仍为18个。正式清洁状态已独立绑定，初始清洁度为0%，按G入架仍使用实际95%门槛；缺失／错配状态继续拒绝。运行命令、[F返回手位](scenes/kitchen-game/step17-return-carry.png)与[自然堆放画面](scenes/kitchen-game/step14-free-stack.png)、历史阶段说明见[可玩入口](scenes/kitchen-game/kitchen-game.md)；实现及来源见[进度记录](memory-bank/progress.md)。

## 已组装场景

| 场景 | 说明与打开方式 | 预览 |
| --- | --- | --- |
| 简单厨房场景 | [Godot 运行、Blender 编辑与组装说明](scenes/kitchen-demo/kitchen-demo.md) | [Godot 全貌](scenes/kitchen-demo/godot-overview.png) / [Godot 玩家视角](scenes/kitchen-demo/godot-player.png) / [Blender 全貌](scenes/kitchen-demo/kitchen-demo-overview.png) |
| 厨房可玩入口 | [F5喷水清残渣及持物说明](scenes/kitchen-game/kitchen-game.md) | [盘正面](scenes/kitchen-game/step24-plate-front.png) / [盘背](scenes/kitchen-game/step24-plate-back.png) / [杯内](scenes/kitchen-game/step24-mug-inside.png) / [暂停](scenes/kitchen-game/step24-paused.png) |

## 模型说明与预览

每个资产文件夹集中保存该模型的说明和全部预览。可编辑模型与 Godot 导入文件仍位于项目根目录的 [Assets](../Assets/)，重建脚本位于 [Tools](../Tools/)。

| 资产 | 说明 | 全貌预览 |
| --- | --- | --- |
| 操作区灰盒 | [灰盒交付说明](kitchen-asset-plan.md#操作区灰盒交付) | [操作区全貌](assets/kitchen-graybox/kitchen-graybox-overview.png) |
| 标准餐盘 | [尺寸、节点与接入](assets/plate-standard/plate-standard.md) | [正反面](assets/plate-standard/plate-standard-overview.png) |
| 海绵 | [材质、擦洗面与压缩形态](assets/sponge-standard/sponge-standard.md) | [正反面](assets/sponge-standard/sponge-standard-overview.png) |
| 马克杯 | [内腔、杯柄与接入](assets/mug-standard/mug-standard.md) | [外观与内腔](assets/mug-standard/mug-standard-overview.png) |
| 水槽、排水口与台面 | [开孔、尺寸与安装点](assets/sink-countertop/sink-countertop.md) | [组合全貌](assets/sink-countertop/sink-countertop-overview.png) |
| 水龙头、抽拉喷头与把手 | [活动部件、软管形态与接入](assets/faucet-pullout/faucet-pullout.md) | [组合全貌](assets/faucet-pullout/faucet-pullout-overview.png) |
| 洗洁精泵瓶 | [按压动画、接液位置与接入](assets/soap-dispenser/soap-dispenser.md) | [泵瓶全貌](assets/soap-dispenser/soap-dispenser-overview.png) |
| 沥水架与待洗托盘 | [槽位、承托与接入](assets/rack-and-tray/rack-and-tray.md) | [沥水架满载](assets/rack-and-tray/dish-rack-loaded.png) / [托盘摆放](assets/rack-and-tray/dirty-tray-loaded.png) |
| 订单夹板与纸面 | [纸面替换、安装与接入](assets/order-clipboard/order-clipboard.md) | [夹板全貌](assets/order-clipboard/order-clipboard-overview.png) |

## 场景参考

- [厨房场景参考图](references/kitchen-scene-reference.png)
- [洗碗台环境设定](references/洗碗台环境设定.png)
- [洗碗台建模资产标注](references/洗碗台建模资产标注.png)

参考图用于风格与布局，实际制作范围和最新进度以[厨房资产计划](kitchen-asset-plan.md)为准。

## 目录约定

```text
Docs/
├── README.md
├── memory-bank/
│   ├── game-design-document.md
│   ├── tech-stack.md
│   ├── implementation-plan.md
│   ├── progress.md
│   └── architecture.md
├── kitchen-asset-plan.md
├── assets/
│   ├── kitchen-graybox/
│   ├── plate-standard/
│   ├── sponge-standard/
│   ├── mug-standard/
│   ├── sink-countertop/
│   ├── faucet-pullout/
│   ├── soap-dispenser/
│   ├── rack-and-tray/
│   └── order-clipboard/
├── scenes/
│   ├── kitchen-demo/
│   └── kitchen-game/
└── references/
```

新增模型时，在 `assets/<资产名>/` 中保存同名说明文档与预览图，并将其加入本页及资产计划。建模脚本的预览输出路径应指向相同文件夹。这里只归档说明和预览，模型源文件、导出文件及贴图继续保存在项目的 `Assets/` 中。

重新生成预览时，请运行各交付说明中的建模脚本。现有 `.blend` 保存的历史渲染路径会在下次重建时更新；直接用这些文件输出渲染结果时，请将保存位置设为当前资产文件夹。
