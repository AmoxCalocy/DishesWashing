# 项目架构与文件职责

> 更新日期：2026-12-09｜第1～44步及追加需求已验收｜下一步：第45步补齐操作声音和文字反馈

## 当前实现边界

项目默认入口为[project.godot](../../project.godot)加载手工[main-menu.tscn](../../Scenes/main-menu.tscn)，开始订单后进入手工[kitchen-game.tscn](../../Scenes/kitchen-game.tscn)。厨房继承[kitchen-demo.tscn](../../Scenes/kitchen-demo.tscn)布局并隐藏ViewerOverlay，由独立玩家相机和[order_session.gd](../../Scripts/Orders/order_session.gd)负责玩法与正式订单生命周期；复用原GLB与灯光。主菜单与玩法入口均受生成器保护。

单独打开 kitchen-demo.tscn 按 F6，仍由 [kitchen_viewer.gd](../../Scripts/kitchen_viewer.gd)控制展示。两个入口分别实例化节点；第38步同步替换展示／玩法共用布局中的白板，并扩大展示器全景取景，保留1～4、R及右键浏览。场景不在运行时打开Blender总场景或执行建模脚本，生成器继续保护手工玩法文件。

第1～44步及追加需求已验收。第37～40步接入当前完成数、订单信息、内部评分和一次性结算，第41步连接菜单与订单循环并锁定结果页，第42～43步接入首盘教学、跳过、解锁及独立运行记录，第44步为放弃未结算尝试的操作增加统一确认。游玩面板与白板仍只显示进度，评分与奖励只在结果页显示；共享柔和光照与反向中键拖动保持。下一步第45步补齐操作声音和文字反馈，设置当前只有入口，长期存档仍待后续。结果与验收来源见[progress.md](progress.md)。

### 重置与退出确认（第44步）

匿名[order_confirmation.gd](../../Scripts/UI/order_confirmation.gd)由order_session在OrderInterface前创建，ALWAYS处理暂停中的界面，显式preload原GameInput为Router。GameHUD/OrderConfirmation为全屏遮罩与620逻辑像素居中卡，显示动作、未保存本局进度的说明、保留运行记录的范围和取消／确认按钮；跳过另说明本次不结算。仅保存待确认_action／_order及原焦点，不保存玩法快照或另一份清洁状态。请求默认聚焦取消，最小尺寸变化重算布局；取消清除请求、隐藏卡片并恢复原暂停按钮焦点。

GameInput.confirmation_open只管理界面上下文，set_confirmation_open(true)要求原interface_open且不处于orders_open／result_open，不切换原暂停状态或重复取消冻结的工具。确认期间set_interface_open／set_orders_open拒绝修改，_input把Esc转为confirmation_cancel_requested并消费，滚轮不进入GUI捕获；_unhandled_input阻止玩法意图。GameHUD._refresh隐藏原暂停菜单，GamePause仍唯一拥有SceneTree暂停。关闭确认只回到暂停菜单，显式继续时仍由原路径清除旧输入；结果页锁定规则保持。

session的start_order／restart_order、skip_tutorial与return_to_menu在未结算时先请求确认；返回true此时仅表示请求已打开，实际换局以replaced信号为准。初次预检仍只读并可拒绝，打开确认不设置_replacement_pending、不释放原体或写进度。确认按钮只在可见、上下文匹配且请求有效时调用_confirm_order_action，执行时重新查询解锁、配置和物理标记；失败保留确认并显示错误，通过后才进入原_start_prepared_order或拆出的_return_to_menu，统一延迟_replace_with。跳过历史也在确认且再次预检通过后才写入。未关闭的请求拒绝其他订单请求与结算，取消后的旧确认回调无效；已结算结果页导航沿原路径直接执行。

[verify_order_confirmation.gd](../../Tools/verify_order_confirmation.gd)覆盖七类现场的取消／Esc、确认重置与退出、全部原节点姿态和刚体速度、权威进度与占用、计时／水流／模糊、焦点与旧输入、失败重查、跳过资格和原生布局。原体按session._order_dishes身份枚举，避免把游离motion_body误当餐具；部分入架的明确已净数据与其真实G／E执行分开标注。--capture保存原生界面，成功标识ORDER_CONFIRMATION_OK。旧初始化、菜单和跳过夹具通过confirm_requested_action实际点击新确认按钮，不绕过生产路径；实际结果及用户验收见progress.md。

### 教学跳过与订单解锁（第43步）

[player_progress.gd](../../Scripts/State/player_progress.gd)拥有独立布尔tutorial_skipped／tutorial_completed，原first_rewards_claimed按订单拥有首次领取。is_order_unlocked显式读取两份正式OrderConfig的order_id：首盘始终开放，早餐要求完成或跳过，null／未知订单返回false；访问资格由现有记录派生，不维护另一份解锁列表。skip_tutorial只写跳过历史；apply_result在原同步提交中对成功结算的首盘记完成，点数、完成次数、首次资格与收据仍一次提交，即使实得0点也不以金额代替完成判断。跳过不创建这些记录，后续完成不清除跳过，重玩不重置其他运行进度。这里仍无文件读写或跨F5保存。

[main_menu.gd](../../Scripts/UI/main_menu.gd)的show_page根据同一进度更新早餐按钮禁用／解锁说明和首盘“重玩教学”文案，已选配置不可访问时回到首盘。按钮回调检查可见、未禁用和非pending，start_order执行前再次查询资格；order_session的暂停订单按钮与start_order使用同一谓词，get_next_order只返回已解锁后继。结果页成功结算后读取下一单时已完成原进度提交，不另设界面解锁标志。

首盘暂停Orders中增加SkipTutorial按钮与不结算本次教学奖励、可重玩的说明，首条教学文案提示Esc入口。session.skip_tutorial要求有效首盘、未结算、未替换且GameInput.interface_open为true、orders_open为false；按钮还检查实际可见。先调用原_prepare验证早餐配置与物理标记，失败只更新错误文字并保留暂停现场及原记录；第44步通过初检后先打开确认，再次预检通过且确认后才调用进度skip_tutorial并进入_start_prepared_order。普通启动复用同一内部函数，注入已准备OrderState和原player_progress，pending与延迟_replace_with继续负责旧根／持物／独立刚体／工具效果／教学提示清理和新局初始化。结果页、订单详情、非教学、隐藏或重复回调不构成跳过授权。

[verify_tutorial_unlocks.gd](../../Tools/verify_tutorial_unlocks.gd)继承教学夹具，从全新菜单实际走完成解锁与跳过后重玩解锁，两次完整19阶段均消费原工具清洗、入架与结算；明确就绪数据只用于后续重复奖励边界。另验证禁用与直接启动门槛、预检失败不改记录或现场、真实泵压中跳过清理、共享记录、三类状态分离和原生菜单范围。--capture保存界面，成功标识TUTORIAL_UNLOCKS_OK。原初始化load_game仅为单独早餐功能夹具明确设置已跳过前提；verify_lesson(from_current)可复用实际菜单启动的教学尝试，默认仍创建独立新局。实际结果及用户验收分别见progress.md。

### 首次教学（第42步）

匿名[order_tutorial.gd](../../Scripts/Orders/order_tutorial.gd)由order_session在有效first_wash订单ready末尾创建，引用同一本局原盘、DishCarry、Player、GameInput、供水、施液、清洗与order_interface；以显式preload绑定新增信号的脚本接口。两盘一杯不创建控制器。教学只拥有当前阶段、动作累计与新输入资格，19阶段从WASD／观察到最终结算，不拥有清洁、施液、泡沫、占用或奖励副本，也不写共享配置。

player_controller的walked／looked在实际水平位移和应用后的相机角度变化后发出；DishCarry在原物件成功拿取、归回、G释放／架位提交、安全旋转及实际海绵水接触后发item_picked_up／item_returned／dish_released／dish_rotated／sponge_wetted。soap_application仅在原喷嘴命中并写入同件资格后发dose_applied；dish_washing仅在现有有效接触／水／湿润／运动／资格检查后发washed，喷水油区在冲泡沫后、保持原不除油规则。信号用于观察成功动作，不改变原速率或执行授权；已湿海绵的新真实水接触仍发信号供练习确认。

教学物理优先级5，在搬运0、工具1、供水2、清洗3和显示4之后读取同帧权威。阶段切换记录物理帧并清除旧按住资格，暂停、界面打开、换局和已结算时停止观察；模式／UI中断清除相关资格。行走累计实际水平距离至少0.3米、观察累计实际转角至少0.18弧度，固定架位观察复用原首表面、距离／遮挡和注册器查询；普通擦洗需实际有效接触累计0.12秒，翻转需新输入且安全转动累计0.65弧度。清洁达标调用同一meets_cleanliness_requirement，冲泡沫读取同一get_foam_fraction，最终只在既有成功结算信号与收据成立后结束。

提前拿取／开水／归瓶／进入近距离／入架时提示重做对应操作，缓存状态不能自行跳步。已提前清完的污渍或泡沫，以新按键后的同帧真实喷洗或湿润、已施液且移动的海绵接触确认，不强制恢复污渍；普通清洗状态仍由原组件更新。提示节点GameHUD/TutorialHint为顶部居中的620逻辑像素PanelContainer，只展示当前标题与正文，全子树MOUSE_FILTER_IGNORE；minimum_size_changed触发reset_size，避免换行初始尺寸撑高且不回缩。界面／结果打开时隐藏，重玩随旧树释放并从第一阶段重新创建。跳过、解锁与完成记录由第43步session／player_progress处理，控制器不增加独立教学奖励或文件存档。

[verify_order_tutorial.gd](../../Tools/verify_order_tutorial.gd)继承原菜单／清洗夹具，完整路径只用实际输入与原组件完成首盘正背清洗、冲净、G入架及结算；独立已知状态边界函数才设置阶段和污渍／泡沫。另检查暂停／无效动作、重玩释放、跨菜单进度、两盘一杯隔离及提示范围／遮挡／鼠标透传。--capture保存各阶段原生图，最终标识ORDER_TUTORIAL_OK；两类验证与用户验收分别见progress.md。第43步专项复用完整动作链验证解锁与奖励分离。

### 菜单与订单循环（第41步）

[main_menu.gd](../../Scripts/UI/main_menu.gd)挂在独立Node3D菜单根，以原生Control生成Home／Orders／Settings三页，不拥有厨房或物理子树。初次selected_order为FIRST_WASH，订单选择显示两种正式配置并按第43步进度控制访问，返回菜单时沿用可访问的上一单供“开始”创建新尝试；设置暂为入口，Quit调用SceneTree.quit。Esc从子页回Home。

菜单持有本次运行的player_progress；start_order延迟加载并保留_game_scene，在未入树的下一厨房根调用原_prepare。失败只显示errors并释放候选节点，菜单、进度和current_scene保留；保留PackedScene跨拒绝重试，避免源资源立即卸载再加载的纹理释放问题。成功注入initial_order、_prepared和同一player_progress，pending拦截重复请求，延迟移除旧根后加入新根，同步current_scene并发replaced。

order_session的ORDER_LIST按FIRST_WASH→AFTER_BREAKFAST排序；get_next_order按当前order_id找已解锁后继，无可用后继返回null。start_next_order要求已结算；返回菜单时将同一player_progress与当前initial_order传给新菜单，经原_replace_with清理旧玩法根。主菜单、重玩和换单都使用新OrderState；旧持物、游离motion_body、工具效果和占用随旧树释放。结果页直接提供重玩／下一单／返回主菜单，末单下一单禁用并说明；未结算时暂停菜单的返回主菜单经第44步确认后执行。

[verify_menu_flow.gd](../../Tools/verify_menu_flow.gd)以实际按钮检查菜单页面、两单开始、预检拒绝、重玩／下一单／末单、回菜单、共享奖励、旧清洗／泵压／F／G清理及F6隔离；--capture保存原生画面，--quit-check单独检查真实退出。

### 共享光照与中键方向追加调整

[kitchen-demo.tscn](../../Scenes/kitchen-demo.tscn)与[build_kitchen_demo.gd](../../Tools/build_kitchen_demo.gd)同步SoftDaylight.light_energy=0.20、FrontFill.light_energy=0.08及Environment.ambient_light_energy=0.25；保留原灯光变换、颜色、阴影、背景能量0.6、Filmic配置及盘杯釉面材质。F5／F6与沉浸清晰视口共享原World3D及灯光，没有手持专用曝光或替身材质。该调整只改Godot场景布光，不改变Blender源模型或导出GLB。

DishCarry._on_rotation把中键像素增量乘以-0.01后交给原_rotate_dish，使普通与沉浸的水平／垂直拖动反向。Q/E仍按独立_rotation_axis与物理delta调用原旋转函数，方向与速率保持；环顾与工具光标不反转，选中手位、转动小步、碰撞／近裁剪和新输入要求共用原路径。

### 一次性结算与结果页（第40步，已验收）

[order_session.gd](../../Scripts/Orders/order_session.gd)的settle_order先按本局标识查询已有结果；已结算则直接返回深复制的原快照，不能随后续清洗或取放重算。首次提交拒绝换局中的旧根，重新读取当前get_order_info／实际95%／原实体完整有效入架及有限非负elapsed_seconds，读取第39步实际评分后创建订单、逐件实际清洁度／泡沫、平均清洁度、用时与数量的普通值快照。提交成功后本局物理计时停止，玩法自身的清洁、占用及工具状态不因发奖修改。

匿名[player_progress.gd](../../Scripts/State/player_progress.gd)由菜单与session显式preload为Progress，独立启动从空记录开始，菜单开始、start_order／restart_order及return_to_menu把同一player_progress传给下一根。本局标识在_enter_tree由新OrderState.get_instance_id固定；内部_results以该标识保存收据。apply_result无等待、无中途信号，同步更新points、逐order_id完成次数与first_rewards_claimed，并选用常规或首次金额；已存在收据只返回原结果。首次额外按订单仅应用一次，即使本次泡沫使实得为0也记录领取。所有结果读取深复制嵌套字典／数组，不暴露内部可变快照；这里没有FileAccess或持久化提交。

[order_interface.gd](../../Scripts/UI/order_interface.gd)仍只负责界面和动作路由。首次有效按钮调用session.settle_order成功后发settlement_requested，信号回调重入也只能读已提交收据；已结算按钮改为“查看结算结果”，不会再次发成功请求。request_pending反映info.settled，不承担奖励锁。GameHUD下独立SettlementResult使用原Theme与Control，700逻辑像素结果卡显示评分、完成数量、用时、平均清洁度、基础／适用首次／泡沫扣减／实得及快照累计点数，不显示公式或预估。

结果页复用GameInput.orders_open／interface_open与GamePause，并由单一界面上下文result_open区分普通订单和最终结果，旧_showing_result已移除。open_result置result_open并打开订单界面；两个关闭setter在结果上下文拒绝false，Tab只导航按钮焦点，Esc／GameHUD继续回调不能关闭或恢复厨房，失焦保持结果与暂停。结果页移除返回厨房，只能通过三个导航按钮换场景；新GameInput默认清除结果上下文。固定结果布局不消费缩放或滚动，输入层拦截滚轮脉冲，避免GUI鼠标焦点被其占住。普通未结算订单页保持Tab／Esc／返回关闭。该上下文只管理界面，奖励资格与结果仍由session／player_progress授权；第50～54步再接长期存档。

