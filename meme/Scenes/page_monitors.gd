extends Node2D

## 第一页：两台显示器。左边监控屏（下边框里是对讲机、人脸识别读数、两个旋钮、归档键、封存键），
## 右边档案电脑和主机。图层由 美术/_工具/同步到工程.py 生成在 page_monitors.tscn 里。
## 玩法以后接在这里：读数窗写字（$CCTV/Readout），按键换状态图（ArchiveDown、SealOpen……）。


## 人脸识别读数窗里的字，14 号字最多放 7 个。
func set_readout(text: String) -> void:
	$CCTV/Readout.text = text
