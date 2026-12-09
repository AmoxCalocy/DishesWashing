# 厨房可玩入口

> 第1～44步及追加需求｜2026-12-09｜用户已确认验证通过；下一步第45步补齐操作声音和文字反馈

打开[project.godot](../../../project.godot)，导入后按F5进入[主菜单](../../../Scenes/main-menu.tscn)，开始订单后载入[kitchen-game.tscn](../../../Scenes/kitchen-game.tscn)。独立展示器仍可打开[kitchen-demo.tscn](../../../Scenes/kitchen-demo.tscn)按F6，使用1～4、R、右键拖动和失焦释放。

## 首盘教学

首次按“开始游戏”，或从订单选择进入“初次清洗 · 1 盘教学”，顶部每次只显示当前一条提示。依次学习WASD、直接鼠标观察、走近拿盘、G物理松手与固定架位、开水润湿、拿泵瓶施液并归位、普通擦洗、F近距离、喷头冲残渣、湿海绵擦油、反向中键拖动／Q/E翻面、清洗正反面、冲泡沫、入架和结算，共19阶段。

提示在对应真实有效动作后推进，暂停与订单界面打开时隐藏，不挡鼠标操作。提前完成过的动作按当前提示重新练习；已经清除的污渍／泡沫可用新的有效擦洗／喷洗确认。重玩从第一条重新开始，两盘一杯不显示教学；第43步已加入下面的跳过与解锁。

第42步原生预览：[首条提示](step42-first-hint.png)、[近距离翻转练习](step42-close-rotation.png)及[实际清洗入架后引导结算](step42-ready-to-settle.png)。三图来自实际动作完整教学检查，未注入清洁进度或教学阶段；首图保留加入Esc跳过说明前的文案。自动、图形与用户验收来源见[开发进度](../../memory-bank/progress.md)。

```powershell
& 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script Tools/verify_order_tutorial.gd
& 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe' --path . --script Tools/verify_order_tutorial.gd -- --capture
```

成功标识ORDER_TUTORIAL_OK，要求退出0且无脚本错误；独立已知状态边界与真实完整清洗分别验证。

## 跳过、解锁与重玩教学

新进度仅可选择初次清洗，“早餐之后”会显示完成或跳过教学后解锁。可完成教学订单并结算来解锁，也可在教学中按Esc，选择“跳过教学，开始早餐之后”并确认后进入两盘一杯。跳过不结算本次教学、不发奖，也不占用首次奖励资格。

第44步起，点击跳过先显示确认，确认后才进入两盘一杯并记录跳过；取消保留本局和原资格。

返回主菜单的订单选择后，可选已解锁的早餐之后，或点击“重玩教学 · 1 个餐盘”重新练习。跳过后第一次真实完成教学订单仍有适用的首次奖励；之后每次新尝试可获基础奖励，首次额外不重复。完成、跳过历史和首次领取分别保留，不相互替代；当前仅在本次运行内保留，退出或重新F5尚不保存。

第43步原生预览：[新进度锁定](step43-locked-orders.png)、[暂停跳过入口](step43-skip-pause.png)、[跳过后的解锁与重玩](step43-unlocked-orders.png)及[跳过后真实完成结算](step43-completed-after-skip.png)。结果图来自原盘正背实际清洗、冲净和入架；重复基础奖励另用明确就绪夹具验证，来源分见开发进度。第43步已于2026-12-08通过用户验收；加入确认后的操作见下文。

```powershell
& 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script Tools/verify_tutorial_unlocks.gd
& 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe' --path . --script Tools/verify_tutorial_unlocks.gd -- --capture
```

成功标识TUTORIAL_UNLOCKS_OK，要求退出0且无脚本错误。

## 重置与退出确认

未结算时，Esc菜单中的重开当前订单、选择另一单、跳过教学和返回主菜单均先弹出确认，说明本局清洗进度不会保存。默认选中“取消”；点击取消或按Esc回到暂停菜单，餐具、持物、清洁／泡沫、占用及计时保持原样。需要继续游玩时，再从暂停菜单选择继续。

确认重置或切换后恢复新订单初始状态；确认退出清理本局并回到主菜单。已获得的点数、解锁及教学记录继续在本次运行内保留。若目的订单在确认时无法创建，会显示错误并保留当前确认和现场，可取消；已结算结果页的重玩、下一单和返回主菜单仍直接操作。

原生预览：[擦洗中的重置确认](step44-reset-confirmation.png)、[部分入架时的退出确认](step44-exit-confirmation.png)及[跳过教学确认](step44-skip-confirmation.png)。部分入架图用明确已净／带泡沫状态布置后实际G入架，仅验证生命周期；擦洗和工具现场由真实输入准备。第44步已于2026-12-09通过用户验收，自动与图形来源见[开发进度](../../memory-bank/progress.md)。

```powershell
& 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script Tools/verify_order_confirmation.gd
& 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe' --path . --script Tools/verify_order_confirmation.gd -- --capture
```

成功标识ORDER_CONFIRMATION_OK，要求退出0且无脚本错误。

## 当前菜单与结算流程

主菜单提供开始游戏、订单选择、设置入口和退出。首次开始为初次清洗（1盘）；订单选择按上述完成／跳过记录开放早餐之后（2盘1杯）。返回菜单后，“开始”会从头重开上一可访问订单。设置目前显示“暂无可调整的设置”，实际选项仍按后续计划实现。

本单餐具达到实际95%且当前有效入架后，按Tab或瞄准白板按E，点击完成订单进入最终结果页。评分和奖励只在这里展示，日常面板与白板不显示预估或算法。结算后厨房持续冻结，Tab／Esc和继续回调均不能返回厨房，只能选择：

- **重玩本单**：创建新尝试，污渍、泡沫、持有和占用恢复初始状态。
- **下一单**：初次清洗进入早餐之后；早餐之后显示“已是最后一单”并禁用。
- **返回主菜单**：清理旧厨房；未结算时也可从Esc暂停菜单请求并确认返回。

菜单、新局之间保留本次运行的累计点数、完成次数、首次奖励领取及独立教学完成／跳过历史；每个新尝试可再获基础奖励，首次额外按订单仅领取一次。退出运行或重新F5后尚不保存这些记录，长期存档仍待后续。

第41步原生画面：[主菜单](step41-main-menu.png)、[订单选择](step41-order-selection.png)、[设置入口](step41-settings-entry.png)、[暂停菜单](step41-pause-menu.png)、[首单结算导航](step41-first-result-actions.png)及[末单状态](step41-last-result-actions.png)。选单和暂停图保留接入跳过／解锁前的界面；结果图用明确就绪数据布置，保留光照追加调整前的画面。实际清理和完整清洗检查分别见[开发进度](../../memory-bank/progress.md)。

```powershell
& 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script Tools/verify_menu_flow.gd
& 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe' --path . --script Tools/verify_menu_flow.gd -- --capture
& 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script Tools/verify_menu_flow.gd -- --quit-check
```

完整流程成功标识MENU_FLOW_OK，退出专项为MENU_QUIT_OK，均要求退出0且无脚本错误。

## 本轮追加操作与光照调整

普通和沉浸的中键拖动已统一反转水平、垂直方向，普通仍只转1／2选中餐具；Q/E保持独立原方向，环顾和工具光标不反转。转动仍受环境与近裁剪限制，暂停、切手或F后须新输入。

共享Godot场景的主光／补光／环境光能量调整为0.20／0.08／0.25，减轻手持白釉过亮，盘杯材质不变。对照：[手持调整前](lighting-held-plate-before.png)、[手持调整后](lighting-held-plate-after.png)、[近距离盘沿与污渍](lighting-close-plate.png)、[杯内壁](lighting-close-mug.png)及[厨房全景](../kitchen-demo/godot-overview-soft-light.png)。持物图为固定状态外观夹具，不代表真实清洗过程。