[verify_order_settlement.gd](../../Tools/verify_order_settlement.gd)检查拒绝不消费资格、实际门槛与入架重查、双击／重入／重复一次性提交、深复制快照、跨重开金额与首次记录、0点成功、结果页与暂停／输入，并通过原工具实际完整洗净盘正背、冲净、G入架／E拿起再归位后结算。数据夹具、真实清洗与图形结果分别记录在progress.md。

### 冲洗评分与奖励折算（第39步，已验收）

[order_session.gd](../../Scripts/Orders/order_session.gd)提供只读get_rinsing_preview，经原_dish_progress验证每件本单身份及区域模式，读取DishState.get_foam_fraction。区域比例先在各件内按foam_weight汇总，再按正式餐具条目等权平均，不用界面舍入值或额外背景对象。缺失／错配权威、空订单或非有限聚合返回空字典，不能默认满分。

返回各件与整单score、原base／first_bonus及regular_points／first_points和各自deduction。常规分支折算基础点数；首次分支先合计基础与额外再统一向下取整，不分别舍入。读取两分支不授予或消耗领取资格；实际是否首次由第40步player_progress在提交时决定。get_order_info的rinsing字段保留内部普通值，不构成结算快照或发奖，读取不修改本局状态。

[order_interface.gd](../../Scripts/UI/order_interface.gd)不在普通面板创建RewardPreview或评分／点数提示。760逻辑像素面板中，订单名称与完成数同一行，表格仅列餐具、清洁度、泡沫及当前任务状态；反馈默认隐藏，点击检查后按需展开缺项，第40步成功提交后转入正式结果页。白板也不显示评分／奖励预估或算法。

[verify_rinsing_score.gd](../../Tools/verify_rinsing_score.gd)复用原真实泵压／润湿／擦洗／冲洗及订单夹具，覆盖加权、边界、最终取整、常规／首次分支、未知与隔离、真实重复施液及盘杯两态清洗。图形检查同时保证面板／白板不泄露评分、点数或预估文字，验证不把数据夹具冒充真实整单清洗。实际结果及验收见progress.md。

### 订单界面与进度条（第38步，已验收）

[order_session.gd](../../Scripts/Orders/order_session.gd)在ready时缓存本局原实体引用及只读Model局部尺寸，_dish_progress核对本单、实例、类型、共享DishState及完整区域模式；is_dish_racked独立检查当前物理入架，is_dish_completed再加实际清洁度门槛。get_order_info返回本次读取的普通值字典，包含名称、条目、百分比、实际达标、入架、当前位置、缺项、ready、内部rinsing及第40步settled标志，不建立第二份可写清洁进度或持久化快照。

匿名[order_interface.gd](../../Scripts/UI/order_interface.gd)由session创建，ALWAYS模式负责界面和只读刷新。GameHUD/OrderTasks在左上显示本单逐件任务，右上Cleanliness为VBoxContainer，实例化两个[dish-status.tscn](../../Scenes/dish-status.tscn)信息卡；[dish_status.gd](../../Scripts/UI/dish_status.gd)只读实际清洁度／泡沫比例填充原生ProgressBar，文字单独舍入。95%线使用DishState.REQUIRED_CLEANLINESS，资格仍调用原谓词；未知隐藏两条填充，当前与不同目标分别显示，所有状态控件忽略鼠标输入。GameHUD/OrderProgress不再创建。

GameInput.orders_open区分订单详情与原Esc菜单，两者共用interface_open和GamePause。Tab通过原show_orders意图打开，打开后在_input消费Tab关闭，避免被GUI焦点导航截获；Esc或实际返回按钮也可关闭。E使用独立open_order_board意图，由DishTargeting.query_order_board重查原2米首命中；持瓶E保留归瓶优先级。界面打开清空旧移动、旋转和工具意图，场景树冻结，恢复不重放旧按住状态。订单、暂停面板及常驻HUD不重叠。

request_settlement已结算时只显示原结果；未结算时刷新get_order_info，未完成按餐具列出清洁度／入架／未知缺项，不发成功信号或修改奖励。全部完成仍由session重新验证并提交一次，成功后才发settlement_requested并展示结果。实际泡沫变化虽可能显示同一整数百分比，也不能以旧显示值决定提交金额；泡沫不拒绝已达标入架的结算。一次性保证由player_progress收据提供，不由按钮禁用或界面标志提供。

### 落地白板与场景（第38步追加，已验收）

[mobile-whiteboard.blend](../../Assets/Props/mobile-whiteboard.blend)／[GLB](../../Assets/Props/mobile-whiteboard.glb)由[build_mobile_whiteboard.py](../../Tools/build_mobile_whiteboard.py)生成。原点在地面中央，Godot中Y向上、+Z为正面；板框1.20×0.72米，整体宽1.354、深约0.487、高1.475米。Board_Pivot组织板体，Writing_Surface_Front／Back为独立UV面，Stand_Assembly与四组脚轮保持原层级，6种材质、34网格、27060三角面，无预览灯光／地面进入GLB。

两个入口通过kitchen-demo.tscn共用Models/OrderWhiteboard，位置(1.95,0,0.45)、Y旋转-90°，替代原OrderClipboard。order_interface把1400×826的只读订单SubViewportTexture绑定到正反面各自复制的StandardMaterial3D，背景、排版与横向比例匹配，UPDATE_ONCE只在显示数据变化时重绘；共享原材质不变，F6独立浏览保持空白板面。原模型与夹板制作工具保留为历史资产，不参与当前订单显示。

白板节点的blocks_player元数据使[kitchen_surface_collision.gd](../../Scripts/Interaction/kitchen_surface_collision.gd)为同一原三角面查询体增加玩家阻挡层5，最终collision_layer=20（环境4＋行走16）、mask=0。交互仍用掩码13命中真实表面并处理前景，玩家仍用掩码16；没有新粗盒或贴图碰撞，不封住支架开口。真实顶点边界核对贴地／柜体间距，PLAYER_MOVEMENT覆盖白板阻挡和各任务点通道。

[Blender厨房总场景](../../Assets/Scenes/kitchen-demo.blend)、[Blender组装器](../../Tools/build_kitchen_scene.py)与[Godot组装器](../../Tools/build_kitchen_demo.gd)同步该位置／旋转，未重建房间壳或覆盖手工玩法入口。浏览器全景相机为(0.35,2.40,4.20)，看向(0.30,0.9,0.20)，Godot垂直FOV40°；Blender对应全景相机同步，完整包含白板脚轮。

[verify_order_interface.gd](../../Tools/verify_order_interface.gd)覆盖原生进度条、已知阈值、真实清洗／冲泡沫与G／E、双面订单材质、原生文字边界、距离／遮挡、未知与未完成请求、GUI及暂停。验证脚本分别显式预加载[hud_progress_probe.gd](../../Tools/hud_progress_probe.gd)，避免旧编辑器继承缓存缺失新增父类方法；新增接口后同时核对独立进程及当前编辑器F5。实际结果与用户验收见progress.md。

### 当前完成数量（第37步，已验收）

[order_session.gd](../../Scripts/Orders/order_session.gd)提供is_dish_completed(instance_id)和get_completed_count()，按initial_order.items逐件读取当前state.dishes／slots及原实体，不维护累计值或历史入架标志。完成要求实际清洁度达标、非手持且REGISTERED，并核对本局／实例／区域权威、同一注册槽位状态、唯一占用、沥水类别、类型／尺寸、原标记及完整当前实体姿态；架外、WORLD、未知／失配或背景身份不计。泡沫、施液和四舍五入百分比不授权或阻止完成，计满不自动结算。

本局ready时仅用HandItem读取原Model局部尺寸缓存，包含杯柄并排除覆盖层，判定和进度每次重查。第38步把原实体引用补充用于手持／世界位置的信息读取，并将inventory_changed连接到统一订单界面刷新；G提交增加完成数、E拿起立即减少。重开／换单使用新state和正式条目数，不保留旧对象或计数；本功能不写入污渍、资格、占用、配置或计时。第37步原右上数量标签由第38步任务列表、详情和白板显示替代。

[verify_order_completion.gd](../../Tools/verify_order_completion.gd)用边界／异常已知数据及原盘杯实际完整擦洗、满泡沫G入架／E拿起循环检查72项当前状态判定，覆盖实际95%边界、未知／重复占用、只读、同步HUD、两种订单与重开。实际自动／图形结果和用户验收分别见progress.md。

### 订单初始化与统一重开（第36步，已验收）

[order_session.gd](../../Scripts/Orders/order_session.gd)为玩法根节点的匿名Node3D。默认initial_order是早餐之后，先复用第35步预检并核对布局位置标记，在子节点ready前移除原展示／固定任务餐具，按条目scene生成本局原盘杯、设置实例身份及初始位。将同一OrderState注入DishCarry.order_state、KitchenSlotRegistry.order_state和FaucetSwitch.state；DishCarry直接引用dishes，KitchenSlot可接收共享SlotState，DishStains／HUD／清洗／G继续读取相同对象，不另造占用或进度副本。独立组件未提供订单状态时保留原初始化方式。

start_order／restart_order经准备校验，并在未结算时完成第44步确认与执行前重查后，延迟替换整个玩法子树，先退出旧根再启动新根并同步current_scene；失败显示错误并保留现场。旧根拥有全部持物、工具、单独重力体、F／水流／泵压和模糊层，退出与释放统一清理；新树恢复配置污渍、空泡沫／施液、空手、关水、干海绵、工具／泵瓶归位及玩家出生姿态。OrderState.elapsed_seconds从0累计物理delta，根PAUSABLE使其随暂停冻结。快速重复请求受待确认上下文与pending标志约束，不生成并行新局。

订单按钮运行时加入原暂停Rows，显示当前订单、两种新局、重开及清空进度提示，第41步增加返回主菜单。按钮回调同时验证界面仍打开、自身可见且未禁用，防止隐藏菜单时GUI补发松键造成误重开；未结算时继续游戏保留现场，结算后由结果页锁定，不显示暂停菜单。第42步首盘教学随新局重新创建，第43步加入跳过与访问检查，第44步统一确认未结算的新局与退出请求。[verify_order_initialization.gd](../../Tools/verify_order_initialization.gd)覆盖真实菜单11次切换／重开、旧清洗与持物／F／G、架位、统一状态、暂停计时、拒绝保留现场与F6隔离；实际结果见progress.md。

### 正式订单与开始前入口（第35步，已验收）

[first-wash.tres](../../Resources/Orders/first-wash.tres)配置一盘教学，基础30点、首次额外20点；[after-breakfast.tres](../../Resources/Orders/after-breakfast.tres)配置两盘一杯，基础100点、首次额外25点。OrderItemConfig.scene引用原plate.tscn／mug.tscn物理包装，dish引用与其stain_config相同的原生产污渍Resource，实例身份与托盘初始位显式配置。两盘共享只读布局，区域进度各自独立；第40步结算读取这些奖励配置，第42步首盘教学复用原结算，第43步按完成／跳过派生解锁，不修改订单配置或奖励数值。

[order_preparation.gd](../../Scripts/Orders/order_preparation.gd)是匿名RefCounted，先校验配置、标识、区域／奖励数据和托盘唯一性，再按原Model局部AABB（包含杯柄）核对类型及尺寸。检查用原模板不加入场景树，完成后释放；兼容沥水位采用可重排的全体匹配，避免通用位被重复计数或贪心分配浪费专用位。全部通过才创建独立OrderState；调用方用is_valid()及errors决定是否继续，失败state为空，当前场景不变。rack_assignment是容量证明，不预占实际架位，也不强制玩家摆放次序。

第35步建立配置与预检，第36步由order_session接入实际生成／重开和统一状态。rack_assignment继续只证明兼容容量，不占用实际架位；注册器使用本局SlotState并读取原标记完整姿态放置新餐具。[verify_order_config.gd](../../Tools/verify_order_config.gd)覆盖两种正式配置、20项拒绝、共享／专用容量重排、真实厨房无副作用及配置／状态隔离；结果和用户验收见progress.md。

### 清洁节奏与独立计时（第34步，已验收）

新增[verify_cleaning_timing.gd](../../Tools/verify_cleaning_timing.gd)及UID，继承原冲泡沫专项，以真实泵压、润湿、两态接触和换工具完成盘杯清洗。独立观察节点在清洗更新后累计物理delta、记录原区域进度和实际画面帧率；鼠标驱动支持10／60 Hz，在30／120 Hz物理更新及30／120画面上限的5种组合中测量50个速率窗口，再对盘正背8区与杯底／内壁6区完整清零。完整流程区分有效接触、自动操作物理时间和墙钟时间，结果及测量边界见progress.md。

计时夹具仅在自身进程临时关闭垂直同步并恢复，隔离系统鼠标／回位事件对确定性回放的干扰；回放仍经原GameInput、DishCarry、FaucetWater和DishWashing，不注入生产进度，不改变游戏输入或增加运行时组件。[DishWashing](../../Scripts/Dishes/dish_washing.gd)本次唯一运行时调整为spray_foam_per_second=2.0，固定容量1的区域约0.5秒冲净；sponge_foam_per_second仍为1.0，污渍速率与清洁／入架判定保持。原[冲泡沫专项](../../Tools/verify_foam_rinsing.gd)同步2.0独立预期及短计时窗口；最终数据和4张完成态原图归档于Docs/scenes/kitchen-game。

### 完整清洁中断验证（第33步，已验收）

新增[verify_cleaning_interruptions.gd](../../Tools/verify_cleaning_interruptions.gd)及UID，继承冲泡沫专项的真实施液、润湿、擦洗和冲洗准备。对整套权威清洁数据作只读快照，覆盖8组盘杯／两态／左右手／30与120 Hz中的52项中断及新按键恢复；另检查润湿、施液生效边界与归位供水，核对原物品身份、稳定手位和场景／水流／泵压时钟。结果见progress.md；本步只增加验证入口，没有新增运行时组件或状态。

停止与冻结仍由原组件分别负责：GameInput结束旧使用、旋转和模式输入；DishCarry清空接触、润湿意图及当帧擦洗时间；GamePause冻结场景树及绑定过渡；FaucetWater冻结可见水流并在继续后重验供水；SoapApplication保留暂停瞬间泵头／喷流，继续后取消旧泵压而不撤销已提交资格。模式、工具、旋转、暂停和失焦后须新按键；普通工具／沉浸海绵的既定离面重入规则保持。固定归位水流可按开关恢复，不能等同于恢复手持使用或被动清洗。

当前43份验证脚本、86个唯一GDScript UID、4个着色器UID与18个输入映射；实际自动／图形检查与用户验收记录在progress.md中分别保存。

### 定点冲泡沫（第32步，已验收）

原[DishWashing](../../Scripts/Dishes/dish_washing.gd)在物理优先级3新增spray_foam_per_second，第32步初始为1.0，第34步按用户反馈调整为当前2.0。原喷头主动使用、同帧FaucetWater为HELD且flowing、有效接触及同件权威餐具／区域ID和类型匹配后，按delta减少当前区域foam_amount，夹在0与同一RegionState.FOAM_CAPACITY之间。区域认证移到污渍类型分支前，冲泡沫先于喷水不除油的返回，所以油区可冲泡沫而油渍量保持；残渣仍独立按0.30量／秒去除。

