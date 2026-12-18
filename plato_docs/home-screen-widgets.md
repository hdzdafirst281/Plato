# Widget chuỗi Plato trên Android

Trạng thái: **đã hoàn thiện và được người dùng chấp nhận ngày18/12/2026** sau khi tự cài APK và sử dụng ổn định trên điện thoại thật. Tài liệu này cùng [báo cáo nghiệm thu](home-screen-widgets-validation.md) thay cho các draft và báo cáo tiến độ P0–P5 trước đây. Nguồn nghiệp vụ vẫn là UC14, UC15, UC27 và UC31; không tự phát hành hoặc thay đổi quy tắc ứng dụng.

## Phạm vi và UI đã chốt

| Nội dung |2×2|2×1|
|---|---|---|
| Header |Badge rank theo Profile bên trái; logo Plato bên phải|Icon P nét trắng, padding trên/phải cân bằng|
| Chuỗi |Icon trái; số và nhãn `tuần`/`wk` bên phải, nhãn canh giữa với số|Icon và số/nhãn ở bên trái, không có rank|
| Hành động |Toàn widget → Workout; Play + Tập nhanh → LogWorkout trống|Toàn widget → Workout|
| Halo |Ellipse rộng quanh toàn cụm chuỗi|Vòng tròn đối xứng quanh icon; không mask cắt phía text|
| Bounds metadata |130×110 tới360×300dp|130×50 tới360×160dp|

Số cell2×2/2×1 là gợi ý cho launcher, không phải kích thước pixel cố định. Kích thước thực lấy từ AppWidget options. Renderer đo chữ/badge và bố trí theo bounds/font scale; không đổi provider2×2 thành2×1, bỏ hành động hoặc rút số thành `999+`. Icon không tăng kích thước theo cấp lửa. Vùng chạm Tập nhanh tối thiểu48dp, lớn hơn phần nền nút nhìn thấy ở card thấp.

Màu/cấp lấy từ component và palette Plato:0 xám,1–49 cam,50–99 xanh, từ100 tím. Chỉ sáng khi có dữ liệu, chuỗi>0 và đã tập trong tuần. Khi chưa tập/đứt chuỗi: icon/số xám, nền đen, tắt halo. Cường độ halo cố định cho mọi cấp:2×2 tâm30%/giữa17%;2×1 tâm36%/giữa20%; không pha trắng và không tăng sáng theo tier. Giữ nguyên màu SVG/số gốc và bán kính đã duyệt. Halo được clip trong card/bounds Android, không hứa vẽ ngoài vùng launcher cấp.

![UI native đã chốt](assets/home-widgets/native-active.png)

![Trạng thái chưa tập/đứt chuỗi](assets/home-widgets/native-pending.png)

## Dữ liệu và tính nhất quán

```text
WorkoutRepository + hồ sơ/rank cục bộ + locale + clock
  → WidgetSnapshotBuilder / StreakCalculator
  → HomeWidgetCoordinator (gộp sự kiện, kiểm tra scope/generation)
  → home_widget candidate JSON
  → WidgetCache gate native
  → SquareProvider / CompactProvider → RemoteViews
```

- Dùng cùng `StreakCalculator` với app: tuần bắt đầu thứ Hai; chỉ workout hợp lệ đã lưu, đã kết thúc, chưa xóa và có set hoàn thành được tính. Draft/optimistic UI không được dùng làm lịch sử đã tập. Chưa tập tuần này vẫn có thể giữ chuỗi nối từ tuần trước.
- Rank lấy `activeRankId` đã lưu; widget không tự audit, phát thưởng hoặc tính lại rank. Không thêm schema/migration/backend riêng.
- Snapshot version1 gồm scope, generation, revision, thời điểm tạo/hết hạn, tuần địa phương, UTC offset, locale, state, count, trạng thái tuần và rank. Không chứa lịch sử workout, tên người dùng, email hoặc credential.
- State: `setupRequired`, `noHistory`, `pending`, `active`, `unavailable`. Cache thiếu/hỏng/sai version, tuần, timezone, locale hoặc scope trả UI trung tính; không hiển thị số/rank giả hoặc cache của tài khoản cũ. Lỗi đọc tạm không thay snapshot tốt còn hợp lệ trong cùng ngữ cảnh.
- Native chỉ promote candidate mới hợp lệ qua gate đồng bộ. Generation/scope được kiểm tra lại khi tác vụ hoàn tất; refresh đảo thứ tự hoặc worker cũ không ghi lại dữ liệu sau chuyển/xóa/đăng xuất tài khoản.
- Invalidation diễn ra trước reset account/local data; nếu reset thất bại, giữ trạng thái chưa xác định tới khi dọn thành công. Không thay policy xung đột local/cloud của app.