用户已于2026-12-08确认第41步及结算页锁定、光照和中键方向追加调整验证通过；自动、图形与用户验收来源见最新进度。以下旧章节保留各步当时的规则，当前行为以上文与架构为准。

## 第40步：一次性结算与正式结果页（历史记录）

F5中将本单全部餐具洗至实际至少95%，并以G放入有效沥水架位；按Tab或对准白板按E，点击“完成订单”进入正式结算页。未完成仍逐件说明缺项，不扣分、不发奖；提交前再拿起任何餐具会立即失去结算资格。泡沫不阻止入架与结算，但影响最终实得。

结果页显示订单、完成数量、用时、平均清洁度、冲洗评分和点数明细，不显示算法或取整过程。双击或重复请求只结算一次。按Tab、Esc或“返回厨房”关闭后，再从Tab点击“查看结算结果”，仍显示原快照；后续取放、清洗或冲泡沫不会重算或重复发奖。日常Tab进度与白板继续不显示评分或奖励预估。

可从原Esc菜单重开或换单：清洗和持有等本局状态重置，当前运行的累计点数、完成次数与各订单首次奖励记录保留；重玩可再获基础奖励，首次额外只领取一次。即使满泡沫结算得0点，也会记录该次完成和首次领取。完整菜单与结果页订单循环仍属第41步，长期存档仍属后续步骤；退出运行或重新F5启动不保留当前内存记录。

```powershell
& 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script Tools/verify_order_settlement.gd
& 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe' --path . --script Tools/verify_order_settlement.gd -- --capture
```

成功输出ORDER_SETTLEMENT_OK且退出0。归档：[部分残留首次](step40-mixed-first-result.png)、[快照保持](step40-frozen-after-live-changes.png)、[重玩全净](step40-repeat-full-rinsed.png)、[另一订单首次](step40-tutorial-first-result.png)、[满泡沫零点](step40-full-foam-zero-award.png)、[真实完整清洗结算](step40-real-full-wash-result.png)。前5张为明确数据夹具，最后1张通过原工具真实完整清洗、冲净和G入架取得；结果与验收来源见[开发进度](../../memory-bank/progress.md)。以下保留各步当时范围。

## 第39步：内部评分与精简订单界面

Tab面板现在只保留订单名称、完成数、每件餐具的清洁度／泡沫／待清洗／待入架／已完成状态和两个操作按钮。点击“检查结算条件”才展开当前缺项；全部达标入架后可提交请求。Tab、Esc或返回按钮关闭，保留原暂停和新输入恢复规则。白板继续同步本单，界面与板面均不显示评分、奖励预估或算法说明。

评分与奖励折算已在内部实现，读取同一实际区域泡沫；不会因界面显示百分比舍入、重复施液或其他餐具状态而错误计算。当前请求仍不冻结结果或发奖，正式结算页面与一次性提交属于下一步第40步。首次额外奖励的适用资格尚未记录，不能把内部的首次金额分支当作已领取或已解锁。

可在F5中擦洗起泡、换喷头冲净，再按Tab观察清洁度与泡沫变化，确认不出现评分／点数。完整规则与已知数据边界使用专项验证，成功为RINSING_SCORE_OK、退出0：

```powershell
& 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script Tools/verify_rinsing_score.gd
& 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe' --path . --script Tools/verify_rinsing_score.gd -- --capture
```

最终原生画面：[精简面板](step39-order-panel.png)、[就绪请求夹具](step39-request-ready.png)、[普通餐盘实际起泡](step39-plate-lather.png)、[普通餐盘实际冲净](step39-plate-rinsed.png)、[沉浸杯子实际起泡](step39-mug-lather.png)、[沉浸杯子实际冲净](step39-mug-rinsed.png)。前两张为已知数据夹具，后四张来自原工具真实操作；详细结果和用户验收来源见[开发进度](../../memory-bank/progress.md)。以下保留各步当时范围。

## 第38步：任务面板、进度条与落地订单白板

- 左上常驻本单任务列表，逐件显示待清洗、待入架或已完成；拿起已入架餐具立即恢复待入架。右上独立完成数量已取消，汇总保留在详情与白板。
- 右上分别显示当前餐具和不同目标餐具：绿色清洁度条增长，白线标实际95%门槛；浅蓝泡沫残留条冲净归零。保留小百分比及施液状态，未知时隐藏条形并显示未知。95%的舍入显示不能提前授权入架。
- 按Tab打开订单详情，或走近沥水架右侧落地白板、瞄准2米内无遮挡真实表面按E；白板正反面同步当前订单。E不会绕过距离或前景，持瓶E仍归瓶，用Tab查看。
- 详情打开时世界、计时、行走、转向和工具暂停；Tab、Esc或返回按钮关闭，旧操作不会自动续用。
- 未完成时点击“检查结算条件”逐件说明清洁度、入架或未知缺项，不扣分扣点；全部达标入架后“提交结算请求”只作当前条件确认。评分、结果快照与发奖留在第39、40步，满泡沫不会拒绝本步请求。

新白板有真实表面碰撞，位于操作台右侧地面且保留洗碗通道。Blender源场景、Godot共用布局和生成器已同步；F6保留空白白板与原7件展示餐具，全景可见完整脚轮。

已验收画面：[厨房全景](step38-whiteboard-kitchen.png)、[早餐白板](step38-whiteboard-breakfast.png)、[一盘订单](step38-whiteboard-tutorial.png)、[两件进度条](step38-hud-two-dishes.png)、[实际擦洗](step38-wiping-bars.png)、[实际冲泡沫](step38-rinsed-bars.png)、[入架](step38-racked-plate.png)、[再拿起](step38-repicked-plate.png)、[缺项提示](step38-request-missing.png)、[就绪请求夹具](step38-request-ready.png)。测试方式与验收来源见[开发进度](../../memory-bank/progress.md)；以下章节保留各步当时的界面及功能范围。

## 第31步：附着泡沫（2026-12-03，已验收）

F5先按第29、30步流程向餐具实际施液，归瓶后拿海绵并在归位水流中润湿。普通模式瞄准区域按住左键；同持餐具F进入沉浸后，按住左键并实际移动光标。命中区域会出现附着泡沫，左上显示整件“泡沫残留”；每区固定上限，反复擦洗或施液不抬高分母，也不会传给另一件餐具。

本步已按反馈逐项调整：泡沫改为稀疏小簇并留下透明空隙，加入大小气泡和轻微的受光起伏，满量也不会整片盖白。擦洗时餐具／工具旁会显示该处仍有残渣／油渍、该区域已洗净或状态未知；局部已净不等于整件达标。松键、前景遮挡、暂停或离面后旧提示消失。验收时同时观察实际污渍和局部提示，再查看整件清洁度。

沉浸海绵现有小白点显示真实命中：按住左键，在污渍附近小幅来回移动，不需要快速甩动。中心落在可见餐具上时，污渍边缘8毫米内会辅助落到邻近真实表面；仍只清洗所命中区域。可在餐具外按住左键移入，也可暂时移出再移回继续；静止、前景挡住或未接触均无进度。旋转、滚轮调整距离、F与暂停后需重新按下。白点用于识别实际接触，黄色海绵的整块视觉范围不等于清洗范围。

最新清洗平衡按同等污渍量比较：洗洁精＋湿海绵清残渣最快（0.75量／秒），未施液湿海绵其次（0.50），喷头最慢（0.30）；已施液湿海绵清油渍为0.50。因此施液后残渣比同等量油渍约少三分之一擦洗时间。只对实际施液的该件生效；干海绵仍无效，喷水不因施液变快。不同区域初始量不同，实际整块耗时也不同。该调整覆盖下文旧步骤的初始速度关系。

旋转检查盘背和杯内，F往返、换工具、G放下再拿及Esc／失焦后仍保留原表面泡沫。干海绵、未施液餐具、沉浸静止和无有效首表面不产生泡沫。已被喷水洗净的残渣区域，之后施液并用湿海绵擦动仍可起泡；泡沫不算污渍，不改变实际95%入架门槛。