泡沫减少不改变清洁度、实际95%门槛、施液资格、初始量、权重或占用；不要求海绵湿润／施液资格，DOCKED水流不授权被动冲净。实际喷嘴水路、距离、软管、前景与暂停验证继续由原组件负责，不新增射线或状态副本。DishStains与GameHUD读取同一余量，零量隐藏原泡沫网格，切换／旋转／F／暂停／G及再拿取保留部分余量和身份。

新增[verify_foam_rinsing.gd](../../Tools/verify_foam_rinsing.gd)及UID，以实际施液、润湿、擦动和工具归回／拿取产生并冲洗泡沫，覆盖14区域、两态／两手／30与120 Hz、像素、状态隔离、拒绝与中断。旧泡沫专项只更新历史喷水保持断言；实际结果与归档图见progress.md。以下旧步骤的独立接入范围不替代本节现行冲洗行为。

### 附着泡沫（第31步，已验收）

当前清洗平衡已按用户新要求调整：[DishWashing](../../Scripts/Dishes/dish_washing.gd)保留sponge_residue_per_second=0.5和sponge_oil_per_second=0.5，将spray_residue_per_second改为0.3，新增soapy_sponge_residue_per_second=0.75。只在同帧原湿海绵、FOOD_RESIDUE及当前匹配DishState.detergent_applied成立时使用0.75；仍经原region／progress身份与类型认证后才写剩余量。水不获得施液加速，另一件未施液餐具仍为0.5；泡沫起泡独立按1.0量／秒、冲净按2.0量／秒和固定上限1处理，湿润／运动／首表面／暂停与95%门槛不变。已有[擦油专项](../../Tools/verify_oil_cleaning.gd)追加两态／两手／30与120 Hz的真实施液残渣速率、油渍对照及邻件隔离；喷水专项等待预算按配置速率估算，实际速率断言使用新0.3预期。

[StainRegionState](../../Scripts/State/stain_region_state.gd)的foam_amount使用固定FOAM_CAPACITY=1，get_foam_fraction只读夹取而不修写异常输入。[DishState](../../Scripts/State/dish_state.gd)新增get_foam_fraction／get_foam_percent，以区域foam_weight汇总0～1比例，零权重返回0；与初始污渍量、施液次数及清洁度解耦。第31步原Cleanliness标签的残留文字在第38步改为右上信息卡的独立泡沫条，未知显示未知，仍使用同一实际95%门槛。

[DishWashing](../../Scripts/Dishes/dish_washing.gd)继续消费同帧原工具接触与有效擦动。湿海绵且同一匹配DishState已施液时，当前区域foam_amount按默认1.0量／秒累积并夹在固定上限；remaining_amount为0不阻止起泡。其他区域／餐具、配置、权重和资格不变；有效手持喷水按第32步减少命中区域泡沫。原擦油专项仍检查初始量／配置／资格／占用及污渍隔离，泡沫由起泡与冲洗专项独立覆盖。

[dish_stains.gd](../../Scripts/Dishes/dish_stains.gd)保留原patches与surface_faces，新增foam_patches。泡沫网格复用本区域原裁剪ArrayMesh，独立材质读取该区域同一权威状态；[dish_foam.gdshader](../../Shaders/dish_foam.gdshader)只作法线额外0.1 mm抬高及静态气泡绘制，材质优先级1、无阴影、零量隐藏。与原污渍合计抬高0.18 mm，贴合原正背／杯内三角面，无碰撞、不进入HandItem的Model物理几何。所有网格在ready即创建，F进入时已被原ImmersionFocus遍历纳入清晰层；显隐不另改层，退出恢复。

[verify_attached_foam.gd](../../Tools/verify_attached_foam.gd)通过真实施液、润湿、擦动检查区域附着、原生像素及独立状态，另用明确不等权重数据检查聚合。默认入口、原盘杯／工具／RID、F6及生成器不改；冲泡沫由第32步专项覆盖。AI检查及用户验收状态见progress.md。

已打开编辑器可能缓存旧的StainRegionState全局类型定义，导致新常量FOAM_CAPACITY解析失败；清洗组件与新专项显式preload原stain_region_state.gd为RegionState后读取该常量，保持唯一容量来源。该问题不能由新启动的独立检查替代验证；用户报告后已在当前编辑器实际F5启动并确认停止后红色错误为0。

可读性调整继续复用原泡沫网格与状态：shader增加不对称簇状透明遮罩、两尺度气泡、由原曲面UV导数构建的切线方向及轻微法线起伏／高光；满量仍留观察空隙，不按污渍剩余量偷偷减泡沫。局部提示为手工[game-hud.tscn](../../Scenes/game-hud.tscn)的ContactStatus，在Crosshair之外以支持沉浸；[GameHUD](../../Scripts/UI/game_hud.gd)只读carry本帧contact_dish／point／normal及匹配的区域状态，未另发穿透射线。有效静止沉浸命中可读状态，但不获得清洗时间。用原HandItem投影边界将提示放在餐具／工具旁，丢失接触、松键、模式／界面变化清除，未知状态不显示已净。

新[verify_foam_readability.gd](../../Tools/verify_foam_readability.gd)验证满量下14区域的原生空隙／污渍对比及两态局部反馈；旧泡沫像素采样改为分布在原区域三角面，避免中心透明空隙被误判为“泡沫没显示”。各图形专项串行执行，避免桌面鼠标捕获争用；数量与历史结果统一见progress.md。

沉浸海绵的中央鼠标射线仍先查实体首表面；只有命中当前持有餐具且主动使用原海绵时，[DishCarry](../../Scripts/Dishes/dish_carry.gd)才调用_sponge_surface_hit。中心已在污渍内时直接保留，否则在该点切平面4／8毫米两圈采样12条射线，分别要求同一餐具首命中、法线点积至少0.85、距中心不超过约8毫米及原污渍三角足迹，选最近实际命中。中央射线被挡或离开餐具则不辅助，喷头不参与。最终实际点／法线仍唯一决定contact_region，海绵姿态、局部反馈和清洗共用；不把整块海绵AABB或泡沫外观当污渍命中。

手工HUD增加ToolAim白点，GameHUD订阅同一tool_cursor_moved：空闲／离面显示光标，主动接触显示最终contact_point投影，F退出和菜单隐藏。[GameInput](../../Scripts/Input/game_input.gd)允许沉浸海绵在表面外按住左键，并仅为海绵跨目标变化保留use_tool意图；回到首表面且有新移动可继续，离面仍_stop_contact并清空旧时间，旋转／滚轮／模式／工具／界面中断仍取消。仅新位移帧输出sponge_scrub_delta，上限由0.05改为0.12秒，解决10 Hz小幅移动少算一半时间；静止不持续去污，之后单个事件最多补0.12秒，基础0.5量／秒速率不改。[verify_sponge_aim.gd](../../Tools/verify_sponge_aim.gd)覆盖真实输入与独立物理首命中；旧[接触专项](../../Tools/verify_tool_contact.gd)对辅助点另查真实三角面、法线与范围，未放宽非辅助点和喷头精度。

### 湿海绵擦油渍（第30步，2026-12-03已验收）

[DishWashing](../../Scripts/Dishes/dish_washing.gd)复用已有物理优先级3及同一原工具接触。湿海绵、有效sponge_scrub_delta、真实首表面区域与匹配实例／类型的DishState同时有效时，OIL另检查该件detergent_applied；默认sponge_oil_per_second为0.5。只减少命中区域remaining_amount并停在0，原初始量／配置、泡沫、其他区域／餐具、湿润、施液资格及占用保持。普通擦动与沉浸新光标位移仍由DishCarry唯一授权，不新增接触射线、状态副本或输入。

整件资格不耗尽；一次正面施液可支持盘背和杯内所有油区，喷水即使对已施液餐具也不除油。无区域提示改为“污渍”；干燥、缺少施液和沉浸静止反馈继续按原因去重。组件继承场景暂停，旋转／F／G／再拿取保留同一状态；泡沫留到第31步。

[verify_oil_cleaning.gd](../../Tools/verify_oil_cleaning.gd)继承已有真实水流／擦动夹具，用真实E拿瓶、原泵压与出液取得资格，再实际润湿、归瓶及拿工具；不注入资格或清洁进度。原海绵夹具新增可选“不重开”参数以保留实际施液流程。盘正背／杯内全部区域、普通可见杯壁、条件拒绝、隔离、帧率与生命周期验证结果见progress.md。旧步骤段落保留各自验收范围。

用户于2026-12-03确认第30步验证通过。OIL_CLEANING_OK无头／Compatibility图形、12项相关无头回归、导入及默认启动通过；31份验证脚本、68个唯一GDScript UID、3个着色器UID与18个输入映射。6张代表图已归档，见[可玩入口](../scenes/kitchen-game/kitchen-game.md)及[验收记录](progress.md)。

### 单次泵压施液（第29步，2026-12-01已验收）

手工玩法入口新增[soap_application.gd](../../Scripts/Tools/soap_application.gd)的SoapApplication，显式预加载匿名WorldTools／SoapBottle，不引入新的全局类缓存依赖。物理优先级为搬运0、施液1、供水2、清洗3及污渍显示4。DishCarry.position_soap_for_pump唯一更新原瓶世界姿态，复用真实空间／近裁剪／越沿接近路径检查，瓶身也不得穿过目标餐具；杯壁由上方斜向接近，保持原喷嘴到实际接触点的出液可见。

SoapBottle.configure_pump保留原AnimationPlayer／Pump_Press并设为手动推进，SoapApplication在物理帧advance后同步原9个查询网格。0.7秒一次，7／30～13／30秒内显示独立无碰撞的SoapDose圆柱；原喷嘴+Y至0.6米内首个实体必须是同件餐具，且距本次接触点不超过2 mm。原喷嘴及原三角面决定起终点，不使用相机作为出液源，不以可见喷流代替状态判定。

每帧重查2米内原受体、类型／实例匹配的DishState、原瓶独占所有权和同一ToolState；实际出液时只写该件detergent_applied=true一次，其他清洁数据与槽位不变。长按不连发，动画中连点不重启、不排队。更换受体或路径失效即取消，E归位取消，已施液资格保持；Esc／失焦只标记中断并冻结原泵头／喷流／时间，明确继续后的首个可暂停物理帧复位旧动作，不能自动补发。HUD读取同一资格并在归位时刷新旧目标的动作提示。

[verify_soap_application.gd](../../Tools/verify_soap_application.gd)验证两盘一杯、30／120 Hz、真实原动画和动态头部碰撞、喷嘴首命中与原生流体像素、连点／长按／重复施液、污渍／泡沫／配置隔离、遮挡／距离／失配／路径与中断、F／G／再拿取、重开及F6。第30步湿海绵擦油渍已验收，第36步将这些权威资格统一绑定到本局OrderState，仍不写回共享资源。

闭合泵瓶归位改用拿起时完整静止包围体积的原生BoxShape查询，继续保留0.2 mm台面支撑容差；泵头压下时也必须预留复位高度。不以临时压下的头部三角片缓存判断归位，避免低估体积及微小瓶盖／吸管面的Jolt凸体构建失败；餐具的共享精确放置查询未改。专项以真实上方障碍验证压下时拒绝归位、复位且保持持瓶，移开后可新按E归位。

### 独占拿取泵瓶（第28步，已通过用户验收）

WorldCleaningTools在环境表面组装后，删除原SoapDispenser的旧SurfaceCollision并将同一视觉节点包装为匿名[soap_bottle.gd](../../Scripts/Tools/soap_bottle.gd)的StaticBody3D，保留原9个网格、材质、按压动画和出液节点，使用工具层8／掩码0。DishTargeting增加SOAP_BOTTLE路由和query_soap，新输入意图执行前重查2米内首个真实表面；持有原RID排除自身。

DishCarry只在EMPTY且双手为空时用HandItem创建左手安全姿态，瓶身使用单位局部朝向。实际hands派生SOAP_BOTTLE模式，并更新同一FaucetSwitch.state.soap_bottle_is_held。持瓶E始终为return_soap，不能切换龙头或拿其他物品；归位同时验证原位中心的1.5米范围／画面可见／无遮挡和真实瓶身体积空间，给台面支撑0.2 mm容差，成功后恢复原父节点及完整姿态。持瓶可走动、环顾、右键放大，Q/G/F/数字键不交换或丢瓶。暂停继承原场景所有权，新实例恢复独立未持状态。

[verify_soap_bottle.gd](../../Tools/verify_soap_bottle.gd)覆盖原件往返、环境碰撞移除、手边空间、独占组合、真实输入及E优先级、距离／遮挡／原位占用、原生可见像素、30／120 Hz与暂停／失焦／真实继续按钮、重开和F6隔离。泵压施液仍为第29步；没有另一套ToolState、物品副本或污渍状态写入。

### 湿海绵清残渣（第27步，已通过用户验收）

[DishWashing](../../Scripts/Dishes/dish_washing.gd)在既有物理优先级3处消费同一FaucetSwitch.state的海绵湿润资格及原工具接触，新增默认0.5量／秒的sponge_residue_per_second。只改匹配残渣的remaining_amount，油渍、泡沫、施液及邻区不变；供水开关不代替或清除已有湿润资格。提示按原因去重，沉浸短鼠标事件间隙不误报静止。

DishCarry.sponge_scrub_delta每帧清零，普通安全接触提供delta，沉浸有效新光标位移提供最多0.05秒的间隔；静止不输出时间，按下与中断清除旧位移。needs_sponge_motion仅用于静止提示，不授权清洗。注册杯内海绵增加逐段碰撞验证的抬高接近路线，保留实际表面、空间与近裁剪要求。新[verify_sponge_cleaning.gd](../../Tools/verify_sponge_cleaning.gd)通过真实水流润湿及输入验证，独立60 Hz鼠标驱动检查30／120 Hz，非生产调试接口。

### 喷水清残渣（第26步，已验收）

手工玩法入口新增DishWashing，使用匿名[dish_washing.gd](../../Scripts/Dishes/dish_washing.gd)，通过导出路径引用既有DishCarry与FaucetWater。物理优先级顺序为搬运0、软管1、供水2、清洗3、原污渍显示4；清洗在本帧水路／软管及真实接触验证后只消费同一次区域，材质在清洗后更新。组件继承玩法暂停，不在信号或ALWAYS回调中去污。

只允许HELD供水、原喷头主动使用、有效接触、匹配实例／类型的DishState与残渣区域；按可调spray_residue_per_second乘delta减少该区剩余量并停在0。油渍、泡沫、施液、占用与其他区域不修改，DOCKED水流及海绵不授权本步清洗。原模型、碰撞、查询、物品姿态所有权和F6不变；专项见[verify_spray_cleaning.gd](../../Tools/verify_spray_cleaning.gd)。

### 区域渐淡与清洁度显示（第25步，已通过用户验收）

DishCarry._ready按原餐具stain_config初始化dish_states，绑定同一字典引用到原dish_stains；get_dish_state验证实例ID与类型供HUD读取。污渍组件按region_id读取各自StainRegionState的剩余／初始比例，只在比例变化时更新原独立材质的remaining_fraction，不修改配置、进度或几何。物理更新继承玩法暂停。缺失或身份／类型错配保留完整污渍，零初始量透明。

GameHUD/Cleanliness原为第25步的不消费输入Label，第38步改为右上VBox与当前／目标两张信息卡；实时读取同一状态的实际条形填充、整数百分比和达标结果，菜单隐藏。架位沿用实际95%规则，不另造清洁度或槽位占用。verify_stain_fading.gd已随新显示更新为检查原生控件数值，继续覆盖渐淡、原生像素、阈值、选择和生命周期；后续清洗与泡沫职责见前文各节。

