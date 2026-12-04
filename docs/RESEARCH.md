# 研究依据与实现边界

困困搭档将普通摄像头提取到的近期行为信号与个人反馈结合，提供实验性的困倦趋势。当前 0–100 分公式、时间门槛、桌前加分和恢复速度均为工程设定。已有研究支持指标的选择，验证这些设定仍需要应用自身的数据。

## 眼睑闭合与警觉性

### Dinges 等，1998

《Evaluation of Techniques for Ocular Measurement as an Index of Fatigue and as the Basis for Alertness Management》使用受控睡眠剥夺和 Psychomotor Vigilance Task，评估眼部指标与注意力失误的关系，为 PERCLOS 提供了实验依据。

应用保留了按有效检测时间计算闭眼占比的思路。当前用面部关键点和个人校准近似判断眼睛闭合程度，和直接观察瞳孔被遮盖比例存在差异。 [原始报告](https://rosap.ntl.bts.gov/view/dot/2518)

### Anderson 等，2013

《Temporal dynamics of ocular indicators of sleepiness across sleep restriction》在持续清醒实验中跟踪平均眨眼时长、眼部闭合和眼睑运动等指标，并与 KSS 和警觉性表现对照。

该研究使用红外眼部测量。应用约 10 Hz 的分析上限只能支持粗略的时间统计，真实吞吐还取决于设备性能。眼睑峰值速度和幅度速度比需要更好的时间分辨率与独立验证。 [论文记录](https://pubmed.ncbi.nlm.nih.gov/24336419/)

### Alvaro 等，2016

《Prolonged Eyelid Closure Episodes during Sleep Deprivation in Professional Drivers》说明长闭眼的持续时间与频率在睡眠剥夺后有变化，单看平均值可能遗漏极端事件。

应用因此保留最长闭眼和长闭眼次数。当前 1.5 秒事件门槛属于应用规则。 [论文全文](https://pmc.ncbi.nlm.nih.gov/articles/PMC4957187/)

### Shekari Soleimanloo 等，2019

《Eye-Blink Parameters Detect On-Road Track-Driving Impairment Following Severe Sleep Deprivation》通过 12 名参与者的交叉设计，比较充分休息与长时间清醒后的封闭道路驾驶，并评估眼部指标。

其严重睡眠剥夺条件、红外测量设备与桌面摄像头使用存在差别。应用用它支持时间维度特征的选择，具体准确率需要另行评估。 [论文全文](https://pmc.ncbi.nlm.nih.gov/articles/PMC6760410/)

## 普通视频与实际可用性

### Soukupová 与 Čech，2016

《Eye Blink Detection Using Facial Landmarks》使用面部关键点和时间模式研究普通摄像头中的眨眼检测。

应用同样从眼部关键点提取开合度，但当前使用 Apple Vision 和自己的几何与持续时间规则。俯仰、转头、遮挡、眼镜反光都会影响这种二维测量。 [原始技术报告](https://cmp.felk.cvut.cz/ftp/articles/cech/Soukupova-TR-2016-05.pdf)

### Ghoddoosian 等，2019

《A Realistic Dataset and Baseline Temporal Model for Early Drowsiness Detection》引入 UTA-RLDD 数据集和眨眼序列的时间模型。论文讨论了模拟困倦数据的局限，并展示了轻度警觉性下降的识别难度。

应用目前按 30 秒窗口汇总，并提供 KSS 配对记录，便于检查轻度困倦的漏判。当前代码没有训练或接入该论文的模型。 [CVPR Workshops 原文](https://openaccess.thecvf.com/content_CVPRW_2019/papers/AMFG/Ghoddoosian_A_Realistic_Dataset_and_Baseline_Temporal_Model_for_Early_Drowsiness_CVPRW_2019_paper.pdf)

### Cai 等，2021

《On-road driving impairment following sleep deprivation differs according to age》比较不同年龄组的睡眠剥夺影响。年轻组与较年长组的眼部指标变化并不一致，研究也记录了出框与眼镜反光导致的追踪问题。

这提示应用需要同时报告有效画面覆盖、观察到的信号和个人感受。单次低分不足以说明状态良好。当前角度补偿属于近似投影修正。 [论文全文](https://www.nature.com/articles/s41598-021-99133-y)

## 屏幕用眼、工作时长与休息

### Portello 等，2013

《Blink Rate, Incomplete Blinks and Computer Vision Syndrome》研究屏幕阅读中的眨眼完整性及相关症状。

屏幕任务会影响眨眼。眼睛变窄和眨眼次数还受到任务、环境和眼部不适影响。应用目前将平均眨眼时长作为粗略观测指标，不完整眨眼需要更可靠的测量后才能用于判断。 [原始论文](https://doi.org/10.1097/OPX.0b013e31828f09a7)

### Argilés 等，2015

《Blink Rate and Incomplete Blinks in Six Different Controlled Hard-Copy and Electronic Reading Conditions》对照多种阅读条件和基线。

该研究支持检验任务本身对眼部行为的影响。后续可在相近阅读条件下比较个人基线，避免把工作任务变化一概解释为困倦。 [论文记录](https://pubmed.ncbi.nlm.nih.gov/26517404/)

### Galinsky 等，2000、2007

现场研究评估了额外休息对数据录入人员眼部与肌肉骨骼不适、情绪及工作表现的影响。

这些结果支持保留工作时长与休息记录。当前的 30 分钟起加分、90 分钟达到权重上限、3 分钟宽限及一分钟休息抵消一分钟负荷均是应用设定，需要根据个人记录检验。 [2000 年研究](https://pubmed.ncbi.nlm.nih.gov/10877480/) · [2007 年后续研究](https://pubmed.ncbi.nlm.nih.gov/17514726/)

## 个人自评与验证

### Kaida 等，2006

《Validation of the Karolinska sleepiness scale against performance and EEG variables》将 KSS 与表现和脑电指标对照。

应用保存 KSS 自评并配对摄像头摘要，用于修正个人评分偏差。KSS 1–9 到 0–100 的线性映射、最少 8 条记录以及 ±20 分修正上限属于工程选择。当前采用评分输出层的收缩线性修正。 [论文记录](https://pubmed.ncbi.nlm.nih.gov/16679057/)

### DROZY 数据库

DROZY 提供多模态困倦数据以及 KSS 和 PVT 反应时，可为后续离线验证提供参考。当前项目没有在该数据集上训练或评估。 [数据库原站](https://www.drozy.ulg.ac.be/)

## 后续验证应回答的问题

1. 同一人不同角度、光照和眼镜条件下，正常睁眼与闭眼的误差分别是多少。
2. 个人校准对后续独立日期的自评记录是否有帮助，避免用同一批样本同时训练和评价。
3. 持续闭眼、反复慢眨、说话、疑似哈欠和低头阅读的误判率分别是多少。
4. 画面覆盖不足时，估算读数持续多久仍有参考价值。
5. 桌前负荷规则与主观困倦、眼部不适及休息行为的关系。
6. 提高分析帧率后，眨眼时长估计能否更稳定。

当前验证以构建、数据持久化、导出和模拟时序逻辑为主。项目尚无可报告的真人准确率、灵敏度或特异度。