本步尚不冲泡沫，喷水后残留保持是第31步的预期行为；第32步再接定点冲净。暂无评分与订单结算。

```powershell
& 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script Tools/verify_attached_foam.gd
& 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe' --path . --script Tools/verify_attached_foam.gd -- --capture
& 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe' --path . --script Tools/verify_foam_readability.gd -- --capture
& 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script Tools/verify_sponge_aim.gd
& 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe' --path . --script Tools/verify_sponge_aim.gd -- --capture
```

所有图形命令按顺序运行，避免桌面鼠标捕获互扰。FOAM_READABILITY_OK覆盖满量泡沫下14区域的实际画面与局部反馈；本轮12张可读性截图留在忽略的Temp，代表图已归档。SPONGE_AIM_OK覆盖海绵命中和低频移动的真实输入；最新结果见进度记录。

ATTACHED_FOAM_OK无头／Compatibility图形、相关无头回归、擦油图形回归、最终导入及默认启动通过；泡沫可读性、海绵命中和最终清洗平衡的实际结果见[progress.md](../../memory-bank/progress.md)。用户已于2026-12-03确认第31步及相关调整验收通过，下一步为第32步定点冲泡沫。以下保留历史范围，以本节及最新进度为准。

验收归档：[餐盘泡沫](step31-plate-foam.png)、[杯内泡沫](step31-mug-foam.png)、[局部仍脏](step31-local-dirty.png)、[局部已净](step31-local-clean.png)、[餐盘命中白点](step31-plate-aim.png)及[杯内命中白点](step31-mug-aim.png)，与最终原生捕获SHA256一致，全量原图／日志仍保存在忽略的Temp。

## 第30步：湿海绵擦油渍（2026-12-03，已验收）

F5先空手E拿泵瓶，瞄准已放置餐具点击左键，等HUD显示该件“已施液”后E归瓶。拿起海绵、E开水，瞄准归位水流按住左键，确认海绵湿润；关水后仍可擦洗。

普通模式瞄准可见油渍按住左键；同持该餐具和湿海绵后F进入沉浸，按住左键并实际移动光标。油渍会逐渐消退，初始速度与海绵清残渣相同。中键旋转查看盘背或杯内：一次施液对该件各面持续有效；杯沿仍真实遮挡，从普通站位看不到的杯底可用F查看。

验收时分别试干海绵、另一件未施液餐具、沉浸静止、有效擦动；前三者不除油。喷水即使对已施液餐具也不除油。Esc／失焦、旋转和F停止旧擦洗，继续需新按键；G放下再拿保留已有进度与施液资格。第31步再接泡沫，本步仅擦除油渍。

```powershell
& 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script Tools/verify_oil_cleaning.gd
& 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe' --path . --script Tools/verify_oil_cleaning.gd -- --capture
```

用户于2026-12-03确认第30步验证通过。OIL_CLEANING_OK无头／Compatibility图形、12项相关无头回归、最终导入及默认启动通过；30张最终截图在忽略的Temp，归档[盘面半量](step30-plate-half.png)、[盘背清除](step30-plate-back-clean.png)、[杯底清除](step30-mug-bottom-clean.png)、[普通杯壁](step30-world-mug-wall.png)、[沉浸静止](step30-stationary.png)及[失焦暂停](step30-paused.png)，与原捕获SHA256一致。结果及验收来源见[progress.md](../../memory-bank/progress.md)，第31步附着泡沫现已验收，下一项为第32步定点冲泡沫。以下保留历史范围，以本节及最新进度为准。

## 第29步：单次泵压施液（2026-12-01，已验收）

F5先放下餐具、归回工具，再空手瞄准泵瓶按E。持瓶瞄准已放置盘杯，点击左键触发一次原泵压与绿色短流；只有实际出液路径命中该件时，左上该件状态才变为“已施液”，清洁度和污渍保持不变。长按不连续泵压，动画中连点不重启或排队。施液资格不传给其他餐具，瓶归位后仍在该件保留；第30步湿海绵擦油渍也已通过用户验收。

离开原受体、超距或真实喷嘴路径被挡会取消旧动作。Esc／失焦冻结当前泵头和喷流，明确继续后取消旧泵压但保留已经生效的资格，需重新点击才再操作；E归位同样取消当前泵压。杯壁采用从上方斜向出液的安全姿态，瓶身及喷流都来自原件。

```powershell
& 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script Tools/verify_soap_application.gd
& 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe' --path . --script Tools/verify_soap_application.gd -- --capture
```

用户于2026-12-01确认第29步验证通过。SOAP_APPLICATION_OK无头／Compatibility图形、16项相关无头回归、导入及默认启动通过，18张原生图留在Temp，归档[餐盘出液](step29-plate-dose.png)、[杯壁出液](step29-mug-dose.png)、[餐盘已施液](step29-plate-applied.png)、[马克杯已施液](step29-mug-applied.png)、[喷嘴路径阻挡](step29-blocked-nozzle.png)及[出液中失焦暂停](step29-paused.png)。第31步附着泡沫现已验收，下一项为第32步定点冲泡沫。以下保留各步历史范围；当前施液以本节和最新progress.md为准。

## 第28步：单独拿取泵瓶（2026-12-01，已验收）

F5空手走近水槽右侧原泵瓶，瞄准瓶身按E拿起；两手原先必须为空，持餐具时显示先放下／归回提示。泵瓶占左手，右手空着，可WASD行走、鼠标环顾、右键临时放大；F／Q／G／1／2／3不进入沉浸、不丢瓶或换工具。

让原瓶位中心出现在画面内，靠近至1.5米内且无遮挡、原位未被其他物品占用，按E归位。失败保持原件在手并说明原因；持瓶时E优先归瓶，即使准星瞄准龙头也不会切换供水。Esc／失焦冻结持瓶姿态和场景，明确继续后保留持瓶且旧E不重放。泵压、施液及油渍清洗仍待后续。

```powershell
& 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script Tools/verify_soap_bottle.gd
& 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe' --path . --script Tools/verify_soap_bottle.gd -- --capture
```

用户于2026-12-01确认第28步验证通过。SOAP_BOTTLE_OK无头／Compatibility图形、14项相关无头回归、导入与默认启动通过；6张原生画面留在Temp并归档：[原位](step28-home.png)、[持瓶](step28-held.png)、[归位](step28-returned.png)、[超距拒绝](step28-out-of-range.png)、[Esc暂停](step28-paused-30.png)及[失焦暂停](step28-paused-120.png)。第29步单次泵压施液已验收，第31步附着泡沫现已验收，下一项为第32步定点冲泡沫；验收来源见最新progress.md，以下保留历史步骤范围。

## 第27步：湿海绵清残渣（2026-12-01，已验收）

当前F5可先E开水、拿起原海绵并瞄准归位水流按住左键，看到HUD湿润后操作残渣。普通模式瞄准已放餐具的褐色残渣按住左键，海绵持续擦动；同持餐具与湿海绵后F进入沉浸，按住左键并实际移动鼠标擦洗，静止不去污。初始擦洗速度为喷水的一半；关水后湿海绵仍可使用。

干海绵、未命中和沉浸静止会提示原因；松键、离面、旋转、F或界面中断停止，暂停及再拿取保留已有进度。暖色油渍、洗洁精与泡沫仍属于后续步骤。注册杯内海绵必要时使用抬高接近路线，沿途仍检查真实碰撞。

```powershell
& 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe' --path . --script Tools/verify_sponge_cleaning.gd -- --capture
```