### 污渍布局、表面映射与碰撞边界（第24步）

手工plate.tscn／mug.tscn新增stain_config，引用[plate-stains.tres](../../Resources/Dishes/plate-stains.tres)和[mug-stains.tres](../../Resources/Dishes/mug-stains.tres)。配置复用DishConfig／StainRegionConfig，额外描述表面ID、源网格名、局部位置／法线和半径；各盘正背各4块，杯底2块及内壁4块，两盘一杯共22块。布局不等同完整订单或生产清洁状态。

DishBody在原Model的查询碰撞及运动体创建后，通过显式preload别名Stains创建[dish_stains.gd](../../Scripts/Dishes/dish_stains.gd)子节点。组件按指定网格裁剪原三角面，保持法线与曲面，抬高0.08 mm形成可见层；杯身与杯把绑定分开，避免污渍投到隐藏接合面。每件实例有独立patches网格／材质及surface_faces，配置只读；[dish_stain.gdshader](../../Shaders/dish_stain.gdshader)仅负责两类斑驳外观，不计算剩余量。

DishBody.get_stain_region调用组件局部表面匹配，要求法线方向、0.3 mm面距和区域三角形重心坐标同时满足。DishTargeting.query_stain_region使用当前普通实体首命中；DishCarry.contact_region仅在contact_active时从同一次contact_point／contact_normal映射。二者都不另建污渍碰撞或穿透寻找后方区域，后续清洗仍需供水／湿润／施液等资格。

HandItem._physical_visual仅对餐具读取Model，避免污渍进入搬运包围盒、薄三角形释放／架位检查及杯口物理几何。原持物遍历将所有污渍MeshInstance3D纳入沉浸前景，退出恢复；旋转、F、暂停和WORLD模拟只移动原餐具，子网格附着不变。第25步起生产DishCarry.dish_states按布局初始化为脏状态，区域配置不能默认为已洗净。

## 入口、运行文件与元数据

| 文件 | 当前作用 |
| --- | --- |
| [project.godot](../../project.godot) | 项目配置，F5默认启动main-menu.tscn，再由菜单开始订单；保存18个game_输入映射，game_rotate_close为两态中键，game_rotate为右键观察放大，game_drop为G；关闭.blend自动导入，沿用Compatibility、1600×900视口和1280×720窗口覆盖。 |
| [Scenes/main-menu.tscn](../../Scenes/main-menu.tscn)、[Scripts/UI/main_menu.gd](../../Scripts/UI/main_menu.gd) | 手工菜单入口，开始／选单／设置入口／退出；保留同一运行进度，预检通过才启动新厨房。生成器不得覆盖。 |
| [Scenes/kitchen-game.tscn](../../Scenes/kitchen-game.tscn) | 手工玩法入口，组装原输入、HUD、玩家、物理／工具／清洗与渲染组件；根order_session移除旧展示与任务节点，按订单生成盘杯，注册器读原标记摆放。保持F5/F6隔离，生成器不得覆盖。 |
| [Scripts/Orders/order_session.gd](../../Scripts/Orders/order_session.gd) | 本局生命周期、共享状态、换单／重开／下一单／返回菜单与清理；派生资格和信息，首次结算重查后提交只读结果，跨菜单和新局传递同一运行进度。 |
| [Scripts/Orders/order_tutorial.gd](../../Scripts/Orders/order_tutorial.gd) | 仅首盘订单的19阶段只读动作教学，顶部当前提示、暂停隐藏、提前完成恢复与重玩生命周期；不拥有清洁、占用或奖励权威。 |
| [Scripts/UI/order_confirmation.gd](../../Scripts/UI/order_confirmation.gd) | 未结算订单的重置／切换／跳过／退出确认；暂停中的请求、取消、原生界面与焦点，确认交回session重查执行，不拥有玩法进度或SceneTree暂停。 |
| [Scripts/State/player_progress.gd](../../Scripts/State/player_progress.gd) | 本次运行的累计点数、逐订单完成次数／首次领取、独立教学完成／跳过和逐尝试收据；派生订单访问，同步一次提交，结果深复制读取，没有长期存档。 |
| [Scripts/UI/order_interface.gd](../../Scripts/UI/order_interface.gd) | 常驻任务、Tab／白板进度和锁定的正式结果页；请求统一暂停与结果上下文，从session读取收据，路由重玩／下一单／菜单，末单禁用。 |
| [Scenes/dish-status.tscn](../../Scenes/dish-status.tscn)、[Scripts/UI/dish_status.gd](../../Scripts/UI/dish_status.gd) | 右上当前／目标餐具信息卡，独立原生双进度条、95%线、百分比和未知状态，只读且不消费输入。 |
| [Scenes/player.tscn](../../Scenes/player.tscn) | 手工维护的 CharacterBody3D 玩家，包含胶囊、眼高 1.62 m 的 ViewCamera，以及其下 CarryAnchor、RightCarryAnchor、CleanAnchor 三个锚点，挂载 PlayerController。 |
| [Scenes/kitchen-walk-collision.tscn](../../Scenes/kitchen-walk-collision.tscn) | 手工维护的 StaticBody3D，六个碰撞形状限制地面、柜体与台面、后墙及边界；仅供玩家行走阻挡，不是交互表面。 |
| [Scripts/Player/player_controller.gd](../../Scripts/Player/player_controller.gd) | 处理 GameInput 的观察和临时放大意图：玩家水平转向、相机俯仰限制、捕获恢复防突跳及 FOV 缓存/复原；原物理回调继续处理水平行走、重力和滑动碰撞。 |
| [Scenes/game-hud.tscn](../../Scenes/game-hud.tscn) | 手工 CanvasLayer：中央准星、TargetName、左右手 HandStatus、操作 HandHint、菜单与继续按钮；PlacementHint 已移除，标签不拦截输入，独立于展示器提示层。 |
| [Scripts/Input/game_input.gd](../../Scripts/Input/game_input.gd) | 未处理输入的意图分派、按住状态和鼠标模式；普通工具／E上下文、两态中键、沉浸滚轮及旧输入中断；result_open锁定结算，confirmation_open保护待确认界面并将Esc路由取消，拒绝关闭／恢复或界面滚轮捕获。 |
| [Scripts/UI/game_hud.gd](../../Scripts/UI/game_hud.gd) | 绑定输入、餐具／架位／工具／龙头目标、开关状态与持物信号，显示左右手、“当前”、G／E 提示及短时反馈；已移除预览标签和 preview_path，独立输入测试可不绑定目标、持物或龙头路径。 |
| [Scripts/Tools/faucet_water.gd](../../Scripts/Tools/faucet_water.gd)、[Shaders/faucet_water.gdshader](../../Shaders/faucet_water.gdshader) | 读取同一开关，区分归位／手持流；归位查询首表面，手持检查工作范围、同次接触、水路与软管，复用原喷嘴及单份水柱／水纹。物理时钟随暂停冻结，归位水流在背景，手持水流参与清晰前景。 |
| [Scripts/Interaction/faucet_switch.gd](../../Scripts/Interaction/faucet_switch.gd) | StaticBody3D包装原把手，正式订单共用OrderState.tools，独立组件可自建ToolState；重查E目标、转动拨杆并同步三角面，物理Tween服从暂停，不生成水流。 |
| [Scripts/Rendering/immersion_focus.gd](../../Scripts/Rendering/immersion_focus.gd) | 玩法专用 CanvasLayer，响应模式与持物信号；背景模糊、同一原持物的透明清晰视口、相机同步、灯光层与退出恢复，不拥有交互或物理状态。 |
| [Scripts/UI/game_pause.gd](../../Scripts/UI/game_pause.gd) | 玩法场景的暂停所有者，监听输入界面状态并同步 SceneTree.paused，退出时清理自身暂停；随源码提交 .uid。 |
| [Shaders/immersion_background_blur.gdshader](../../Shaders/immersion_background_blur.gdshader) | CanvasItem 屏幕纹理 mip 模糊与 focus_amount 混合，随同自己的 .uid 提交。 |
| [Scenes/kitchen-demo.tscn](../../Scenes/kitchen-demo.tscn) | 已组装的展示场景，引用房间壳、独立道具与餐具 GLB，保存摆放、灯光、环境、相机和展示提示。由 Godot 组装脚本生成，会被重建覆盖。 |
| [Scripts/kitchen_viewer.gd](../../Scripts/kitchen_viewer.gd) | 场景浏览控制：1～4 预设机位、R 复位、右键拖动、角度限制、Esc 和失焦释放鼠标。没有玩家行走或清洗逻辑。 |
| [Scripts/kitchen_viewer.gd.uid](../../Scripts/kitchen_viewer.gd.uid) | 上述脚本的 Godot 稳定资源标识元数据，随脚本保留。 |
| [Tools/build_kitchen_demo.gd.uid](../../Tools/build_kitchen_demo.gd.uid) | Godot 场景组装脚本的稳定资源标识元数据。 |
| [Tools/capture_kitchen_demo.gd.uid](../../Tools/capture_kitchen_demo.gd.uid) | Godot 截图脚本的稳定资源标识元数据。 |
| [game_input.gd.uid](../../Scripts/Input/game_input.gd.uid)、[game_hud.gd.uid](../../Scripts/UI/game_hud.gd.uid) | 第 5 步两个运行脚本的稳定资源标识，随源码保留。 |
| [player_controller.gd.uid](../../Scripts/Player/player_controller.gd.uid) | 玩家控制脚本的稳定资源标识，随源码保留。 |
| 各资产旁的 .import 文件 | Godot 导入设置和源资源映射，随资产保留；与可重新生成的 .godot 缓存不同。 |
| [AGENTS.md](../../AGENTS.md) | 仓库工作约定、固定版本、生成与验证方法、命名和提交要求。 |
| [.gitignore](../../.gitignore) | 排除 .godot、Blender 备份、日志、本地配置和构建输出，保留源模型、GLB、UID 与资产侧导入元数据。 |

原展示场景Models保存8个环境／道具实例，Dishes保存5盘2杯；F6保留原展示。玩法根在进入树时移除展示及旧任务子节点，PlayableDishes按正式订单生成1盘或2盘1杯，由注册器放入对应托盘标记，沥水架和水槽初始为空；背景装饰不加入本局任务字典。原展示相机为ViewCamera、提示为ViewerOverlay，玩法使用Player/ViewCamera，重命名须区分两个入口。

## 游戏输入与基础界面（第 5 步起）

只有可玩入口实例化 GameInput 和 GameHUD。输入通过 _unhandled_input 接入，GUI 优先消费事件；不使用全局按键轮询。现有 18 个映射，新增 G 的 game_drop；Q/E 在沉浸模式复用为旋转轴，普通 Q 无返回意图。

| GameInput 接口或状态 | 当前职责 |
| --- | --- |
| set_context、mode_changed | 同步 EMPTY、CARRYING、CLOSE_UP、SOAP_BOTTLE、TRANSITION，以及目标与工具。持有模式或工具改变清除旧使用；目标改变通常结束主操作，但普通模式已按住的 use_tool 可跨目标保留，实际接触每帧重查。 |
| command_requested | 输入意图，不等于动作成功；DishCarry接入拿取、use_tool、F、return_tool、1／2选手及G松手／架位确认，已移除place_dish／return_dish。FaucetSwitch消费toggle_faucet，SoapApplication消费pump_soap，各自重查；第38步OrderInterface消费show_orders与open_order_board，后者重新验证白板首命中。 |
| get_movement_vector、movement_changed | 归一化移动；界面、沉浸及过渡返回零，PlayerController 按物理时间读取。 |
| look_requested | 普通状态驱动 PlayerController 的直接观察；沉浸和过渡不转镜头。 |
| rotation_requested | 两态中键拖动的像素位移，拦截本次观察；DishCarry 普通旋转 selected_dish，沉浸旋转 _close_item，检查几何与近裁剪。 |
| get_dish_rotation_axis、rotation_axis_changed | 沉浸时 Q 为左、E 为右，同时按住抵消；释放、界面和模式切换清零。DishCarry 默认按每秒 90°、物理 delta 旋转。 |
| tool_cursor_moved | 沉浸中持续提供画面坐标；中键拖动时也更新光标，让自由工具跟随而不吸附餐具。 |
| carrying_dish、selected_tool | DishCarry 按真实持物同步；区分只持工具的观察放大与持餐具的旋转意图。selected_tool 在当前场景反映实际已拿工具，不代表远程生成模型。 |

普通未持工具时左键拿餐具或工具，E也可按目标拿取；持工具时左键持续use_tool，不分派拾取或放置。普通E瞄准白板打开详情，瞄准龙头把手时结束旧使用并切开关；其他目标中，持工具、未持餐具且瞄准餐具时拿到空手，其余持工具情形尝试归回，距离或遮挡不合格保持持有。持瓶E始终尝试归瓶，Tab仍可查看订单。1／2继续选择餐具，不新增映射；其他上下文及3不切换或收起实体工具。沉浸中键及Q/E只旋转，只有F返回；每个上下文动作保持单一。

右键 game_rotate：普通空手、只持工具或持瓶时发 zoom_view，持餐具时不发旋转或放大意图。中键 game_rotate_close 在普通持餐具或沉浸时发 rotate_dish；名称和映射数量不变。两态中右键释放均不结束中键旋转，沉浸右键也不终止工具使用。选择另一手或 G 会结束旧中键；沉浸滚轮先停止旧工具使用，再发调距意图。界面、失焦或持有模式切换结束放大和持续操作；只更新目标不取消放大。

GameHUD 普通状态显示中央准星及目标名称，沉浸与过渡隐藏准星、保留手位和操作提示。Esc 显示“已暂停”菜单并释放鼠标；第 18 步起场景树、物理和过渡同时冻结。Esc 或继续按钮明确恢复，普通状态捕获鼠标、沉浸保持光标可见，失焦返回不会自动继续。

## 暂停与失焦（第 18 步）

手工玩法根节点显式设为 PAUSABLE，GameInput、GameHUD 和 GamePause 设为 ALWAYS。GameInput.set_interface_open 先清除旧移动／左键／中键／Q/E／放大意图并更新鼠标，GamePause 根据 mode_changed 同步 SceneTree.paused；目标更新不会反复改暂停。玩家、自由刚体、普通工具动作及绑定在 DishCarry／ImmersionFocus 上的 Tween 都冻结，UI 和输入路由仍工作。继续只取消暂停，不恢复旧按住意图；F 过渡从同一进度继续到原目的模式，自由刚体保留原速度。

暂停信号仍可执行取消操作，因此 DishCarry 在界面打开时保留工具当前姿态，避免先跳回闲置位置再冻结。WorldCleaningTools 响应 NOTIFICATION_PAUSED，同步一次软管到当前喷头端点，随后停止物理更新。移除暂停场景时 GamePause 解除其暂停，避免下一玩法实例或独立 F6 被遗留冻结。FaucetWater 已使用同样可暂停的物理时钟；手持喷水同样冻结；后续清洁和订单更新也必须服从暂停。

## 玩家行走与碰撞（第 6 步）

PlayerController 每个物理帧读取过滤后的输入，将玩家相机的前向投影到 XZ 平面并归一化，再得到正交的左右方向；水平速度上限为 1.6 m/s。相机俯仰不参与垂直移动，重力按时间累积，move_and_slide 处理实际位移和碰撞。第 7 步已接入观察信号，行走方向随玩家的当前水平观察朝向变化。