## Điều hướng và vòng đời

URI/action được allowlist và gắn với widget ID thực sự sở hữu. PendingIntent không mang credential; intent lạ/hỏng/query/fragment, replay từ history và Tập nhanh trên provider2×1 bị từ chối. URI được gỡ trước khi đi vào router Flutter.

Launch handler chờ shell/navigation và draft readiness; dedup initial event/stream cùng một lần bấm, vẫn nhận lần bấm thật tiếp theo. Tập nhanh dùng helper conflict và permission hiện hữu trước `startNewEmptyWorkout()`. Khi đang tập, người dùng chọn giữ/hủy/bắt đầu mới theo app; không tự ghi đè session hoặc tự bật chạy nền. Body giữ hành vi về Workout khi app cold/warm/resume.

Foreground refresh sau khi lưu/sửa/xóa lịch sử, cập nhật hồ sơ/rank, sync, đổi locale và resume. Background dùng dispatcher Workmanager hiện có, unique periodic job khoảng một giờ, one-shot khi cần. Reboot/unlock, package replacement, ngày/giờ/timezone/locale cũng có thể yêu cầu refresh. Không có instance thì không đọc DB cho widget và hủy job widget; các job khác giữ nguyên.

Refresh là best effort, chịu Doze, giới hạn nền/OEM và force-stop; không cam kết đúng phút chuyển tuần hoặc tự chạy khi force-stop. Worker không mở migration trên DB không tương thích/đang khóa, không gọi cloud hoặc yêu cầu foreground service/exact alarm/quyền notification mới. Công tắc thông báo không chi phối widget. Restore/remap ID giữ đúng action từng instance và cờ restore-completed. Payload bitmap nhiều size được giảm raster scale theo ngân sách RemoteViews; không đổi nghĩa/bounds/hành động.

## Nguồn chuẩn và build

- Dart: `plato_gymapp/lib/features/home_widgets/`; native: `android/app/src/main/kotlin/vn/zenithas/plato/widgets/`.
- Bridge `home_widget0.10.0`, Workmanager dùng dispatcher hiện hữu. SDK đang resolve min24/target36; không tự nâng target37 vì đã thử runtime37.
- Assets/font/logo/rank/palette/SVG từ hệ thống Plato. `scripts/export_home_widget_assets.py` xuất bundle native và resources; `scripts/test_export_home_widget_assets.py` chống drift.
- Chuỗi en/vi theo [quy trình i18n](../plato_gymapp/lib/i18n/README.md): Sheet → `dart scripts/fetch_langs.dart` → exporter. Không sửa trực tiếp JSON/Dart localization generated. Sheet đã updated-and-synced ở các lượt tính năng/UI; lượt chốt không đổi key.
- Build app thông thường dùng `lib/main.dart`, manifest production có đủ hai provider/receiver/worker/resources; widget nằm trong APK release mặc định. Không cần bật flag QA để có widget.

```powershell
# Từ plato_gymapp/, với signing release được cấu hình như app hiện có
flutter build apk --release
```

Chỉ khi kiểm thử, đặt `PLATO_WIDGET_E2E=true` để build package riêng `.widgetdev` hoặc `.widgetrelease` với signing QA. Không dùng bản QA để phát hành. Activity/fixture/backup agent/probe nằm trong `src/debug/`, không có trong binary release. Đường build prototype P0/P1 và các entry cũ đã loại bỏ; không còn phụ thuộc mã nguồn trong `work/`.

## Bảo trì và kiểm chứng

Giữ unit/widget tests ở `test/features/home_widgets/`, integration ở `integration_test/home_widgets_test.dart`, exporter test, và [bộ công cụ QA](../tools/home_widgets/README.md). Output sinh vào `work/widget-qa/` được ignore; tài liệu chỉ giữ ảnh và tóm tắt có giá trị nghiệm thu.

Bộ native regression nhường main Looper giữa từng ca; ghi nhận probe receiver trong lúc ma trận còn chạy và hủy callback khi Activity destroy. Không chạy hàng trăm phép render trong `onCreate()` như prototype cũ; lỗi này từng làm receiver boot chờ74–82s trong bản QA. Giữ View trên main thread, không đẩy View/cache mutable sang luồng khác.

Đọc [báo cáo nghiệm thu](home-screen-widgets-validation.md) để phân biệt kết quả chạy mới, bằng chứng P5 kế thừa và xác nhận máy thật của người dùng. Các thiết bị/OEM, tài khoản cloud QA hoặc điều kiện hệ thống chưa có môi trường không được tự đánh dấu pass. iOS và chứng nhận mọi launcher/thiết bị không thuộc lần chốt này.