用户于2026-12-01确认验证通过。SPONGE_CLEANING_OK无头／Compatibility图形、12项相关无头回归、导入和默认启动均通过；14张实际擦洗截图保存在忽略的Temp，归档[盘面半量](step27-plate-half.png)、[盘面清除](step27-plate-clean.png)、[盘背清除](step27-plate-back-clean.png)、[杯底清除](step27-mug-clean.png)、[普通杯内](step27-world-mug-clean.png)与[沉浸静止](step27-stationary.png)。第28步独占拿瓶／E归位也已验收，第29步单次泵压施液已验收，第31步附着泡沫现已验收，下一项为第32步定点冲泡沫。以下历史步骤保留当时范围，当前湿海绵行为以本节和最新进度记录为准。

## 第26步：喷水清残渣（2026-12-01，已验收）

当前F5已可实际清除残渣：E开水后拿起喷头，普通模式按住左键操作准星所指已放盘杯的褐色残渣；或同时拿餐具与喷头、F进入沉浸，光标指向残渣按住左键。残渣按有效接触时间整体渐淡，清洁度同步增加；中键／Q/E翻面检查盘背和杯内。第26步当时海绵尚不去污，喷水不能清除暖色油渍，仅清完残渣通常达不到95%。

松键、关水、离面、超距、水路或软管受阻均停止进度；暂停／失焦保留进度并冻结，明确继续后需新按左键，旋转及F同样停止旧使用。普通离面后持续按住可重新命中继续。工具、餐具、状态和槽位占用保持原所有权。用户于2026-12-01确认第26步验证通过。第27步已接入湿海绵清残渣并验收，第28步独占拿瓶／E归位也已验收，第29步单次泵压施液已验收，第31步附着泡沫现已验收，下一项为第32步定点冲泡沫。

```powershell
& 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe' --path . --script Tools/verify_spray_cleaning.gd -- --capture
```

SPRAY_CLEANING_OK无头／图形及12项相关无头回归、导入／默认启动通过。原生像素检查证明7个残渣区域从满量到半量明显渐淡，最终清零；7个油渍区域持续喷水不变。普通／沉浸左右手及30／120 Hz均按实际接触时间更新。15张PNG保留在Temp，归档[普通盘面](step26-world-plate-clean.png)、[普通杯内](step26-world-mug-clean.png)、[盘面半量](step26-plate-half.png)、[盘面清除](step26-plate-clean.png)、[盘背清除](step26-plate-back-clean.png)与[杯底清除](step26-mug-clean.png)。

以下第25步及以前段落保留当时验收范围；当前喷水去污行为以本节和最新progress.md为准。

## 第25步：区域渐淡与清洁度显示（2026-12-01，已通过用户验收）

F5默认玩法中三件餐具各有独立的初始脏状态，清洁度为0%；左上显示当前所选餐具与准星目标的整件清洁度及实际95%达标提示，1／2选择同步切换。区域外观读取同一权威状态的剩余比例，状态不写回共享布局。喷水／擦动当前仍不去污，渐淡通过已知状态专项演示，不新增玩家进度调试键。

在仓库根目录运行以下图形专项，程序自动检查并展示原区域满量、半量和清零，以及94.9%仍拒绝入架、暂停与F／旋转／松手后的状态保留，完成后输出STAIN_FADING_OK。13张截图保存在忽略目录Temp，文件名前缀step25-。

```powershell
& 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe' --path . --script Tools/verify_stain_fading.gd -- --capture
```

用户于2026-12-01确认第25步验证通过；第26步现已接入实际喷水清残渣并验收，第27步湿海绵清残渣也已验收，第28步独占拿瓶／E归位也已验收，第29步单次泵压施液已验收，第31步附着泡沫现已验收，下一项为第32步定点冲泡沫。

无头／图形STAIN_FADING_OK及14项相关无头回归、导入／默认启动通过。普通目标、选中手位及沉浸均读取同一状态；整数显示与实际门槛分开，缺失／错配显示未知。六张验收归档：[普通半量](step25-world-half.png)、[单区满量](step25-plate-full.png)、[单区半量](step25-plate-half.png)、[单区清零](step25-plate-zero.png)、[杯内半量](step25-mug-half.png)与[94.9%拒绝](step25-rounded95-rejected.png)。单区示例中的50%是该区剩余比例，HUD显示的是按初始量加权的整件清洁度。

## 当前操作

| 输入／场景 | 当前行为 |
| --- | --- |
| WASD、鼠标 | 普通状态按镜头水平朝向行走与直接看向，胶囊阻挡柜体、地面和边界；沉浸／过渡停止行走和环顾 |
| 准星、左键／E（未持工具） | 2 米内第一处真实表面识别餐具／工具并拿取，包含地面餐具；先拿左手、第二件右手 |
| 1／2 | 普通持餐具时选择左／右餐具，HUD 标注“当前”；单件自动选中，第二件拿起保留选择；不换手、不切换或生成工具 |
| 中键拖动（普通持餐具） | 只旋转 1／2 当前餐具，相机和另一手角度不变；受真实空间和近裁剪限制，换手选择后需重新按中键 |
| G（普通持餐具） | 松开当前餐具：台面、托盘、地面和水槽统一由重力落下，可倾倒、滑落、自然叠放并再次拿取；只清空该手 |
| G（固定沥水架位） | 最新目标通过兼容／尺寸／占用／距离／可见性／空间／实际 95% 后吸附完整姿态；未知清洁度继续持有并提示 |
| 左键按住（普通持工具瞄准餐具） | 操作准星所指已放餐具；海绵贴面持续擦动并压缩，喷头在开水、范围及水路有效时喷水，可边走边看。松开回手位，失效命中停止接触／喷流；有效喷水及湿海绵持续擦动均可清残渣，干海绵无效，油渍待后续 |
| E（普通持工具） | 瞄准龙头把手时优先切换开关；其他目标中，有空手且对准餐具时拿取，其余尝试原位归回，须距原位 1.5 米内且无遮挡，另一手不换边 |
| E（普通瞄准龙头把手） | 空手或搬运时，2 米内首个真实命中为把手才显示开启／关闭提示；单次按下切换，长按不连发，左键不切换 |
| E（空手瞄准泵瓶／独占持瓶） | 空手2米内首个真实命中瓶身时拿起；持瓶E只请求归位，原位中心须在画面内、1.5米内无遮挡且有空间。持瓶可行走／环顾／右键放大，不能同持其他物品或F沉浸，Q／G／数字键不丢瓶；第29步左键可单次施液 |
| 左键点击（持瓶瞄准已放餐具） | 一次原泵压及实际喷嘴出液，只赋予该件已施液资格，HUD同步显示，清洁度不变；长按不连发、动画中连点不排队，受体／空间／出液路径失效或E归瓶取消，暂停冻结、继续丢弃旧动作 |
| 左键按住（持海绵瞄准水流） | 原海绵通过空间检查后移入实际水流，真实接触才显示湿润；松开回安全手位，归回、换工具、拿餐具、F与暂停后仍湿润；未主动操作不自动变湿 |
| 龙头归位水流 | 瞄准把手按 E 开水后，喷头归位则持续出水，关水即停；拿起喷头停止固定水流，移开准星按 E 有效归回后按开关恢复。暂停冻结水柱及水纹，恢复保留开关 |
| 手持喷头供水 | 普通／沉浸按住左键有效命中餐具，开水且相机距喷头原位1.5米内才喷水；原喷嘴连到同一次接触点，水路或最长2米软管受阻则拒绝。松键、离面、旋转和F过渡停水，关水／超距提示原因；不移动玩家 |
| F | 一件餐具加工具进入／退出沉浸，约 0.2 秒只移动同一餐具；不移动玩家、转相机或改 FOV。重查终点与平移路径，返回空间不足时保留沉浸并提示，只有 F 返回搬运 |
| 鼠标、左键（沉浸） | 海绵／喷头自由跟随，离面或旋转后不吸附／收回；主动左键命中当前餐具才接触／瞄准，海绵还须移动鼠标 |
| 中键拖动、Q/E（沉浸） | 旋转餐具，按住 Q 左／E 右，松开停止，同时按住抵消；旋转时停止工具使用 |
| Q（普通状态） | 已取消返回／放下动作；不自动回来源或寻找水槽 |
| G（沉浸／过渡／菜单） | 不释放餐具 |
| 右键 | 普通空手、只持工具或独占持瓶状态临时收窄 FOV，松开或中断复原；持餐具不旋转／放大，右键释放不结束中键旋转 |
| 滚轮（仅沉浸） | 上滚拉近、下滚推远，每格 0.02 m；盘 0.40～0.56 m、杯 0.36～0.52 m，默认 0.45 m；空间／路径受阻保持当前距离，F 往返保留所选值 |
| Esc、失焦 | 真正暂停场景、物理、F／模糊过渡和工具，释放鼠标并清除旧输入；Esc 或继续按钮恢复，重新获得焦点不自动继续，旧操作不续用 |