| 配置 | 当前值与用途 |
| --- | --- |
| 出生位置 | kitchen-game.tscn 中 Player 的世界位置为（0，0.03，1.18），略高于地面后落地。 |
| 身体与相机 | 胶囊半径 0.22 m、高 1.75 m，根节点代表脚底；相机局部眼高 1.62 m，初始俯角约 26.37°。 |
| 玩家碰撞 | Player 位于物理层 2，掩码为 16；WalkCollision 位于物理层 5（位值 16），掩码为 0。 |
| 步行代理 | 地面 5×5 m，顶部为世界 Y=0；柜体与台面合用箱体，后墙及侧面、前方边界限制行走范围。尺寸对应当前房间布局，资产变化后需重新核对。 |
| 输入限制 | 菜单／失焦冻结场景和重力；未暂停的近距离及过渡只限制玩家水平输入。双手持物和沉浸已在第 10 步接入；独占持瓶已由第28步真实拿取接入并通过用户验收。 |

步行代理与交互碰撞分别维护。整柜箱体阻止身体进入操作台下方，但不描述水槽内腔或盘杯表面；真实目标射线不查询仅有玩家层2或步行代理层5的身体，另检测餐具层1与环境表面层3。普通环境查询体不进入玩家行走掩码；第38步落地白板是显式例外，其原三角面体同时含环境4与行走16，不把粗柜体代理引入交互查询。

## 鼠标观察与临时放大（第 7 步）

PlayerController 在就绪时连接观察、模式及动作信号。水平位移改变玩家根节点的 Y 轴朝向，并将角度循环归一化，允许连续转身；垂直位移只改变相机 X 轴俯仰，范围为 ±80°，不产生侧倾或位置变化。默认 look_sensitivity 为每像素 0.0025 弧度，鼠标位移不再乘帧时间。

_look_enabled 依据界面和持有模式控制观察。菜单、近距离或过渡导致允许状态变化时重新设置首包丢弃标志；恢复捕获后的首个鼠标位移被忽略，旧增量不累计。单独更新目标、工具或在允许观察的持有模式之间切换，不反复丢弃鼠标输入。普通持餐具中键旋转由输入分派层拦截观察信号。

zoom_view 按下时缓存当前相机 FOV 并收窄视野，默认从 53.7° 变为 35°；重复按下不覆盖缓存。松开或收到取消意图时恢复缓存原值。放大期间继续允许观察和行走，不修改玩家或相机位置。它与 F 拉近餐具及第 16 步已接入的沉浸滚轮距离分开，后两者均不修改 FOV。

实际运行默认空手，准星识别距离内餐具和清洗工具；普通持餐具时另可识别固定架位，其他表面供 G 物理释放查询，不显示落位预览。双手持物与沉浸由真实交互进入，持瓶已通过第28步真实交互进入并验收。后续持物状态必须使用 set_context 同步，确保旧旋转、放大和按住输入被正确结束。

## 盘杯、真实表面与持物操作（第 8～19 步）

第 8～13 步建立身份、注册、双持、预览与静态落位；第 14 步按用户修正取消普通 Q 返回及所有落位预览，改为 G 物理松手。历史实现和验收范围保留在 [progress.md](progress.md)，本节描述当前代码。

| 文件／接口 | 当前职责 |
| --- | --- |
| [dish_body.gd](../../Scripts/Dishes/dish_body.gd) | 保留原 StaticBody3D 身份与真实查询三角面；REGISTERED／HELD／WORLD、独立 motion_body 与共享几何缓存；导出近距离最小／最大距离，杯子封装覆盖默认盘子范围。 |
| [hand_item.gd](../../Scripts/Dishes/hand_item.gd) | 每手节点、实际来源类型／完整姿态／可选槽位、旋转、close_distance、真实包围盒、安全搬运姿态与薄三角查询形状；同次持有的 F 往返保留距离，旧底圈和叠放采样已删除。 |
| [mesh_surface_collision.gd](../../Scripts/Interaction/mesh_surface_collision.gd) | 从真实可见网格生成查询三角面，局部顶点乘 10、形状缩放 0.1，保持米制几何和短射线精度；不修改源 GLB 或封住孔洞。 |
| [dish_targeting.gd](../../Scripts/Interaction/dish_targeting.gd) | 世界准星范围 2 米；中央及四条偏移 0.1 mm 的平行射线取最近真实命中，处理 Jolt 共享顶点漏检。公开查询均重查并排除持物；仅架位有固定目标。 |
| [kitchen_slot_registry.gd](../../Scripts/Slots/kitchen_slot_registry.gd) | 每场景创建 3 个托盘初始点和 8 个架位的独立 SlotState，读取完整 marker 姿态、初始化占用；固定瞄准只选 DRAINING_RACK。旧水槽分类／支撑查询已移除。 |
| [dish_carry.gd](../../Scripts/Dishes/dish_carry.gd) | 两手拿取、来源与占用、selected_dish 手位、G 释放及架位提交、匹配状态引用、普通／沉浸工具、F、旋转、自由工具和 E 归回；不再执行普通 Q 返回或左键放置。 |
| [placement_rules.gd](../../Scripts/Slots/placement_rules.gd)、[placement_result.gd](../../Scripts/Slots/placement_result.gd) | 通过 check_placement → evaluate 检查注册姿态；同一真实空间函数检查松手位置。结果只读、不预留占用；旧 evaluate_surface、静态叠放高度求解与支撑依赖已删除。 |

### 碰撞、刚体与位置所有权

| 对象 | 层／掩码 | 作用 |
| --- | --- | --- |
| 原餐具查询身体 | 层 1，掩码 0 | 精确表面、杯内及杯柄孔；保留原查询 RID |
| 玩家／步行代理 | 层 2／层 5（值 16）；玩家掩码 16 | 只负责行走，粗柜体不参与餐具运动 |
| 环境／清洗工具表面 | 层 3（4）／层 4（8），掩码 0 | 使用真实几何，随所属身体姿态变化 |
| 餐具运动体 | 层 6（32），WORLD 掩码 46 | 接触环境 4、工具 8、玩家 2、其他运动体 32；排除查询身体 1 和粗柜体 16 |
| 持有餐具运动体 | 层／掩码 0，冻结 | 由原双手安全姿态控制，不继续下落 |
| 注册餐具运动体 | 层 32，掩码 0，冻结 | 保持完整标记姿态，可承受其他自由物件碰撞 |

Godot 4.7.2 使用内置 Jolt；Compatibility 渲染保持。project.godot 设置 penetration_slop=0.0005 m、speculative_contact_distance=0.002 m、position_steps=4，适配薄陶瓷。每个网格最多 32 个凸体、分解分辨率 100000、max_concavity=0.001、margin=0.0002 m，按共享 Mesh 缓存只读形状和局部姿态；专项验证物理杯口和杯柄孔均开放。

松手时原 DishBody 保留在 PlayableDishes，motion_body 成为同一世界父节点下的独立刚体，避免继承跟随节点的运动通知；原身体每物理帧跟随其完整变换。拿取冻结并收回刚体，继续移动同一原节点。额外刚体没有餐具身份，不能计作新餐具；未来订单重置需要清理两者，不仅移除可见网格。自由位置为 WORLD 与原节点姿态，不注册固定水槽槽位，也不保存静态支撑身份或上层拿取锁。

### G 松手与固定架位

GameInput 的 game_drop 绑定物理 G，普通持餐具时发出一次 drop_dish 并结束旧左键使用；按住或键盘重复不连发。普通 Q 无动作；沉浸中的 Q/E 仍旋转。没有 PlacementPreview 节点、脚本、UID、PlacementHint 标签或对应信号；PLACEMENT_SURFACE／STACKABLE_DISH 路由已移除，左键只拿取或使用工具。

DishCarry._drop_dish 先重新查询当前固定架位。有效架位通过共用判定后，_commit_placement 冻结原餐具并吸附完整姿态，同步唯一占用和匹配状态，仅清空选中手位。架位要求兼容、完整尺寸（含杯柄）、空位、来源已释放、当前 2 米范围、视锥／真实遮挡和真实最终空间。只有 DRAINING_RACK 检查实际 0.95，未知／错配状态不授权，泡沫不拒绝；托盘点不作为手动固定目标。

其余位置重查第一处真实命中，按当前餐具角度与包围盒，沿表面法线留出约 6 cm 释放余量；没有命中时在镜头前 0.8 m 松手。检查释放空间，不计算最终承托姿态，不限制为水槽内部或浅坡，不返回来源，也不自动寻找其他落点。成功后设置 WORLD、清空匹配状态的 current_slot_id／is_held，再由物理模拟下落、倾倒、滑动或堆放；被挡时保留持有并提示。同物理帧保护防止重复 G 释放另一手。

DishCarry.dish_states是权威状态引用入口，第25步为初始原餐具创建独立脏状态，第36步在正式订单中直接引用OrderState.dishes；注册器共用OrderState.slots。位置同步只改当前位置／持有，不改污渍、泡沫或施液；外观、HUD与架位继续读取相同对象。专项注入已知剩余量验证，不默认餐具洗净，也不维护第二份占用或清洁进度。

### 双持、沉浸与工具

拿取前检查空手、组合、2 米最近真实表面及安全搬运空间。REGISTERED 从 find_occupied_slot 读取唯一来源，WORLD 允许没有 SlotState；成功后解除注册占用、冻结运动体并改为 HELD。HandItem 保留实际 origin_kind、origin_pose、origin_slot_id，initial_slot_id 仅初始化，不用于返回。held_dish／origin_slot_id 只是第一件兼容读取，G 必须使用 selected_dish／get_selected_dish_item。

左右搬运锚点为相机局部（-0.28，-0.22，-0.78）和（0.28，-0.22，-0.78）米，清洗锚点默认（0，-0.015，-0.45）。F 约 0.2 秒只移动同一餐具，不移动玩家、转相机或改 FOV；第 16 步使用 HandItem.close_distance 确定清洗目标 Z，F 往返保留所选值。两态中键、沉浸 Q/E 旋转；闲置／离面／旋转后工具继续自由跟随，主动左键命中当前餐具才接触／瞄准。普通松开左键回工具手位，F 退出恢复沉浸工具手位。

第 15 步的 _transition_path_is_clear 使用保持当前餐具角度的包围盒与 cast_motion 检查平移路径，排除两手已持 RID；进入另保留清洗锚点周围的空间检查。退出须 _solve_pose 成功并通过路径检查才启动 Tween，受阻留在沉浸并提示，不使用旧 safe_pose。F 返回期间 _solve_pose 排除另一手自由工具，避免双方互挡到近镜头；普通搬运仍保留原有物品间避障，真实环境始终参与检查。过渡中忽略重复操作，第 18 步起菜单／失焦清除旧输入并冻结 Tween 与自由刚体，明确继续后完成原目的模式。

第16步的_rotate_dish选取普通selected_dish或沉浸_close_item；中键入口按当前反向映射传入，Q/E独立。每个鼠标包最多处理π弧度并拆成最多3°小步，逐步归一化基底，以包围盒和半径对应的弧线余量检查环境，要求相机局部包围盒离near至少0.015 m。普通检查另一手，沉浸排除双方以保留自由工具。受阻停在最近已通过角度，不恢复固定角度限制。_adjust_close_distance仅沉浸执行，先停止工具使用，再按盘0.40～0.56 m、杯0.36～0.52 m的范围以0.02 m调整，检查真实空间与平移路径；HandItem默认0.45 m，重新拿起建立新HandItem。沉浸表面射线增加0.1 mm足迹，仍只接受最近真实餐具命中。

世界工具包装发生在环境表面生成之后，删除原海绵／喷头碰撞再包装原模型，避免幽灵原位。普通工具目标实时查询，姿态检查近裁剪、真实空间和越沿接近路径；WORLD餐具可使用水槽越沿路线。手持喷水要求相机距喷头原位1.5米内。动态软管为16段圆柱，只缩放局部Y；第23步加入2米长度限制和餐具避让，完整环境碰撞及绳索动力学仍待后续。归位及手持供水共用FaucetWater；接触或喷水不代表实际清洗。

### 手持喷水、水路与软管（第 23 步）

FaucetWater.flow_mode 为NONE／DOCKED／HELD，flowing表示任一流态可见；润湿查询Area及touches_tool只在DOCKED有效。手持必须为原sprayer、is_using_tool()、同一开关开启、相机距home_pose原点不超过1.5米、contact_active且有当前餐具。_trace_contact从原喷嘴沿出水方向对同次contact_point重查掩码13，只有首命中同一餐具且距目标不超过2 mm才授权，排除喷头但保留其他遮挡。候选姿态用can_reach_surface预查，实际出水仍重新验证。

DishCarry唯一更新原工具姿态，喷头候选同时检查近裁剪、真实空间、水路和solve_hose；新增contact_changed在更新／结束接触时通知供水，is_using_tool()过滤界面和模式。WorldCleaningTools将原端点连成16段Bezier曲线，尝试有限侧偏路线；累计长度最多2米，6.5 mm球沿每个可见段扫掠真实餐具。无可用路线不供水，limit_pose只收限原喷头而不移动玩家；完整环境软管物理未实现。搬运、软管、供水的物理优先级依次0、1、2。

供水监听开关、持物、接触和模式，松键／离面／旋转／F停流；界面打开保留当前可见水柱与flow_time并随场景冻结，恢复重新验证且需新按左键。ImmersionFocus在持喷头时将同一stream／impact与16段软管纳入原清晰前景，退出恢复层；持海绵的归位水流仍在背景。工具脚本以显式preload的WorldTools别名供搬运、供水及专项使用，不新增全局class_name，避免当前编辑器类型缓存导致解析失败；节点名WorldCleaningTools不变。

### 润湿输入、姿态和状态（第 22 步）

DishTargeting 的 current_water／water_changed 路由真实出水目标。FaucetWater 创建与可见圆台一致的查询 Area3D，层7（64）、掩码0，不做监测；开启出水才启用，变换同步到可见水段。目标射线使用77并允许Area，原 query_surface／query_dish 和物理空间检查仍为13，液体不会变成实体阻挡或 G 落点。CLOSE_UP／TRANSITION 不覆盖 DishCarry 的目标所有权。

普通 CARRYING、持海绵且瞄准水流时，GameInput 发 wet_sponge 而非 use_tool 或 pickup_dish。DishCarry 用 _wetting 保存本次持续意图，执行前重查当前水段与遮挡，仍由它唯一更新原工具姿态；复用原空间、近裁剪和越沿路径检查，海绵上表面放在瞄准点下方，保留可瞄准的水段。关水、未命中或姿态被挡均不判湿；松开／目标变化／UI清除旧意图，暂停保留当前姿态。

FaucetWater.touches_tool 刷新当前可见水段，中心线首个实际工具表面处理零深度接触（0.2 mm 射线余量），侧面用同一圆台凸体对工具真实三角面查询（0.1 mm 余量）。不以粗包围盒或 Area 目标单独授权。有效意图和真实接触同时满足才将同一 ToolState.sponge_is_wet 设 true，发 state_changed 和一次反馈；wetting_contact_active 与餐具 contact_active 分开，后者仍false。

