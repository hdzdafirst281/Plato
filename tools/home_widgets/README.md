# Regression widget Android

Bộ công cụ bảo trì cho hai widget production. Thay cho các prototype và script theo từng đợt trong `work/widget-native-p*`. Dữ liệu sinh ra nằm ở `work/widget-qa/` (Git ignored); không lưu APK, log hoặc AVD vào source.

Python lấy Android SDK từ `ANDROID_SDK_ROOT`, `ANDROID_HOME` hoặc `android/local.properties`; tìm ADB trên PATH hoặc trong SDK. Chỉ dùng AVD QA tên `Plato_P5_API…`/`Plato_Widget_Tablet_P0` trên serial emulator5554/5556. Không chạy trên app/tài khoản cá nhân; tools chỉ thao tác package `.widgetdev`/`.widgetrelease`. UI golden hiện tại dành cho AVD `Plato_P5_API37.0`,320dpi,font1/2; các runtime khác dùng kiểm tra hình học/contract, không giả định pixel giống hệt.

## Chuẩn bị

Tạo AVD QA riêng bằng Android Studio từ image đã cài. Không cần giữ các AVD/download của đợt phát triển. Baseline thử runtimeAPI24 và37 với minSdk24/target36; không nâng target chỉ để chạy QA. Chạy build/test Flutter tuần tự, **dừng emulator khi build và dừng Gradle daemon của phiên trước khi cold boot** để tránh thiếu RAM. API37 dùng4GB RAM; không gộp ANR Phone/System UI/Launcher của image vào ANR Plato.

Từ `plato_gymapp/`:

```powershell
flutter test --no-pub
flutter test --no-pub test/manual/export_widget_cases.dart
python scripts/test_export_home_widget_assets.py
$env:PLATO_WIDGET_E2E='true'
flutter build apk --debug --no-pub --target lib/main.dart
flutter build apk --release --no-pub --target lib/main.dart
Remove-Item Env:PLATO_WIDGET_E2E
```

Cài `app-debug.apk` vào AVD QA đang dùng. Release tool kiểm tra package trước khi cài APK `app-release.apk`; cả hai bản QA đều dùng flag E2E, entry chính và signing QA. APK app thông thường không cần flag này để có widget. Không dùng QA build để phát hành.

Fixture324 ca được xuất từ cùng Dart builder/domain (en/vi, bốn cấp lửa, tám rank, cache trung tính/hỏng/hết hạn); không đọc DB/prefs/tài khoản app thật. `test/manual/widget_release_entry.dart` chỉ dành cho benchmark/seed fixture anonymous trong package QA, có guard chống dữ liệu khác fixture; không thay entry mặc định.

Trên AVD mới cần dữ liệu12 tuần cho host/stress: build QA release với target `test/manual/widget_release_entry.dart`, cài/mở đúng package `.widgetrelease`, chờ entry hoàn tất benchmark và khôi phục12 session synthetic. Sau đó **build/cài nâng cấp lại release với target `lib/main.dart`**, giữ dữ liệu fixture. Audit từ chối marker AOT `widget_qa_bench_done` của seed entry; không dùng APK seed để báo release production-entry đạt. Native650 và UI336 dùng fixture export riêng nên không cần seed DB.

## Các kiểm tra giữ lại

Từ repository root, chọn Python đã cài hoặc `.venv/Scripts/python.exe`:

```powershell
python tools/home_widgets/native_probe.py minimum --width 130 --square 110 --compact 50 --font 2 --require-current-probe
python tools/home_widgets/native_probe.py wide --width 304 --square 233 --compact 108 --font 1 --require-current-probe
python tools/home_widgets/capture_ui.py
python tools/home_widgets/check_cancellation.py
python tools/home_widgets/cache_checks.py
python tools/home_widgets/verify_release.py
```

- Native probe:650 contract/render checks và650 main Looper turns; receiver phải dispatch khi suite còn chạy. Dùng được trên các AVD API được guard cho phép.
- UI capture:336 ca/2 font,40 PNG so SHA256 với `plato_docs/assets/home-widgets/golden-sha256.json`; gallery pending được chụp riêng, không chạy lại cả matrix. Không tự cập nhật baseline khi fail.
- Cancellation: đóng Activity khi test đang chạy; xác nhận callback còn lại bị hủy và không xuất file kết quả hoàn tất.
- Cache/intent:25 ca SharedPreferences/CAS, scope/generation/locale và URI/owned-ID. Cần hai widget `.widgetdev` được pin; tool có thể mở dialog thêm widget trên AVD AOSP. Dùng API37 cho thao tác pin tự động.
- Release: R8/non-debuggable, backup tắt, không QA class/entry, AOT/package/assets đúng; hai provider thật qua OS host. Sau cùng xóa binding và thu hồi quyền bind.

Integration app đầy đủ ở `plato_gymapp/integration_test/home_widgets_test.dart`. Chạy với package E2E trên AVD riêng; khi log báo `WIDGET_TEST_WAITING_FOR_PINS`, pin cả hai widget production của **app QA** qua launcher trong thời gian handshake. File có guard package để tránh sửa app cá nhân. Test bao gồm draft readiness, navigation/conflict, notification route, quyền, double tap, lưu dữ liệu và invalidation. Tài khoản cloud thật không được tạo/đụng tới để thay cho fixture.

## Kiểm tra tài nguyên có chủ đích

`host_checks.py` cần quyền bind tạm cho `.widgetdev` qua `adb shell appwidget grantbind --package vn.zenithas.plato.widgetdev --user 0`. Kiểm tra min/wide/max,8 instance/multi-size,6 vòng resize và PSS; output là **max observed PSS**, không phải peak-PSS của kernel. Sau chạy gọi Activity với `hostRelease=true, deleteHost=true`, chờ hết ID và revoke bind. Chỉ dùng fixture anonymous12 tuần đã khai báo trên app QA.

`storage_pressure.py` là ca fault injection chỉ dành cho AVD API37 userdebug disposable, bắt đầu không root/không host binding. Tool kiểm tra profile anonymous, chuyển adbd root tạm, clone prefs trong thiết bị và mount **tmpfs1MiB chỉ lên prefs của `.widgetrelease`**. Yêu cầu kernel/app thật gặp ENOSPC, worker RETRY, snapshot gốc giữ nguyên và phục hồi sau tháo mount. Không làm đầy `/data`, không chạm package canonical. `finally` tháo mount, xóa bản sao QA, bỏ binding và unroot. Không dùng script này trên điện thoại thật hoặc môi trường có dữ liệu cần giữ.

Kết thúc: khôi phục font/density/locale và các setting đã đổi, xóa binding/permission QA, kiểm tra không mount/root còn sót, tắt đúng AVD rồi dọn `work/widget-qa/`. Không xóa SDK/AVD cá nhân hoặc tự cập nhật Word/localization generated. Kết quả nghiệm thu và giới hạn ở [validation](../../plato_docs/home-screen-widgets-validation.md).