画面没有放置幽灵或绿／红落位标签，左键不再放下或叠放。G 被挡住时继续持有并显示文字原因；同一物理帧重复请求不会放掉另一手。G 之前会结束旧左键工具使用。

托盘初始两盘一杯，水槽和架位为空。正式注册仍为 3 个托盘初始点和 8 个架位；托盘点不作为手动固定目标，水槽不恢复盘位／杯位。其余位置由松手后的物理模拟决定，来源只作记录，已移除静态支撑依赖及“先拿上层”的锁定规则。

第 15 步已覆盖不同站位、朝向及两种手位顺序的 F 往返。工具移到餐具两侧后退出，双方恢复安全搬运手位；F 返回求解排除另一手持物，真实环境仍参与避障，靠近架体时可缩短搬运距离。过渡中重复 F／G／E 不执行额外动作，沉浸中 Q/E 只旋转。第 18 步起，进入／退出途中 Esc 或失焦会冻结当前切换，明确继续后完成原目的模式；菜单期间不抢光标，恢复不自动继续旧行走、使用或旋转。

第 16 步已统一普通和沉浸的中键拖动；沉浸另保留 Q/E。旋转可翻看盘背、杯内，靠近真实环境时停在安全角度；普通 G 和选择另一手会结束旧中键输入。滚轮只在沉浸调整餐具距离，普通、过渡和菜单不调距；旋转／调距不移动相机或改变 FOV，调整后需重新按左键使用工具。同次持有的 F 往返保留角度、所选距离及原手位。

第 17 步已接入背景模糊：F 进入／退出时约 0.2 秒淡入／淡出，餐具、工具和 UI 始终清晰，玩家相机不动。不同站位、朝向和滚轮距离均使用同一规则；第 18 步起菜单／失焦同时冻结模糊和餐具移动，明确继续后恢复。退出沉浸后厨房恢复清晰并停止额外前景渲染。

第 18 步让行走、刚拿起的持物、普通／沉浸工具、中键／Q/E、F 进入／退出和 G 后下落都能暂停。菜单显示“已暂停”，只有输入路由和 UI 继续响应；工具保留当前姿态，软管同步当前端点后冻结。继续时自由刚体按原速度运动，F 完成原目标，旧移动、使用与旋转不续用；新的按键／左键仍可操作。移除暂停玩法场景不会让下一实例或 F6 遗留冻结。

第 19 步已补齐两态工具接触回归：普通模式只操作最近已放餐具，松开回原安全手位；沉浸松开／离面／旋转后仍自由跟随，只有 F 返回手位。沉浸查询改用完整表面掩码，前景环境与未持工具会阻挡，手中工具不挡自身；接触点、法线和喷嘴方向对照同一最近模型表面。后续清洗只在 contact_active 有效时使用这组数据，并另验实际清洗条件。

## 当前边界与后续

第25步已按原餐具布局绑定独立DishState，外观、HUD和架位共享DishCarry.dish_states。初始餐具为脏状态，清洁度0%，正常入架仍须实际达到0.95；缺失／错配状态继续拒绝，泡沫不拒绝。OrderState尚未接入，第26、27步已通过实际手持喷水及湿海绵擦动减少残渣区域剩余量。

当前餐具已使用 Jolt 重力、多凸体碰撞与旋转；物理杯口和杯柄保持开放。释放点在第一处真实表面前留出体积和约 6 cm 下落余量，未命中时位于镜头前 0.8 m；最终角度与位置不由静态落位求解器指定。边缘可能滑落或倾倒，这是松手后的物理行为。

第22步润湿、第23步手持喷水及第24步污渍区域已验收。每盘正背各4块、杯底2块及杯内壁4块，区分残渣和油渍，随原餐具旋转／下落，沉浸中保持清晰；工具区域只从同次真实命中解析。第25步区域渐淡与清洁度显示已验收，生产DishState已独立绑定。第26、27步喷水／湿海绵清残渣已验收，第28步独占拿瓶／E归位已验收，第29步单次泵压施液已于2026-12-01通过用户验收；第30步湿海绵擦油渍也已验收，泡沫和订单仍待后续。有效喷水或湿海绵擦动残渣会增加清洁度，未知状态继续拒绝入架。完整环境软管物理仍待后续。

## 实现与文件边界

污渍入口为[餐盘布局](../../../Resources/Dishes/plate-stains.tres)、[杯内布局](../../../Resources/Dishes/mug-stains.tres)、[dish_stains.gd](../../../Scripts/Dishes/dish_stains.gd)及[污渍着色器](../../../Shaders/dish_stain.gdshader)。原盘杯场景引用只读布局，组件从指定原网格三角面生成贴合子网格。DishBody提供同次命中到区域的映射，HandItem只读取Model计算物理空间，污渍层不增加碰撞。第25步通过同一权威DishState的region_id读取剩余量，驱动原独立材质的透明度及HUD；不能把只读可见区域配置当作可变清洁进度。

| 文件 | 当前作用 |
| --- | --- |
| [kitchen-game.tscn](../../../Scenes/kitchen-game.tscn)、[game-hud.tscn](../../../Scenes/game-hud.tscn) | 手工玩法入口、准星、手位与菜单；已移除 PlacementPreview 节点和 PlacementHint 标签，生成器不得覆盖 |
| [player.tscn](../../../Scenes/player.tscn) | 玩家胶囊、相机、左右搬运与清洗锚点 |
| [game_input.gd](../../../Scripts/Input/game_input.gd) | 18 个映射；两态中键旋转、沉浸滚轮、旧输入中断、G 一次松手、普通 Q 无返回、左键／E／F 上下文 |
| [game_pause.gd](../../../Scripts/UI/game_pause.gd) | 将界面状态同步到 SceneTree.paused，清理场景自身暂停；玩法根节点 PAUSABLE，输入／HUD／暂停控制器 ALWAYS |
| [faucet_water.gd](../../../Scripts/Tools/faucet_water.gd)、[faucet_water.gdshader](../../../Shaders/faucet_water.gdshader) | 同一开关、原喷嘴及单水柱／水纹，归位查首表面，手持查工作范围、同次接触、水路与软管；物理动画随暂停冻结，手持水流清晰，固定水流处于背景 |
| [faucet_switch.gd](../../../Scripts/Interaction/faucet_switch.gd) | 独立 ToolState 初始关闭，E 执行前重查首个表面；包装原把手并同步转动三角面，物理 Tween 随暂停冻结，尚不生成水流 |
| [dish_carry.gd](../../../Scripts/Dishes/dish_carry.gd) | 原实例双手、G／架位、来源／占用／状态、安全搬运、F、旋转／调距；沉浸完整前景查询、持有工具自身排除及公共 contact_* 接触输出 |
| [dish_body.gd](../../../Scripts/Dishes/dish_body.gd)、[mug.tscn](../../../Scenes/Dishes/mug.tscn) | 原身份与精确查询、独立 motion_body；导出盘默认近距范围，杯封装覆盖为自己的最小／最大距离 |
| [hand_item.gd](../../../Scripts/Dishes/hand_item.gd) | 每手来源、角度、close_distance、包围盒、安全姿态、真实薄三角空间检查；旧支撑采样已删除 |
| [dish_targeting.gd](../../../Scripts/Interaction/dish_targeting.gd)、[mesh_surface_collision.gd](../../../Scripts/Interaction/mesh_surface_collision.gd) | 2 米最近真实表面、0.1 mm 射线足迹、10 倍局部三角面与倒数缩放；持物排除、菜单清除与沉浸上下文隔离 |
| [kitchen_slot_registry.gd](../../../Scripts/Slots/kitchen_slot_registry.gd)、[placement_rules.gd](../../../Scripts/Slots/placement_rules.gd) | 11 项注册、独立占用、仅架位固定目标与共用资格；不再解算水槽自由最终姿态 |
| [cleaning_tool.gd](../../../Scripts/Tools/cleaning_tool.gd)、[world_cleaning_tools.gd](../../../Scripts/Tools/world_cleaning_tools.gd) | 原海绵／喷头包装与移除旧原位碰撞、归位检查；16段软管最长2米、候选曲线避开餐具，限制只调整原喷头 |
| [immersion_focus.gd](../../../Scripts/Rendering/immersion_focus.gd)、[immersion_background_blur.gdshader](../../../Shaders/immersion_background_blur.gdshader) | 背景 mip 模糊、同一原持物的透明清晰视口、相机／尺寸／灯光同步与退出恢复；不修改物理或输入规则 |
| [project.godot](../../../project.godot) | Godot 4.7.2 Compatibility、G 物理键及内置 Jolt；薄陶瓷接触容差 0.5 mm、预测接触 2 mm、4 次位置迭代 |