HUD 显示手位及世界工具的干燥／湿润，并保留原物品名与身份。状态在归回、切换、拿餐具、F 和暂停后保留；新玩法实例创建新 ToolState。完整订单重置和清洗门槛消费仍待后续，干湿不替代生产 DishState 或实际95%。

共用工具安全路径现在允许无餐具接收者，用于水流。PhysicsShapeQueryParameters3D.exclude 先构建局部 Array[RID] 再整体赋值，避免对 getter 返回数组 append 而漏掉接收餐具；普通工具接触保留原排除语义，并经回归确认。

### 归位水流所有权与动画（第 21 步）

FaucetWater 只属于手工玩法入口，位于 DishCarry 之后，持有 WorldCleaningTools 包装的同一原喷头和 Spray_Nozzle_Point。读取 FaucetSwitch.state.faucet_is_on；is_docked 同时检查 home_parent 和完整 home_pose。开关与 inventory_changed 信号即时刷新，物理回调持续刷新终点；源是否开启、头部是否归位、玩家是否主动使用是不同状态，拿起不关闭龙头，归回失败也不恢复固定出水。

水流沿真实喷嘴 +Y，以掩码 13 排除该喷头查询首个表面，最长 1.5 米；单一 CylinderMesh 缩放本地 Y 长度，保持横截面，从喷嘴连到真实终点。单一 PlaneMesh 以落点法线放置水纹。两网格本身无碰撞、无阴影；第 22 步另用同一圆台凸体创建只查询 Area3D，仍不创建清洁状态。润湿检查 flowing、主动操作与同一可见水段的实际工具接触，不能仅凭开关授权。

两个 ShaderMaterial 独立实例化、共享只读水流 Shader，flow_time 在可暂停物理回调按 delta 增长并以 TAU 循环；着色器不用 TIME，关闭／暂停不会自行流动。固定水流保持渲染层 1，随沉浸背景模糊；不加入原持物前景层。实际像素验证区分显隐和动画，暂停取样差为 0。原资产、生成器、F6 及输入映射未改。

### 龙头开关与可动表面（第 20 步）

FaucetSwitch 在 SurfaceCollision、WorldCleaningTools 就绪后，将原 Handle_Assembly 保持完整世界姿态重新挂到自身，删除 Faucet/SurfaceCollision 中同名把手形状，再用 MeshSurfaceCollision 建立自己的真实三角面，保持环境层 4、掩码 0。Handle_Base 等固定部分不旋转；Handle_Pivot 的本地 X 由 10°转至 45°，0.18 秒物理 Tween 每次更新同时同步形状，避免旧位置的幽灵遮挡。新按下可反向当前 Tween，场景暂停冻结它；不改原 GLB、生成器或 F6。

每个实例新建独立 ToolState，以 state.faucet_is_on 为开关权威值，初始关闭；F 往返、暂停与恢复不重置，重建场景才重新初始化。DishTargeting 新增 current_faucet／faucet_changed，在既有世界查询命中该体时路由 FAUCET；HUD 绑定可选 faucet_path 和 state_changed，显示下一动作。GameInput 的普通 E 对 FAUCET 优先于工具归回，FaucetSwitch 执行时重新验证实际首表面、范围与模式；过期目标不会转而误拿餐具。沉浸 E 保持旋转。

第21步FaucetWater读取同一state而不创建平行开关，第36步FaucetSwitch.state共用OrderState.tools。FaucetSwitch处理开关与海绵干湿，FaucetWater验证归位和手持水流，清洗仍另验当帧真实接触与同件资格。

### 工具接触输出与前景遮挡（第 19 步）

普通 use_tool 继续读取 DishTargeting 的最近世界命中，排除全部持物；沉浸在 DishCarry._update_close 中按光标查询，射线长度保留 1.5 米。第 19 步修复仅查 DISH_LAYER 的旧行为：改用 QUERY_MASK=13，并复制 targeting.excluded_bodies、仅从副本移除当前餐具 RID。当前餐具可命中，手中工具排除自身，前景环境及未持有工具仍遮挡；首个命中不是当前餐具时停止接触，不跳过它寻找后方餐具。原世界排除列表、物理层、背面剔除及 0.1 mm 射线足迹保持原职责。

两种模式输出同一组 contact_active／contact_dish／contact_point／contact_normal，工具姿态也用这些命中数据计算。后续区域清洗只能在 active 时消费这组当帧数据，并另验清洁资格；非激活时即使点／法线保留上次值，也不能执行清洗。本步仅明确输入约定和几何验证，没有生成生产 DishState、供水或去污逻辑。

新专项包含独立模型三角面计算，比较最前交点与法线；还将原持有工具显式移到射线上，先证明未排除的射线会命中它，再检查实际操作仍命中当前餐具。另以真实未持海绵和环境遮挡夹具验证相反边界，避免“恰好工具没挡住”的用例误通过。

### 背景模糊与清晰前景（第 17 步）

ImmersionFocus 的 CanvasLayer 为 1，低于 HUD 的 10；背景 ColorRect 与前景 TextureRect 都忽略鼠标，透明 SubViewport 禁用 GUI 输入并共享玩家的 World3D。它绘制原持物，不克隆节点、身份、状态或碰撞。持物及喷头的 16 段软管临时置于渲染层 20；主相机排除该层，避免餐具轮廓进入背景模糊。灯光临时增加渲染层 19，前景相机同时看见这两个层，保持原亮度。渲染层与物理层独立。

进入／退出方向从既有 CARRYING→TRANSITION→CLOSE_UP 变化读取，focus_amount 在 0.2 秒内混合，目标变化不重启 Tween。进入受阻不启用；第 18 步起菜单／失焦将模糊和餐具过渡同时冻结，恢复后继续原目的模式。每次 frame_pre_draw 同步原相机的完整变换、投影、裁剪、MSAA 与实际渲染尺寸；前景使用预乘 alpha 合成，保留杯柄孔洞和透明边缘。退出或场景清理恢复原网格／灯光 layers 和相机 cull_mask，停用额外渲染。第24步污渍子网格已由原持物遍历纳入相同前景层，后续泡沫也须遵循该规则。

### 验证入口

| 脚本 | 当前范围与成功标识 |
| --- | --- |
| [verify_order_confirmation.gd](../../Tools/verify_order_confirmation.gd) | 持瓶／搬运／擦洗／部分入架／自由落体／喷洗／F过渡的取消保留、重置退出与清理，输入／焦点、执行前重查、跳过资格及原生布局；ORDER_CONFIRMATION_OK |
| [verify_tutorial_unlocks.gd](../../Tools/verify_tutorial_unlocks.gd) | 全新菜单完成／跳过两条解锁路径、两次实际完整教学、泵压中跳过清理、失败保留、菜单重玩及独立重复奖励边界、访问／完成／跳过／首次记录隔离与原生布局；TUTORIAL_UNLOCKS_OK |
| [verify_order_tutorial.gd](../../Tools/verify_order_tutorial.gd) | 19阶段实际输入、原盘正背完整洗净／冲泡沫／G／结算，暂停与无效动作、独立提前已知状态、重玩清理与两盘一杯隔离、原生提示布局；ORDER_TUTORIAL_OK |
| [verify_menu_flow.gd](../../Tools/verify_menu_flow.gd) | 菜单／两单／设置入口／退出、实际结果导航、末单禁用、锁定结果、共享点数、旧持物／F／泵压／游离刚体清理及F6隔离；MENU_FLOW_OK，独立退出为MENU_QUIT_OK |
| [verify_order_settlement.gd](../../Tools/verify_order_settlement.gd) | 当前实际门槛与入架授权、拒绝不发奖、冻结／深复制结果、双击／重入／重复只提交一次、跨重开与逐订单首次资格、0点成功、结果锁定／导航和真实整单洗净／冲泡沫／G／E；ORDER_SETTLEMENT_OK |
| [verify_rinsing_score.gd](../../Tools/verify_rinsing_score.gd) | 实际泡沫评分、区域加权／餐具等权、最终取整、常规／首次分支、未知／隔离、真实重复泵压及盘杯擦洗／冲净、提交使用实际比例及重复读取冻结结果、普通面板／白板无预估；RINSING_SCORE_OK |
| [verify_order_completion.gd](../../Tools/verify_order_completion.gd) | 72项当前完成判定、实际95%边界、满泡沫、完整原盘杯擦洗与G／E循环、权威／位置／兼容拒绝、同步HUD、只读、混合数量及换单／重开；ORDER_COMPLETION_OK |
| [verify_order_initialization.gd](../../Tools/verify_order_initialization.gd) | 真实菜单11次切换／重开、共享状态、旧清洗／工具／F／G与独立刚体清理、原标记姿态、暂停计时归零、重复请求、拒绝保留现场、出生姿态及F6隔离；ORDER_INITIALIZATION_OK |
| [verify_order_config.gd](../../Tools/verify_order_config.gd) | 两种正式订单数量／奖励／原区域与权重、托盘与兼容架位容量、杯柄尺寸、共享位重排、20项明确拒绝、原场景无副作用及状态隔离；ORDER_CONFIG_OK |
| [verify_cleaning_timing.gd](../../Tools/verify_cleaning_timing.gd) | 实际物理／画面／鼠标频率独立对照、两态50个速率窗口、原盘杯全部污渍与泡沫清零、有效接触及自动流程计时、原生截图和JSON数据；CLEANING_TIMING_OK |
| [verify_cleaning_interruptions.gd](../../Tools/verify_cleaning_interruptions.gd) | 真实清洁链路52项中断、润湿／施液生效边界、F过渡暂停、原工具往返、全局清洁状态及水流／泵压时钟冻结、原输入例外与新按键恢复；CLEANING_INTERRUPTION_OK |
| [verify_foam_rinsing.gd](../../Tools/verify_foam_rinsing.gd) | 真实起泡后逐区手持冲净、14区域原生像素、加权余量、两态／左右手／30及120 Hz、污渍与资格独立、实例隔离、供水／水路／前景／状态拒绝、暂停／F／G保留与新实例；FOAM_RINSING_OK |
| [verify_soap_application.gd](../../Tools/verify_soap_application.gd) | 原泵压动画／动态头部查询／实际喷嘴首命中及原生喷流像素、单件资格与数据隔离、长按／连点／重复、距离／遮挡／失配／路径、中断及E／F／G保留、重开与F6隔离；SOAP_APPLICATION_OK |
| [verify_soap_bottle.gd](../../Tools/verify_soap_bottle.gd) | 原泵瓶真实E拿取／归位、节点与RID／网格、原位碰撞移除、双手独占、旧目标／范围／遮挡／空间拒绝、E优先级、原生持瓶像素、30／120 Hz、Esc／失焦／真实继续按钮、重开与F6隔离；SOAP_BOTTLE_OK |
| [verify_sponge_cleaning.gd](../../Tools/verify_sponge_cleaning.gd) | 实际水流润湿、7残渣／7油渍隔离、普通持续擦动／沉浸实际位移、干燥／静止／旧位移反例、两态／左右手、30／120 Hz、原生渐淡、范围／遮挡及暂停／F／G保留；SPONGE_CLEANING_OK |
| [verify_stain_regions.gd](../../Tools/verify_stain_regions.gd) | 原三角面支持、盘正背及杯内14种区域实际命中／像素、普通遮挡／范围、不穿盘面／杯壁、实例隔离、F清晰层、旋转／暂停／G及F6隔离；STAIN_REGIONS_OK |
| [verify_held_sprayer.gd](../../Tools/verify_held_sprayer.gd) | 盘杯／左右手／两态、同次真实水路、双持、关水／范围／遮挡、软管长度及餐具避让、原生像素、F／旋转／暂停恢复与归位；HELD_SPRAYER_OK |
| [verify_sponge_wetting.gd](../../Tools/verify_sponge_wetting.gd) | 原海绵真实润湿、左右手／30及120 Hz、干燥反例、输入互斥、干湿HUD、状态保留、中断／F／新实例与F6隔离；SPONGE_WETTING_OK |
| [verify_faucet_water.gd](../../Tools/verify_faucet_water.gd) | 原喷嘴起点／方向、槽内首表面／遮挡、连续开关、单份水流／喷头、左右手拿取归回、失败归回、完整归位、F、暂停与真实像素动画冻结、重建状态及 F6；FAUCET_WATER_OK |
| [verify_faucet_switch.gd](../../Tools/verify_faucet_switch.gd) | 独立初始关闭、长按／反转、E 提示／优先级、动态三角面、范围／遮挡／过期目标、持物组合、F、暂停／失焦／按钮继续和 F6 隔离；FAUCET_SWITCH_OK |
| [verify_tool_contact.gd](../../Tools/verify_tool_contact.gd) | 8组盘杯／工具／手位的普通与沉浸接触、独立模型三角面、正反面／杯内、喷嘴朝向、自身排除／前景遮挡、E 优先级与归回边界、自由移动和中断；TOOL_CONTACT_OK |
| [verify_game_pause.gd](../../Tools/verify_game_pause.gd) | 行走／放大、拿取后身份、普通／沉浸工具、两向 F／模糊、旋转、自由刚体与速度、软管端点、Esc／GUI 恢复、失焦和暂停清理；GAME_PAUSE_OK |
| [verify_immersion_focus.gd](../../Tools/verify_immersion_focus.gd) | 淡入／淡出、原身份／视角、两工具／手位、真实接触、菜单点击、失焦及层恢复；图形模式检查 12 组工具／站位／距离、2 组透明／尺寸与初步渲染耗时；IMMERSION_FOCUS_OK |
| [verify_dish_manipulation.gd](../../Tools/verify_dish_manipulation.gd) | 普通当前手中键、两态角度／距离／近裁剪、8 组盘杯／工具／手位、真实表面、障碍、F 保留与中断、30／120 Hz Q/E；DISH_MANIPULATION_OK |
| [verify_close_transition.gd](../../Tools/verify_close_transition.gd) | 40 组盘杯／工具／手位／站位朝向 F 往返，视角与状态保留、双向空间／路径、喷头原位范围、重复输入、进入／退出中断及正常手位返回；CLOSE_TRANSITION_OK |
| [verify_dish_drop.gd](../../Tools/verify_dish_drop.gd) | G 重力、盘杯在盆体／托盘／台面边缘／地面落下及再拿取、物理孔洞、来源／状态、双持、重复请求、阻止上下文、两工具及 F；DISH_DROP_OK |
| [verify_dish_placement.gd](../../Tools/verify_dish_placement.gd) | G 提交全部 8 架位、完整姿态／原身份／占用／再拿取，左键不放置、未知及实际门槛拒绝；DISH_PLACEMENT_OK |
| [verify_basin_stacking.gd](../../Tools/verify_basin_stacking.gd) | 两盘一杯真实重力／陶瓷碰撞、盆内交叠、无固定槽位与再次拿取；BASIN_STACKING_OK |
| [verify_placement_preview.gd](../../Tools/verify_placement_preview.gd) | 保留脚本名检查预览及绿／红标签已移除，瞄准不提交／预留、展示器隔离；PLACEMENT_PREVIEW_OK |
| [verify_placement_rules.gd](../../Tools/verify_placement_rules.gd) | 注册完整姿态、实际 95%／泡沫／未知状态、兼容／占用／空间／遮挡、只读与选中手位；PLACEMENT_RULES_OK |
| [verify_dish_carry.gd](../../Tools/verify_dish_carry.gd)、[verify_dual_wield.gd](../../Tools/verify_dual_wield.gd)、[verify_world_tool_use.gd](../../Tools/verify_world_tool_use.gd) | 原实例、双手、安全搬运、普通接触、F、旋转、自由工具、软管及中断；DISH_CARRY_OK／DUAL_WIELD_OK／WORLD_TOOL_USE_OK |

