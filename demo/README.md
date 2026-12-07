# 演示图片与素材

来源：D:/work_spase/SoftWareEngineering/asset/Desk/with_person
已转为 1280 宽 JPG，便于仓库和 PPT 使用。

## 文件

| 文件 | 内容 | 用途 |
|---|---|---|
| base.jpg | 空桌，10 个座位空闲 | 基准图 |
| 02-in-use.jpg | 2 人有物，读者在座 | 使用中 |
| 03-left-objects.jpg | 3 件物品、0 人 | 人走物留 / 无主占用 |
| 04-multi-objects.jpg | 多桌非空 | 对照 |
| 05-crowd.jpg | 多人多物 | 对照 |
| roi-base.jpg | base 的 10 个 ROI 叠加 | 标定说明 |
| roi-3b0p.jpg | 3b0p 的 ROI 叠加 | 标定说明 |
| manifest.json | 帧顺序与说明 | 自动化/演示脚本 |

## 建议演示序列

1. base.jpg：所有座位空闲。
2. 02-in-use.jpg：读者在 A-02 使用，桌面非空。
3. 03-left-objects.jpg：读者离开 A-07，桌面仍有 3 件物品，进入无主占用候选。
4. roi-3b0p.jpg：展示 A-07 的 ROI 和证据裁剪范围。
5. 04-multi-objects.jpg：多桌非空对照，说明不是只对单桌有效。

说明：图片为受控演示素材，不代表真实摄像头精度；真实环境需重新标定 ROI。