交互查询掩码仍为 13：餐具 1、环境 4、工具 8。独立运动体用层 6（32），WORLD 掩码 46，包含环境、工具、玩家及其他物理餐具，排除查询身体 1 和玩家柜体代理 16，避免把水槽封成实心。持有时运动体冻结且层／掩码为 0；架位冻结并保留物理层 32。

源 GLB、Blender、资产生成器和 F6 展示场景未修改。生成器仍只覆盖其展示／资产输出，不能覆盖手工玩法场景。完整职责见 [architecture.md](../../memory-bank/architecture.md)。

## 验证与来源

用户于2026-11-30确认第24步通过。AI实际执行STAIN_REGIONS_OK无头／图形：原表面逐三角面支持、14种区域真实工具命中及原生像素、普通范围／前景遮挡、盘背／杯壁不穿透、原网格／材质隔离、F清晰层及退出恢复、旋转／暂停／G下落保留与F6隔离。喷水、松手、接触、旋转、目标识别、状态隔离、暂停、模糊状态和固定架位9项回归通过；导入及默认启动通过，实际编辑器F5加载成功，整理整数索引后完整无头专项再次通过。捕获7张PNG、归档5张。用户确认整体体验，未另附逐项原始日志；来源见[progress.md](../../memory-bank/progress.md)。当前25份验证脚本、59个唯一GDScript UID、3个着色器UID及18个输入映射。

第 17 步 2026-11-27 初测：开发机 i5-12400F／约 32 GiB／RTX 2080 Ti／Windows 11，1080p、关闭垂直同步各 30 帧，原单次渲染与模糊合成的 CPU 渲染均值约 0.652→0.997 ms，GPU 0.587→0.984 ms。完整环境、原始均值和方法见 [step17-render-timing.json](step17-render-timing.json)；第 18 步未重测性能，这些数据不是完整 MVP 帧率或第二台机器验收。无头验证不代替真实窗口操作或图形测量。

在仓库根目录运行，均应退出 0 且无脚本错误：

```powershell
$godotExe = 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe'
& $godotExe --headless --editor --path . --quit
& $godotExe --headless --path . --script Tools/verify_stain_regions.gd
& $godotExe --path . --script Tools/verify_stain_regions.gd -- --capture
& $godotExe --headless --path . --script Tools/verify_held_sprayer.gd
& $godotExe --path . --script Tools/verify_held_sprayer.gd -- --capture
& $godotExe --headless --path . --script Tools/verify_sponge_wetting.gd
& $godotExe --path . --script Tools/verify_sponge_wetting.gd -- --capture
& $godotExe --headless --path . --script Tools/verify_faucet_water.gd
& $godotExe --path . --script Tools/verify_faucet_water.gd -- --capture
& $godotExe --headless --path . --script Tools/verify_faucet_switch.gd
& $godotExe --path . --script Tools/verify_faucet_switch.gd -- --capture
& $godotExe --headless --path . --script Tools/verify_tool_contact.gd
& $godotExe --path . --script Tools/verify_tool_contact.gd -- --capture
& $godotExe --headless --path . --script Tools/verify_game_pause.gd
& $godotExe --path . --script Tools/verify_game_pause.gd -- --capture
& $godotExe --headless --path . --script Tools/verify_immersion_focus.gd
& $godotExe --path . --script Tools/verify_immersion_focus.gd -- --capture
& $godotExe --headless --path . --script Tools/verify_dish_manipulation.gd
& $godotExe --headless --path . --script Tools/verify_close_transition.gd
& $godotExe --headless --path . --script Tools/verify_dual_wield.gd
& $godotExe --headless --path . --script Tools/verify_world_tool_use.gd
& $godotExe --headless --path . --script Tools/verify_dish_drop.gd
& $godotExe --headless --path . --script Tools/verify_dish_placement.gd
& $godotExe --headless --path . --script Tools/verify_basin_stacking.gd
& $godotExe --headless --path . --script Tools/verify_placement_preview.gd
& $godotExe --headless --path . --script Tools/verify_game_input.gd
& $godotExe --headless --path . --quit-after 60
```

对应成功标识为 STAIN_REGIONS_OK、HELD_SPRAYER_OK、SPONGE_WETTING_OK、FAUCET_WATER_OK、FAUCET_SWITCH_OK、TOOL_CONTACT_OK、GAME_PAUSE_OK、IMMERSION_FOCUS_OK、DISH_MANIPULATION_OK、CLOSE_TRANSITION_OK、DUAL_WIELD_OK、WORLD_TOOL_USE_OK、DISH_DROP_OK、DISH_PLACEMENT_OK、BASIN_STACKING_OK、PLACEMENT_PREVIEW_OK、GAME_INPUT_OK。接触专项图形模式保存普通／沉浸正反面及遮挡夹具 PNG 到忽略的 Temp；暂停专项检查冻结与恢复，模糊专项另有像素对照／耗时。旋转／调距专项覆盖 8 组盘杯／工具／手位，F 专项覆盖 40 组站位朝向往返。生产清洁状态已绑定；渐淡与阈值专项可注入已知剩余量，第26步起正常有效喷水已能清除残渣。保留旧预览专项文件名，现检查“预览已移除”。其余脚本按同格式执行，本步实际执行范围见进度记录。

F5 手动检查：拿取盘／杯与海绵／喷头，从不同站位和朝向 F 往返；将工具移动到两侧后返回，检查相机、角度、原手位和正常搬运距离。切换途中连按 F／G，或 Esc／Alt+Tab 后明确继续，不误放、不自动续用旧输入；近距离 Q/E 仅旋转，F 才退出。无头模式不证明真实窗口捕获和 Alt+Tab 行为。

第 16 步另检查普通 1／2 当前手中键拖动，另一手与镜头不跟转；中键按住期间释放右键仍能旋转。F 后用滚轮反复到盘／杯各自上下限，翻面、倾斜并重新按左键接触，确认盘背和杯内可达、不穿近裁剪；F 往返保留角度和所选距离，Esc／失焦后不续用旧中键。

第 17 步另检查不同站位与距离下厨房背景明显模糊、原餐具／工具和 HUD 保持清晰；F 返回后背景清晰，无轮廓残影。转动杯柄、观察杯口与边缘，缩放窗口后不变形或闪烁；Esc／失焦后继续按钮可点击，真实接触与工具自由移动仍可用。