第29步验收时有30份验证脚本、67个唯一GDScript UID及3个着色器UID，仍为18个输入映射。第29步单次泵压施液已于2026-12-01通过用户验收；SOAP_APPLICATION_OK无头／图形及16项相关无头回归通过。第28步SOAP_BOTTLE_OK无头／图形、14项相关无头回归、导入与默认启动通过，6张捕获留在Temp并归档，用户于2026-12-01确认第28步验证通过。第27步SPONGE_CLEANING_OK无头／图形及12项相关无头回归、导入和默认启动通过；14张捕获留在Temp，6张归档。第26步喷水清残渣专项无头／图形及12项相关回归通过；第24步STAIN_REGIONS_OK无头／图形、9项相关回归、导入和默认启动通过；实际编辑器F5加载成功，整数索引提示整理后完整无头专项再次通过。来源、画面与历史性能记录见[progress.md](progress.md)。

## 配置资源与独立运行状态

### 共享配置

Scripts/Data 的类型均继承 Resource，供 .tres 文件复用。它们描述初始数据与静态规则，运行中的清洁进度、施液、泡沫、占用和工具开关不得写入这些配置。

| 文件 | 职责 |
| --- | --- |
| [stain_region_config.gd](../../Scripts/Data/stain_region_config.gd) | 污渍区域ID、类型、初始量、泡沫权重及表面ID、网格名、局部位置／法线／半径；共享配置不承载进度。 |
| [dish_config.gd](../../Scripts/Data/dish_config.gd) | 餐具类型、名称、共享模型与污渍区域配置数组。 |
| [slot_config.gd](../../Scripts/Data/slot_config.gd) | 槽位 ID、显示名称、待洗/临时/沥水类别、兼容餐具类型、maximum_dish_size 和所属 fixture_path；槽位 ID 对应 fixture 下的定位节点名。 |
| [kitchen_layout_config.gd](../../Scripts/Data/kitchen_layout_config.gd) | 厨房槽位配置集合，与具体订单内容分开。 |
| [order_item_config.gd](../../Scripts/Data/order_item_config.gd) | 单件任务餐具的实例 ID、dish共享污渍配置、scene原物理包装场景和初始槽位 ID；scene的stain_config须与dish为同一资源。 |
| [order_config.gd](../../Scripts/Data/order_config.gd) | 订单ID、名称、条目数组、基础点数及首次额外点数；仅提供只读配置，奖励提交由session与player_progress负责。 |

第 3 步建立配置与状态结构，第 9 步解析定位与占用，第 11 步组合判定，第 12 步接入水槽自由预览并移除旧临时配置。目标识别与预览本身不构成确认授权，第 14 步由 G 释放原餐具为 WORLD 或同步提交架位占用；注册判定本身仍只读，预览已删除。

### 每次订单的状态与运行进度

Scripts/State的类型均继承RefCounted，不依赖场景树或自动加载单例。每次尝试用订单及布局配置构造全新OrderState，各层按值初始化，不把可变进度写回Resource。第40步player_progress是跨本次运行各尝试共享的独立记录，不与本局dishes／slots／tools混用。

| 文件 | 职责 |
| --- | --- |
| [stain_region_state.gd](../../Scripts/State/stain_region_state.gd) | 每个区域独立的初始量快照、剩余量、类型、泡沫量和权重。 |
| [dish_state.gd](../../Scripts/State/dish_state.gd) | 单件餐具的实例 ID、类型、当前槽位、是否手持、施液资格及独立区域状态字典；按当前区域量计算实际清洁度、整数显示值和清洁度达标结果。 |
| [slot_state.gd](../../Scripts/State/slot_state.gd) | 槽位身份、类别和当前占用者 ID；不实现碰撞、吸附或完成资格。 |
| [tool_state.gd](../../Scripts/State/tool_state.gd) | 工具选择、海绵干湿、龙头开关与泵瓶持有状态；新建时分别为收起、干燥、关闭和归位。 |
| [order_state.gd](../../Scripts/State/order_state.gd) | 按实例／槽位ID建立dishes和slots、创建本局ToolState并初始化占用；elapsed_seconds初始0，由当前玩法根累计。第36步实际组件共享这些引用，重开创建全新状态；构造检查重复身份、缺位和重复占位。 |
| [player_progress.gd](../../Scripts/State/player_progress.gd) | 持有本次运行points、completed_orders、first_rewards_claimed、tutorial_completed／tutorial_skipped及逐尝试结果；由完成／跳过派生订单访问，新根显式共享或独立创建，按尝试只提交一次，返回深复制收据，不保存进行中的订单或写入文件。 |

第35步order_preparation在容量和配置通过后创建OrderState，第36步session将其绑定到实际玩法，持有／清洗、注册器与龙头共用dishes／slots／tools，换单或重开创建整套新状态。elapsed_seconds由当前根累计，暂停时冻结、成功结算后停止；第37步当前完成数由实体与状态即时派生，不在OrderState另存累计值。第39步评分仍只读计算，第40步奖励／完成记录与快照提交到独立player_progress，当前入架变化不反向改写旧结果。原Examples保留，长期存档尚未接入。

### 清洁度读取接口（第 4 步）

清洁度由当前区域数据即时推导，不另存可变进度百分比。各区域的剩余量在计算时限制于 0 与自身初始量之间，再按剩余总量与初始总量计算；无初始污渍时为 100%，极小的正初始量仍按非零处理。读取不修改区域数据，泡沫量、泡沫权重和施液资格均不参与计算。

| DishState 接口 | 职责 |
| --- | --- |
| get_cleanliness | 返回 0～1 的实际清洁度，供规则及后续进度显示使用。 |
| get_cleanliness_percent | 返回四舍五入后的整数百分比，只供显示。 |
| meets_cleanliness_requirement | 将实际值与 REQUIRED_CLEANLINESS（0.95）直接比较，不以整数显示或近似相等判断。只代表清洁门槛，不包含槽位兼容、占用、距离或遮挡。 |

94.9%、95%、95.1%的整数显示均为95%，但只有后两者达标。第11步已在共用判定中使用该门槛，G架位确认及未来完成统计继续复用；第25步HUD已读取同一状态显示清洁度和达标文字，已通过用户验收，G物理松手与架位确认已在第14步验收。

### 验证配置与脚本

| 文件 | 职责 |
| --- | --- |
| [plate-config-example.tres](../../Resources/Examples/plate-config-example.tres) | 验证用餐盘配置，引用现有模型，含正面残渣、正面油渍和背面油渍数据。 |
| [mug-config-example.tres](../../Resources/Examples/mug-config-example.tres) | 验证用马克杯配置，引用现有模型与杯内两类污渍数据。 |
| [layout-config-example.tres](../../Resources/Examples/layout-config-example.tres) | 验证用布局，包含 3 个托盘位及各 1 个盘、杯沥水位；不是全厨房槽位清单。 |
| [order-config-example.tres](../../Resources/Examples/order-config-example.tres) | 验证用两盘一杯条目，两件盘子共享同一份 DishConfig；点数 100 和首次额外点数 25 只用于检查配置隔离，不代表正式订单平衡。 |
| [Tools/verify_runtime_state.gd](../../Tools/verify_runtime_state.gd) | 构造多份运行状态，修改及删除其中一份的进度、泡沫、位置、占用、工具和集合内容，检查其他实例、新状态与源配置。成功输出 RUNTIME_STATE_OK、退出 0，失败报告原因并退出 1。 |
| [Tools/verify_cleanliness.gd](../../Tools/verify_cleanliness.gd) | 用内存配置检查加权清洁度、零污渍、越界与只读行为、泡沫独立、整数显示及实际 95% 门槛；不依赖模型加载。成功输出 CLEANLINESS_OK、退出 0，失败报告原因并退出 1。 |
| [Tools/verify_game_input.gd](../../Tools/verify_game_input.gd) | 独立 SubViewport 注入键鼠事件，检查 18 个映射、普通工具及 1／2 手位上下文、G、两态中键与右键释放隔离、重复输入、移动与鼠标信号、HUD 布局及 GUI 消费；成功输出 GAME_INPUT_OK、退出 0，失败报告原因并退出 1。真实窗口捕获与失焦另作图形检查。 |
| [Tools/verify_player_movement.gd](../../Tools/verify_player_movement.gd) | 加载真实可玩场景，注入移动意图并运行物理帧，检查出生、相机、方向、斜向速度、30/120 Hz 物理频率、模式限制、碰撞和任务区通路；约 20 秒，成功输出 PLAYER_MOVEMENT_OK 并退出 0，失败退出 1。 |
| [Tools/verify_mouse_look.gd](../../Tools/verify_mouse_look.gd) | 加载真实可玩场景，注入鼠标及移动事件，检查水平转身、俯仰、模式锁定、恢复、边走边转、右键放大及中断复原；再单独载入旧展示器回归右键拖动和机位。成功输出 MOUSE_LOOK_OK 并退出 0，失败退出 1。 |
| [Tools/verify_dish_targeting.gd](../../Tools/verify_dish_targeting.gd) | 加载真实可玩场景，检查三件身份与姿态、盘杯表面法线及变换、孔洞和内腔、距离、放大不延长距离、真实遮挡、查询层、HUD 中断恢复及展示器隔离；只改内存，成功输出 DISH_TARGETING_OK 并退出 0，失败退出 1。 |
| [Tools/verify_kitchen_slots.gd](../../Tools/verify_kitchen_slots.gd) | 检查 11 项正式配置、完整姿态、独立占用及同时摆放的网格边线／最低点承托，确认无固定水槽标记，保留施液瞄准意图与展示器隔离；只改内存，输出 KITCHEN_SLOTS_OK、退出 0，失败退出 1。 |

上述 11 个数据类与现有十七份验证脚本各有同名 .gd.uid，随源码提交；预览、放置、普通工具、双持／搬运、F 切换及旋转／调距专项见前节。Examples 验证用 .tres 不被主场景加载，正式 kitchen-layout.tres 已由 KitchenSlots 加载；先导入新增类型，再按 [progress.md](progress.md) 重跑验证。

## 总场景组装和截图工具

| 文件 | 输入、输出与职责 |
| --- | --- |
| [Tools/build_kitchen_scene.py](../../Tools/build_kitchen_scene.py) | 通过 Blender 读取灰盒和已有独立 .blend，保留房间结构、追加正式道具并按槽位摆餐具；输出 Assets/Scenes/kitchen-room-shell.glb、Assets/Scenes/kitchen-demo.blend 和四张 Blender 场景预览。它不生成 Godot 主场景。 |
| [Tools/build_kitchen_demo.gd](../../Tools/build_kitchen_demo.gd) | 在 Godot 资源导入后加载独立 GLB，按槽位完整变换摆放餐具，创建灯光、相机及查看提示并绑定浏览脚本，覆盖 Scenes/kitchen-demo.tscn。 |
| [Tools/capture_kitchen_demo.gd](../../Tools/capture_kitchen_demo.gd) | 在图形模式实例化现有展示场景，调用两个预设视角，覆盖 Docs/scenes/kitchen-demo/godot-player.png 和 godot-overview.png；不重建场景，不支持无头截图。 |

生成依赖按“独立资产源文件及导出 → Blender 总场景与房间壳 → Godot 导入 → Godot 场景组装 → 运行或截图”理解。只改独立 GLB 后可重新导入该资源；若槽位、节点名或摆放变化，还需同步组装逻辑。不要假定修改 Blender 总场景会自动改变 Godot 中的独立实例。

现有三个总场景工具不覆盖 kitchen-game.tscn、game-hud.tscn、player.tscn、kitchen-walk-collision.tscn、kitchen-slots.tscn、盘杯封装、正式布局配置、项目配置或新增运行脚本。若生成器改变尺寸、节点或路径，须同时核对步行代理、出生点、注册路径、水槽真实形状与自由支撑及两个入口。

## 独立资产生成器

以下 Python 文件通过 Blender 运行，生成相应源模型、GLB 与资产预览；不可用普通 Python 代替。生成器可能覆盖既有输出，手工修改须先保护并同步到对应生成逻辑。

| 文件 | 职责及主要资产 |
| --- | --- |
| [Tools/build_kitchen_graybox.py](../../Tools/build_kitchen_graybox.py) | 制作原操作区灰盒、房间与定位参考，输出 Assets/Graybox 下的 kitchen-workstation 源文件和 GLB；总场景组装从其 .blend 读取结构。 |
| [Tools/build_standard_plate.py](../../Tools/build_standard_plate.py) | 标准餐盘的几何、材质、定位与预览，输出 Assets/Dishes/plate-standard。 |
| [Tools/build_standard_mug.py](../../Tools/build_standard_mug.py) | 开口马克杯、杯柄、定位与预览，输出 Assets/Dishes/mug-standard。 |
| [Tools/build_standard_sponge.py](../../Tools/build_standard_sponge.py) | 海绵两层结构、材质烘焙、压缩表现资源和预览，输出 Assets/Tools/sponge-standard 及贴图；没有干湿玩法判定。 |
| [Tools/build_sink_countertop.py](../../Tools/build_sink_countertop.py) | 水槽、排水口和开孔台面的几何与安装参考，输出 Assets/Kitchen/sink-countertop。 |
| [Tools/build_faucet.py](../../Tools/build_faucet.py) | 龙头、可移动喷头、把手、出水定位与软管展示形态，输出 Assets/Kitchen/faucet-pullout；不实现供水开关或清洁，运行时视觉跟随由 WorldCleaningTools 接入。 |
| [Tools/build_soap_dispenser.py](../../Tools/build_soap_dispenser.py) | 泵瓶、活动泵头、按压动画与出液定位，输出 Assets/Tools/soap-dispenser；历史接液预览不等于现行拿瓶施液玩法。 |
| [Tools/build_rack_and_tray.py](../../Tools/build_rack_and_tray.py) | 在共用 .blend 中制作沥水架与托盘，分别导出 dish-rack.glb、dirty-tray.glb，配置 6 盘 2 杯和 2 盘 1 杯姿态并检查几何。 |
| [Tools/build_order_clipboard.py](../../Tools/build_order_clipboard.py) | 墙上夹板与可替换纸面，输出 Assets/Kitchen/order-clipboard；静态示例纸面不是订单管理器。 |
| [Tools/build_order_paper_textures.ps1](../../Tools/build_order_paper_textures.ps1) | 在 PowerShell 中生成订单纸面贴图，供夹板模型使用。 |
| [Tools/build_mobile_whiteboard.py](../../Tools/build_mobile_whiteboard.py) | 根据参考图建立带脚轮的双面落地白板，输出Assets/Props中的blend／GLB与Temp预览；几何检查包含法线、闭合、单位比例、原点贴地和独立UV，不生成玩法或修改厨房文件。 |

## 源模型与运行资产

每对同名 .blend 与 .glb 中，前者为可编辑源文件，后者为 Godot 的导入输入。共用源文件及总场景的例外在表中注明，运行时不要把编辑源当作游戏逻辑。

