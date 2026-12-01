# App Store 提出の準備

> 名前・説明・キーワードなどの正本は `docs/app-store.json`（`.github/workflows/asc.yml` の metadata が App Store Connect に API で入れる）。ここは審査の危険と、本人がすることの記録。

| 項目 | 内容 |
|---|---|
| Bundle ID | com.enludus.daily.024 |
| アプリ名 | ゆうやけ釣りポーカー / Fish Hand: Dusk Lake Poker |
| サポート URL | https://github.com/enludus-daily/app-20261201-fish-hand/issues |
| プライバシーポリシー URL | https://github.com/enludus-daily/app-20261201-fish-hand/blob/main/PRIVACY.md |
| 年齢区分の答え | 暴力・Web 閲覧・生成 AI・ユーザー間のやりとりはなし。**「疑似ギャンブル」だけ本人が判断**：ポーカーの役の名前と倍率を使うが、賭け・チップ・お金・カジノの場面・トランプの絵はない（魚の札と点だけ）。「なし」なら 4+、「まれ／軽度」なら区分が上がる見込み |
| 輸出コンプライアンス | `ITSAppUsesNonExemptEncryption = NO`（標準の暗号だけ。ビルドの答えは asc が NO で入れる） |

## 審査の危険

- 4.3(b) の種類に当たらない理由：懐中電灯・効果音・壁紙・単純なタイマー・占い・出会いのどれでもない。決まり（投げる場所の出方・役・札の効き目・湖の目標）を持つゲーム
- 既存のアプリとの意味のある違い：カードを引くかわりに「どこに投げるか」を選び、出る魚（種類＝マーク、大きさ＝数字）が場所で変わる。深みは大物か長靴の賭け。iOS で同じ遊びは見当たらない（#69 の調べ）
- 長く使える価値（4.2）：日付で決まる今日の湖と続けた日数、役の図鑑・大物の記録・札 30 枚（Pro 60 枚）の組み合わせ、湖 8（Pro 16）
- 他社の名前・商標・見た目を使っていないか：使っていない（名前・説明に他のゲームの名前を入れない。トランプの絵札も使わない）。絵はすべて Canvas で自作、音は端末で合成
- 賭けの要素：お金・チップ・賭けはない（点を競うだけ）。上の年齢区分の注を参照
- Apple Intelligence を使う場合、使えない端末での動き：使わない

## 収益の道筋（本人が選ぶ）

- 買い切りの Pro ¥480（StoreKit 2、`com.enludus.daily.024.pro`）。広告なし
- 理由：README の「課金」と勝算の表

## App プライバシーの答え（下書き。申告は本人。公開 API がない）

- データの収集：**なし**（根拠：通信しない、解析・広告 SDK なし、保存は端末の UserDefaults だけ）
- トラッキング：なし
- Privacy manifest：`App/Resources/PrivacyInfo.xcprivacy`（UserDefaults: CA92.1）

## スクリーンショット

CI の artifact `screenshots`（iPhone Duo のシミュレータ）。足りない画面は本人と相談。

## 本人がすること

- [ ] 枠 024 の App を App Store Connect に足す（足したら products → TestFlight → metadata を出す）
- [ ] App プライバシーを申告する（API がない）
- [ ] 年齢区分を答える（疑似ギャンブルの判断）
- [ ] TestFlight で動作を確かめる（内部テストのグループ `daily-internal` に自動で配信される）
- [ ] スクリーンショットを確かめる
- [ ] 審査に提出する