第 19 步另检查：普通按住左键操作已放盘杯、松开回手位，E 在有空手且对准餐具时拿取，其他持工具情形尝试归回（第 20 步起瞄准龙头把手优先开关）；沉浸翻面看盘背／杯内，喷嘴对准当前接触点，松开或离面后继续自由移动，中键／Q/E 各自中断使用。E 归回超距／遮挡时保持持有，F 往返保留原身份及手位。第19步仅验证接触，不能当作洗净；第21、23步现已分别接入归位及手持水流，去污仍待后续。

第 20 步另检查：空手、持餐具或持工具时，瞄准把手按 E 开／关并核对提示，长按只触发一次；移开、超距或被遮挡时不能切换，也不误拿餐具。F 后 E 保持旋转且开关不变；把手动作途中 Esc／失焦冻结，点击继续后完成，重新进入玩法关闭。归位及手持水流现已于第21、23步接入。

第 21 步另检查：初始关闭不出水，瞄准把手按 E 开水，检查水流从原喷嘴进入水槽，关水即停；拿起喷头后固定水流停止，移开准星再按 E 归回，按开关恢复。失败归回不能出固定水；开关保持独立，不需持续按左键。Esc／失焦冻结水流与落点水纹，明确继续后流动；F 配海绵时归位水流仍在背景，持喷头时无固定水；第22、23步现已接入润湿及手持喷水，去污仍待后续。

第22步另检查：开水后先拿海绵、瞄准水流并按住左键，原海绵接触后才显示湿润；只开水／瞄准／偶然碰水、关水、遮挡或伸不进去时保持干燥。松开回手位，归回、换工具、拿餐具及F后仍湿润。接触前暂停不能自动润湿，接触中暂停冻结姿态，明确恢复后须新按下；重新进入玩法初始干燥。普通餐具放置预览没有恢复，湿润不会自动洗净或开放架位。

第23步另检查：开水、拿喷头，在水槽附近主动操作已放盘杯；持餐具后F进入沉浸，喷水跟随当前真实命中，盘背／杯内可达。关水／超距显示原因且不喷水，走远软管不无限延长；松键、离面、旋转、过渡停水，归回按原开关恢复固定流。沉浸水柱／水纹和软管清晰，Esc／失焦冻结，继续后旧左键不续用。喷水不改变餐具清洁度。

第24步另检查：每盘正背各4块污渍，杯底2块及内壁4块；残渣为褐色粗糙斑块，油渍为半透明暖色薄层。F进入后中键翻面或Q/E旋转，污渍保持附着并清晰显示。工具实际命中只识别当前可见区域，不能透过正面处理盘背或透过杯壁处理内部；F返回、暂停和G松手保留原布局。当前喷水／擦动不使污渍减少。

## 当前画面（第24步污渍区域）

2026-11-30 Godot Compatibility实际图形专项，7张捕获中的以下5张已查看并归档。普通镜头对准托盘；其余展示沉浸贴合、翻面及暂停。此时尚未接入区域渐淡或实际去污。

![普通托盘上的两盘一杯及可见盘面污渍](step24-world.png)

| 盘正面：残渣与油渍 | 同一餐盘背面 |
| --- | --- |
| ![盘面四块独立污渍且沉浸背景模糊](step24-plate-front.png) | ![翻面后盘背四块污渍保持贴合](step24-plate-back.png) |

| 倾斜查看杯底与内壁 | 暂停保留原污渍与持物 |
| --- | --- |
| ![杯内污渍贴合开放杯腔](step24-mug-inside.png) | ![暂停冻结餐具和原附着污渍](step24-paused.png) |

## 手持喷水画面（第23步）

2026-11-30 Godot Compatibility实际图形检查；以下6张画面已查看，完整捕获与本地日志在忽略的Temp。未接入去污或泡沫。

| 普通双持：保留另一手餐盘，喷水到已放杯 | 沉浸：杯内喷水 |
| --- | --- |
| ![普通双持喷水且另一手餐盘保留](step23-world-two-hands.png) | ![原喷嘴连接杯内接触点且背景模糊](step23-close-mug.png) |

| 沉浸：餐盘背面 | 超距停水并提示靠近 |
| --- | --- |
| ![餐盘翻面后有效喷水及连续软管](step23-close-plate-back.png) | ![玩家走远后喷头受长度限制且不喷水](step23-out-of-range.png) |

| 暂停冻结水柱和落点 | 喷头归回恢复固定出水 |
| --- | --- |
| ![沉浸暂停保留喷水画面和清晰原持物](step23-paused.png) | ![喷头有效归回后按原开关恢复固定水流](step23-returned-docked.png) |

## 海绵润湿画面（第22步）

2026-11-30 Godot Compatibility 实际图形专项，以下画面均已查看。HUD明确显示干燥／湿润；复用同一原海绵，未实现去污、施液或手持喷水。

| 未主动润湿：干燥 | 左手海绵真实接触水流 |
| --- | --- |
| ![瞄准水流但海绵仍干燥](step22-dry-left.png) | ![左手原海绵进入水流后显示湿润](step22-wet-left.png) |

| 右手润湿、保留左手餐具 | 润湿接触途中暂停 |
| --- | --- |
| ![右手海绵润湿且左手餐盘保留](step22-wet-right.png) | ![暂停冻结原海绵和水流](step22-paused.png) |

## 归位出水画面（第21步）

2026-11-30 第 21 步 Godot Compatibility 实际图形专项，均已查看。水柱连接原喷嘴与真实槽内落点，水纹只是落点表现；未实现海绵润湿、手持喷水或实际清洗。

| 初始关闭 | 龙头开启、喷头归位 |
| --- | --- |
| ![关闭时无水流](step21-off.png) | ![水从原喷嘴落入水槽](step21-on.png) |

| 归回原喷头后恢复出水 | 暂停冻结水流及水纹 |
| --- | --- |
| ![归回喷头并保留另一手餐具](step21-returned-on.png) | ![出水期间暂停并保留开关状态](step21-paused.png) |

## 龙头开关画面（第 20 步）

2026-11-30 第 20 步 Godot Compatibility 实际图形专项画面，均已查看。原把手与提示随开关状态变化；暂停画面保留未完成动作，实际水流尚未接入。

| 初始关闭，E 开启 | 已开启，E 关闭 |
| --- | --- |
| ![初始关闭的龙头把手和开启提示](step20-closed.png) | ![开启后的原把手与关闭提示](step20-open.png) |

![动作途中暂停，菜单可继续](step20-paused.png)

## 工具接触画面（第 19 步）

2026-11-30 第 19 步 Godot Compatibility 图形专项画面，均已查看。图中展示真实表面接触姿态及工具方向，没有实际出水、污渍渐淡或泡沫；临时遮挡夹具没有保存进正式场景。

| 普通海绵接触已放餐盘 | 普通喷头瞄准已放杯子 |
| --- | --- |
| ![右手海绵操作托盘中的餐盘2](step19-world-sponge.png) | ![左手喷头瞄准托盘中的马克杯](step19-world-sprayer.png) |

| 沉浸餐盘背面 | 沉浸杯内与喷头 |
| --- | --- |
| ![翻转原餐盘后海绵接触真实背面](step19-close-plate-back.png) | ![喷嘴对准原杯内的真实接触点](step19-close-mug-inside.png) |

以下第 18 步画面保留暂停验收来源；当前接触规则以上方和操作表为准。

2026-11-30 第 18 步 Godot Compatibility 图形专项画面，均已查看。进入／退出途中暂停时，餐具平移和背景模糊停在当前进度，菜单仍可继续；喷头与软管保持连接。

| 行走中暂停 | F 进入途中暂停 |
| --- | --- |
| ![行走及放大被中断，菜单显示已暂停](step18-walking-paused.png) | ![餐具尚未到清洗锚点，菜单冻结F进入](step18-entry-paused.png) |