| 文件 | 作用 |
| --- | --- |
| [Assets/Graybox/kitchen-workstation.blend](../../Assets/Graybox/kitchen-workstation.blend) | 原灰盒源场景，提供结构、相机、锚点与早期布局，是 Blender 总场景生成器的输入。 |
| [Assets/Graybox/kitchen-workstation.glb](../../Assets/Graybox/kitchen-workstation.glb) | 灰盒导出版本；当前 Godot 主场景不直接引用它。 |
| [Assets/Scenes/kitchen-demo.blend](../../Assets/Scenes/kitchen-demo.blend) | 追加独立资产后的 Blender 总场景，用于编辑检查与离线预览；独立源资产更新后需重新组装。 |
| [Assets/Scenes/kitchen-room-shell.glb](../../Assets/Scenes/kitchen-room-shell.glb) | 房间壳、柜体、背景和临时海绵支架导出，是 Godot 房间实例来源。 |
| [plate-standard.blend](../../Assets/Dishes/plate-standard.blend)、[plate-standard.glb](../../Assets/Dishes/plate-standard.glb) | 标准餐盘源模型和运行导入资产，由原展示器与可玩盘子场景共享；第 8 步未改模型。 |
| [mug-standard.blend](../../Assets/Dishes/mug-standard.blend)、[mug-standard.glb](../../Assets/Dishes/mug-standard.glb) | 标准马克杯源模型和运行导入资产，由展示器与可玩杯子场景共享，保留杯内与杯柄形状；第 8 步未改模型。 |
| [sink-countertop.blend](../../Assets/Kitchen/sink-countertop.blend)、[sink-countertop.glb](../../Assets/Kitchen/sink-countertop.glb) | 水槽、开孔台面和安装定位。 |
| [faucet-pullout.blend](../../Assets/Kitchen/faucet-pullout.blend)、[faucet-pullout.glb](../../Assets/Kitchen/faucet-pullout.glb) | 原龙头、喷头、把手与软管资源；运行时已接入动态跟随、开关、归位／手持出水及2米软管限制／餐具避让，完整环境软管物理仍待实现。 |
| [soap-dispenser.blend](../../Assets/Tools/soap-dispenser.blend)、[soap-dispenser.glb](../../Assets/Tools/soap-dispenser.glb) | 泵瓶模型、按压动画及出液节点；第28步原瓶独占拿取与归位已验收；第29步已接原动画与喷嘴施液，已通过用户验收。 |
| [sponge-standard.blend](../../Assets/Tools/sponge-standard.blend)、[sponge-standard.glb](../../Assets/Tools/sponge-standard.glb) | 海绵模型、材质及形态资源；尚无湿润或擦洗状态。 |
| [dish-rack-and-tray.blend](../../Assets/Kitchen/dish-rack-and-tray.blend) | 沥水架和托盘共用的编辑源文件。 |
| [dish-rack.glb](../../Assets/Kitchen/dish-rack.glb) | 沥水架独立导出，含 Rack_Slot_01～06 和 Rack_Cup_Slot_01～02 定位节点。 |
| [dirty-tray.glb](../../Assets/Kitchen/dirty-tray.glb) | 托盘独立导出，含 Dirty_Plate_01、02 和 Dirty_Mug_01 定位节点。 |
| [order-clipboard.blend](../../Assets/Kitchen/order-clipboard.blend)、[order-clipboard.glb](../../Assets/Kitchen/order-clipboard.glb) | 夹板源模型与独立导出，纸面显示静态内容。 |

Assets/Tools/Textures 中 sponge-foam、sponge-pad 各自的 basecolor、normal、roughness PNG 分别提供海绵两层的颜色、法线和粗糙度。Assets/Kitchen/Textures/order-paper-blank.png 与 order-paper-breakfast.png 提供空白和早餐示例纸面。资产目录中带模型前缀的伴随 PNG 以及其 .import 属于导出、导入依赖，不能仅按内容相似判定为可删除重复文件；以模型实际引用为准。

## 文档及预览文件

| 文件或文件组 | 作用 |
| --- | --- |
| [game-design-document.md](game-design-document.md) | 当前目标玩法与验收规则，包括 WASD、两种持有状态、清洗、泡沫评分与 MVP 边界；不能据此推断功能已完成。 |
| [tech-stack.md](tech-stack.md) | 固定工具链、运行状态与配置分离、交互、存档和验证方案。 |
| [implementation-plan.md](implementation-plan.md) | 62个实施步骤与对应验证条件；不逐步重复记录完成状态或测试结果。 |
| [progress.md](progress.md) | 实际完成记录、测试执行者及来源、当前状态与后续衔接。 |
| [architecture.md](architecture.md) | 当前文件职责、依赖和重建边界；新增或改变职责时更新。 |
| [Docs/README.md](../README.md) | 文档导航，连接 memory-bank、资产说明、场景说明与参考图。 |
| [Docs/kitchen-asset-plan.md](../kitchen-asset-plan.md) | 资产制作范围与交付进度，包括原操作区灰盒说明。 |
| [厨房场景说明](../scenes/kitchen-demo/kitchen-demo.md) | 现有展示场景的打开方式、位置、布局、重建步骤与历史验证。 |
| [可玩入口说明](../scenes/kitchen-game/kitchen-game.md) | F5/F6、当前操作、普通工具、F 沉浸及空间／中断验证、G 物理松手、固定架位、命令、验收来源与画面。 |
| [餐盘说明](../assets/plate-standard/plate-standard.md)、[马克杯说明](../assets/mug-standard/mug-standard.md) | 对应餐具尺寸、原点、节点和资产接入说明。 |
| [海绵说明](../assets/sponge-standard/sponge-standard.md)、[泵瓶说明](../assets/soap-dispenser/soap-dispenser.md) | 工具结构、动画或形态、定位、材质与历史预览。 |
| [水槽说明](../assets/sink-countertop/sink-countertop.md)、[龙头说明](../assets/faucet-pullout/faucet-pullout.md) | 安装、开孔、活动部件、喷嘴及软管接入限制。 |
| [架与托盘说明](../assets/rack-and-tray/rack-and-tray.md)、[夹板说明](../assets/order-clipboard/order-clipboard.md) | 槽位、兼容几何、纸面和安装说明。 |
| Docs/assets 中的预览 PNG | 对应生成器输出的模型与操作姿态图，供视觉对照，不是运行状态证明。 |
| Docs/scenes/kitchen-demo 下的厨房预览 PNG | kitchen-demo- 前缀为 Blender 预览，godot- 前缀为 Godot 图形模式截图；生成脚本会覆盖对应文件。 |
| Docs/references 中的 PNG | 美术和布局参考，不是场景生成输入或玩法配置。 |
| [Docs/.gdignore](../.gdignore) | 将文档及预览目录排除在 Godot 资源导入之外。 |

文档维护遵循用户约定：每步在用户验收通过后默认只更新progress.md与architecture.md；设计文档、实施计划和技术栈仅在对应玩法、实施安排或技术选择确有变化时修订，不例行复制进度、测试或归档记录。

## 已确认的架构洞察

1. **展示输入与玩家控制分别接入。** 浏览脚本用数字键切机位、右键拖相机；可玩入口用独立 GameInput 分派动作，并已接入行走、鼠标直接看向和临时放大，继续清除根浏览脚本并隐藏展示提示。两个入口的鼠标行为分别回归，不把展示器操作改成游戏操作。
2. **场景生成器拥有其输出。** Godot 组装脚本会覆盖主展示场景，Blender 组装脚本会覆盖总场景、房间壳与预览。直接改生成结果而不处理生成器，重建会丢失改动；独立可玩逻辑应避开这些覆盖路径。
3. **固定架位与自由物理分别处理。** 架位读取完整 marker，不再加半高；其余位置由 G 释放后的重力与碰撞决定。自由运动不注册水槽槽位，不恢复旧自动返回或预览。
4. **共享配置不承载可变进度。** 同一 DishConfig 可以服务多件盘子；每件区域状态、每次订单字典及 ToolState 均独立创建。第 3 步验证包含数值修改和删除集合元素，避免只检查顶层对象不同而遗漏嵌套数据共享。
5. **可见几何与步行碰撞分别维护。** 第 6 步使用玩家专用代理验证通路，第 8 步另按实际网格生成交互表面并加入距离判断。碰撞尺寸、出生点和固定盘杯姿态对应当前布局，资产或生成布局变化后需分别核对。
6. **资产动画不等于玩法状态。** 泵头动画、喷嘴定位、软管展示形态和海绵形态均可复用；实际供水、湿润、施液、去污、起泡和冲净仍须各自验证资格，不能由外观代替授权。历史资产说明与现行设计冲突时，以现行玩法规则为准，几何约定仍须遵守。
7. **性能目标与当前配置分开记录。** 开发机 1080p 默认画质、稳定 60 FPS 是后续测量目标；现有窗口配置和第 1 步展示验收不能证明该目标或最低配置已经满足。
8. **显示值与规则值分开。** 清洁度直接从区域状态计算，四舍五入只用于显示；实际 95% 门槛独立于泡沫及持有状态。清洁度达标不等于完整入架资格，后续槽位规则还需组合距离、兼容、占用和遮挡等条件。
9. **区域边界在汇总前处理。** 分别限制每个区域的剩余量，避免一处负值抵消另一处污渍；计算时限制范围但不改写进度。污渍初始量是清洁度权重，foam_weight 仅留给泡沫汇总，不能混用。
10. **输入意图与执行结果分开。** GameInput 只决定操作意图，目标需经世界查询筛选，消费者仍须验证并执行。PlayerController 已读取分派后的向量，后续扩展不能用全局按键轮询绕过 UI、近距离或过渡限制。
11. **界面消费与持续输入都要处理。** _unhandled_input 避免按钮点击落到场景，模式切换另清除按住状态并发送停止通知；只隐藏菜单或只释放鼠标不足以结束已启动的工具使用。独立输入验证通过真实 GUI 消费检查这条边界，窗口捕获仍由图形验收确认。
12. **身体阻挡与表面命中分层。** 玩家使用层 2、步行代理使用层 5；第 10 步世界查询掩码 13 检查餐具层 1、环境层 3 及工具层 4，防止整柜代理封住水槽。真实环境和前景餐具仍阻挡目标，不能为方便拾取而只检测餐具层。
13. **临时镜头效果需要中断复原。** 右键放大缓存按下前的 FOV，由输入层统一在松开或模式中断时发送停止意图。镜头控制器恢复原值，不能用固定默认值覆盖当前视野，也不能让重复按下污染缓存；餐具拉近仍是另一套位置操作。
14. **物理与交互都需验证小模型。** Jolt 的薄陶瓷接触容差和 10 倍查询形状分别验证；共享顶点采用 0.1 mm 射线足迹取最近真实面。不能用封闭杯口／杯柄或延长交互距离掩盖几何错误。
15. **识别对象与执行动作分开。** 目标名称不构成释放授权；G执行时重查架位或真实表面与释放空间，不读旧预览。正式订单生成也须先通过配置、容量和真实标记预检。
16. **占用只能有一份权威记录。** 第36步正式订单中注册器共用OrderState.slots，持有和清洗共用同一dishes字典；独立组件可保留自建状态的用法。重开切换到整套新状态，不旁路为第二份占用；初始槽位ID、当前位置和最近拾取来源仍是不同概念。
17. **分别验证注册姿态和真实运动。** 架位专项检查完整姿态与占用，松手／堆放专项检查盘杯下落、碰撞、孔洞、落稳与再次拿取。几个静态样例不能代替物理专项或整场景性能验收。

18. **手位身份与操作角色分开。** 第一件左手、第二件右手，餐具可以在任一侧；F 从一餐具一工具组合识别角色，不交换实例。归回后不搬动另一件，双餐具放置按 1／2 显式选中手位，不使用第一件兼容读取。
19. **世界目标与沉浸表面各有所有者。** DishTargeting 只在世界模式写入目标，沉浸时 DishCarry 写入当前餐具的操作命中。两个组件互相清空上下文会造成持物时选不中或持续使用被递归取消。
20. **闲置移动与清洁资格分开。** 自由工具位置由画面光标决定，主动表面接触由左键和真实命中决定；恢复旋转或离开表面不应让工具自动吸附或回手位。contact_active 不能绕过后续干湿、供水、施液与区域判定。
21. **局部长度缩放不能写成世界轴缩放。** 软管圆柱先对齐管段，再只缩放局部 Y。世界 Y 缩放会将倾斜管段拉成长条；回归检查实际首尾连续及横截面，比只检查管段数量更能捕捉这个错误。
22. **接入可动工具时移走旧遮挡。** 原模型的环境碰撞是就绪快照，拿走可见头部还保留旧形状会产生幽灵遮挡；独立工具需连同真实形状移动，保留固定龙头和归位节点。
23. **按实际能力记录提前接入。** 用户追加需求提前实现了部分沉浸与工具操作，各编号步骤仍分别验收；旋转、模糊、暂停和工具接触回归已于第 16～19 步通过，供水和去污继续按计划实施。用户通过当前原型不等于整个 MVP 已完成。
24. **按住意图与本帧接触分别维护。** 普通模式扫过空处只停止本帧接触，保留按住以便重新命中；模式、工具、界面和失焦仍结束意图。沉浸维持原有目标清除规则，不能把普通模式的续用行为扩散到所有上下文。
25. **不同鼠标职责独立绑定。** game_rotate_close 保留名称并负责两态中键，game_rotate 负责普通符合条件时的右键放大；无关按钮的释放不能终止中键旋转，恢复菜单也不能恢复旧旋转或左键使用。
26. **判定结果不构成位置预留。** 可放置结果只描述查询时的快照；占用、遮挡或选中手位变化后必须重新调用，确认前不移动节点、不修改占用。未知清洁状态必须明确拒绝入架，不能用显示整数或默认完全清洁绕过真实门槛。
27. **切换的路径与返回结果都要验证。** F 终点有空间不代表途中无障碍；退出求解失败不能复用旧安全姿态。自由工具还可能挡住另一手的返回查询，需在 F 的手位恢复中排除双方，再对真实环境做避障。图形检查和工具移到不同侧后的完整往返用于捕捉这种互挡，普通搬运不因此移除物品间避障。
28. **旋转和调距的边界按真实几何检查。** 允许翻面不等于允许穿过环境；转动小步加半径余量检查弧线，滚轮同时检查类型范围与平移路径，实际模型顶点用于近裁剪验证。近距离距离属于本次 HandItem，不改共享配置或 FOV；中键统一后，右键释放不能取消它，手位选择和 G 则须清除旧旋转。
29. **合成效果需与原画面比较。** 独立相机还会裁剪灯光实例，透明视口须按预乘 alpha 合成；既检查背景确实变模糊，也比较原持物的亮度、边缘与单次渲染基线。视口纹理报告尺寸与实际像素可能不同，窗口缩放后须用真实捕获核对，退出逐项恢复原层及相机掩码。
30. **冻结需要一致的最后姿态。** 清除使用意图不等于先移动工具；信号回调即使在暂停时仍可能执行。暂停前保留工具姿态，并将跟随软管同步到同一端点，再冻结后续更新；不仅验证“没有继续变化”，也检查冻结画面中的连接关系。
31. **接触按最近表面验证，而非只看工具贴上了。** 只查询餐具层会越过前景环境；排除自身时须保留未持工具，并从复制的排除列表中放回当前餐具。用独立模型三角面计算核对公共接触点／法线，后续清洗消费同一命中且必须检查 active，不重新穿透取面。
