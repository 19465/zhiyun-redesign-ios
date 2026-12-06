# ZhiyunUI —— 原版 IPA 换 UI 注入层

## 这是什么

**不重写 App、不改原版一行代码**，只在原版 `智云互联_2.0.017.ipa` 上插一层新的 SwiftUI 界面。

原版的所有原生功能——**真实登录、蓝牙钥匙、IngeekDK 数字钥匙、AVP 泊车、MQTT 推送、地图导航**
——全部原样保留在二进制里，一行没动。新 UI 只是 `window.rootViewController` 的一层替换，
在「我的 → 返回原版界面」可以随时切回去。

## 原理

```
原版 智云互联.app
  └─ 智云互联 (Mach-O 主程序)
       ├─ [新增] LC_LOAD_DYLIB → @executable_path/Frameworks/ZhiyunUI.framework/ZhiyunUI
       └─ LC_CODE_SIGNATURE 已剥离（改动二进制后原签名失效）
  └─ Frameworks/
       ├─ IngeekDK.framework / MQTTClient.framework / ... （原版全保留）
       └─ [新增] ZhiyunUI.framework   ← 新 UI 在这里
```

1. `patch_ipa.py` 在主程序 load command 区插入一条 `LC_LOAD_DYLIB`（该区有 18KB 空闲，够用）
2. dyld 加载主程序时顺带加载 `ZhiyunUI.framework`
3. framework 里的 `ZYEntry.m` 用 `__attribute__((constructor))` 在加载阶段挂通知
4. App 第一次 `didBecomeActive` 时，`ZhiyunOverlay.install()` 把 window 的根控制器换成 SwiftUI 新界面
5. 点「返回原版界面」立刻换回原 rootViewController

## 新 UI 里有什么

| 能力 | 来源 |
|---|---|
| 车况 911（80 字段）| 逆向还原的协议 + `SERVICE_911.txt` 样例 |
| 车控 970（27 条动作）| 逆向还原的 `instruction` + `subType` + `passwordType` |
| 权限树 972（102 节点）| `SERVICE_972.txt` 权限门控，`state=0` 直接拦截 |
| SCode 签名 | `MD5(bundleID:timestamp[len-3]:sortedParams)` |
| globalId | `b64(b64(hex))+"j"+b64(UUID)` |
| 错误码 | TBOX_CONTROL 104 条 + CHERY_CODE 64 条 + SDK 28 条 |
| 演示模式 | 无账号时读样例 + 本地状态推演，装上就能点 |

## 构建

CI：`.github/workflows/build-overlay.yml`（`macos-15`，`workflow_dispatch` 手动触发）

产物：`ZhiyunOverlay-IPA` artifact → `build/ZhiyunOverlay.ipa`

本地重打：
```bash
python3 patch_ipa.py \
  --app <解包的.app> \
  --framework <编出的 ZhiyunUI.framework> \
  --install-path "@executable_path/Frameworks/ZhiyunUI.framework/ZhiyunUI" \
  --out out.ipa
```

## 安装

注入后原签名失效，**必须重签**：
- TrollStore 直接装（需先装 TrollStore）
- Sideloadly / AltStore 用 Apple ID 自签
- 爱思助手「一键签名」
- 企业证书签名