| 沉浸工具暂停 | F 退出途中暂停 |
| --- | --- |
| ![喷头保留当前姿态，软管端点相连](step18-close-paused.png) | ![退出时模糊和餐具平移同步冻结](step18-exit-paused.png) |

以下第 17 步画面保留模糊对照及当时的初步性能来源；当前暂停行为以上方和操作表为准。

2026-11-27 第 17 步 Godot Compatibility 图形模式画面。首行零模糊图用于同姿态对照；蓝色 40% alpha 片仅由验证夹具添加，用于检查透明合成，不属于实际清洗功能。

| 同姿态零模糊对照 | 中心最近餐盘＋海绵 |
| --- | --- |
| ![背景清晰的合成对照，持物姿态不变](step17-focus-reference.png) | ![厨房背景模糊，原餐盘和海绵保持清晰](step17-focus-plate.png) |

| 左侧最远餐盘 | 右侧最远杯子 |
| --- | --- |
| ![左侧朝向与0.56米餐盘](step17-focus-left.png) | ![右侧朝向与0.52米杯子及喷头软管](step17-focus-right.png) |

| 中心杯内与喷头 | 透明测试片与杯柄开口（1080p） |
| --- | --- |
| ![杯内与喷头清晰，背景模糊](step17-focus-mug.png) | ![透明片混合背景，杯柄开口保留](step17-focus-alpha.png) |

![F返回后餐具与工具恢复手位，背景恢复清晰](step17-return-carry.png)

以下第 15、16 步截图保留当时表现，早于第 17 步背景模糊；现行画面以上方为准。

2026-11-27 第 16 步及普通中键修正后的画面，均由 Godot Compatibility 图形模式捕获并查看；最近／最远指餐具根节点到相机的深度，餐具、工具与背景保持当前场景表现。

| 普通右手中键旋转 | F 返回搬运 |
| --- | --- |
| ![1／2选中右手杯子，中键只旋转当前餐具](step16-selected-right.png) | ![返回原手位，普通提示已统一为中键](step16-return-carry.png) |

| 餐盘最近 0.40 m：背面 | 餐盘最远 0.56 m：背面 |
| --- | --- |
| ![最近距离仍可完整查看餐盘背面](step16-plate-near-back.png) | ![最远距离保留同一背面角度和相机](step16-plate-far-back.png) |

| 杯子最近 0.36 m：杯内 | 杯子最远 0.52 m：倾斜 |
| --- | --- |
| ![最近距离杯口与杯内保持可见，喷头自由移动](step16-mug-near-inside.png) | ![最远距离可倾斜杯子，工具保持光标自由位置](step16-mug-far-tilted.png) |

2026-11-27 第 15 步 F 场景覆盖及修复后的画面，均由 Godot Compatibility 图形模式捕获并查看；镜头保持当前站位和朝向，背景模糊、供水与实际去污尚未实现。

| 左侧站位搬运 | 同站位切换中 |
| --- | --- |
| ![餐盘左手、海绵右手，保持当前观察方向](step15-carry-left.png) | ![同一餐盘在约0.2秒内移动到清洗锚点](step15-transition.png) |

| 沉浸餐盘 | F 返回原手位 |
| --- | --- |
| ![餐盘拉近，原相机与厨房背景不变](step15-close-plate.png) | ![餐盘与海绵恢复正常搬运距离和原手位](step15-return-left.png) |

![右侧朝向的沉浸杯子与左手喷头，自由工具不依赖杯子表面](step15-close-mug.png)

2026-11-26 第 14 步最终 G 物理松手画面，均由 Godot 图形模式捕获并查看；没有落位幽灵、绿／红标签、供水或去污。

| 松手前 | 松手后下落中 |
| --- | --- |
| ![手位餐盘与G松手提示，无放置幽灵](step14-free-carry.png) | ![餐盘在水槽内自然下落](step14-free-falling.png) |

| 盆内落稳 | 两盘一杯自然堆放 |
| --- | --- |
| ![原餐盘靠重力在盆内落稳](step14-free-basin.png) | ![两盘一杯由真实陶瓷碰撞自然叠放](step14-free-stack.png) |

![地面餐具可由2米目标查询识别并再次拿取](step14-free-floor.png)

## 历史画面

以下第 11～13 步画面保留当时操作、预览及静态叠放阶段的验收记录；现行操作以本页上方 G 物理松手为准。

2026-11-26 第 13 步及交叠追加需求最终画面：两盘一杯保留各自身份与实际厚度，槽内自由落点无固定标记。以下由 Godot 图形模式捕获并查看，未展示供水或去污。

| 叠放预览 | 确认后的实际原模型 |
| --- | --- |
| ![餐盘上方绿色叠放预览](step13-stack-preview.png) | ![两盘与杯子在水槽内交叠放置](step13-stack-placed.png) |

| 下层拿取受阻 | 从上层拿取 |
| --- | --- |
| ![下层仍支撑上层时提示先拿走上方餐具](step13-stack-lower-pickup.png) | ![取回上方马克杯并保留其来源](step13-stack-top-pickup.png) |

下列为第 13 步核心确认实现阶段画面，早于叠放追加版的 HUD 提示；现行输入以本页操作表为准。架位画面由专项注入匹配实例的已知 95% 清洁状态，正式玩法仍缺少清洁状态，不会默认授权入架。

| 水槽实际放置 | 普通工具接触已放餐具 |
| --- | --- |
| ![餐盘已实际放到水槽自由位置](step13-free-placed.png) | ![普通海绵接触水槽内已放餐盘](step13-cleaning-placed.png) |

| 再次拿取原模型 | 已知清洁状态的架位确认夹具 |
| --- | --- |
| ![重新拿起水槽原餐盘](step13-repicked.png) | ![专项注入已知95%状态后完成架位放置](step13-rack-placed.png) |

以下为历史阶段画面。2026-11-26 第 12 步：水槽自由落点、盘杯共用区域和无效位置原因。旧盘位／杯位标记已移除；下图幽灵仅作预览，实际放置尚未实现。

| 餐盘自由预览 | 马克杯自由预览 |
| --- | --- |
| ![水槽自由选择餐盘落点](step12-free-plate.png) | ![同一区域预览马克杯及杯柄](step12-free-mug.png) |

| 槽壁空间不足 | 固定架位、未知清洁度 |
| --- | --- |
| ![靠近槽壁时红色提示空间不足](step12-free-blocked.png) | ![杯架保留倒扣姿态且未知清洁度拒绝入架](step12-free-rack.png) |

2026-11-26 第 11 步手位选择预览：左手餐盘、右手马克杯，按 2 后右手名称显示“当前”。该画面只证明手位选择与 HUD，实际放下仍未实现。

![第 11 步按 2 选中右手马克杯](step11-hand-selection.png)

2026-11-26 普通模式操作预览，使用 Godot 图形模式渲染并查看。海绵贴面擦动、喷头对准目标，尚无供水或去污；软管仍可能穿过餐具。沉浸现用中键旋转，下面保留的 2026-11-24 沉浸截图属于历史画面，其旧右键提示以当前操作表为准。

| 普通海绵操作 | 普通喷头瞄准 |
| --- | --- |
| ![普通模式海绵贴合已放置餐盘](world-tool-sponge.png) | ![普通模式喷头对准已放置餐盘](world-tool-sprayer.png) |

以下为 2026-11-24 用实际 Godot 图形模式渲染并查看的操作原型。没有背景模糊、水流或污渍，软管避障仍未完成；这些截图不证明整单清洗已可玩。

| 双手搬运 | 海绵自由移动 | 喷头自由移动 |
| --- | --- | --- |
| ![餐具左手、喷头右手](dual-carry.png) | ![海绵移到餐盘外仍可见](immersive-sponge.png) | ![喷头移到餐盘外且软管继续跟随](immersive-sprayer.png) |
