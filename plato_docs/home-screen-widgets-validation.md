# Nghiệm thu widget Android Plato

Ngày chốt: 18/12/2026. Người dùng xác nhận đã tự cài APK, dùng widget trên điện thoại thật và thấy hoạt động ổn định; yêu cầu chốt tính năng tại đây. Ghi nhận là nghiệm thu do người dùng báo, không tự suy ra model/API/launcher hoặc chứng nhận mọi OEM.

Phạm vi lượt chốt: giữ UI và hành vi hiện tại, rà soát coverage, chạy regression còn thiếu trong môi trường có sẵn, gom tài liệu và dọn prototype/artifact dư. Loại A; không tự commit/push/phát hành.

| Hạng mục | Phân loại | Kết quả |
|---|---|---|
| Code/caller | required — completed | Bỏ đường build P0/P1 phụ thuộc work; cả hai route render regression đều nhường Looper và hủy khi destroy. |
| UI states | required — completed | Renderer/source production giữ nguyên;40 golden hashes giống từng byte; ảnh native hiện hành lưu gọn. |
| Test | required — completed |376 Flutter;2961 native API24/37; cache/intent, lifecycle, PSS resize và ENOSPC thật đạt. |
| Sheet localization | reviewed-no-change | Source đã sync từ Sheet; không sửa chuỗi trong lượt chốt. |
| Generated output | required — completed |1 exporter consistency test,10 docs tool tests, strict validator0 lỗi/0 cảnh báo, DOCX current. |
| Mapping/UC | reviewed-no-change | UC14/15/27/31 giữ đúng hành vi; scanner không có unclassified, không thêm lib file/mapping mới. |
| Tài liệu | required — completed | [Đặc tả/bảo trì](home-screen-widgets.md) và báo cáo nghiệm thu này; không giữ chuỗi báo cáo tiến độ chồng nhau. |
| Cleanup | required — completed | Giữ regression/runner cần bảo trì; bỏ prototype,13 báo cáo cũ,2 entry P0/P1 và8 bộ QA/output,4 bản sao APK QA; thu hồi khoảng56.28GiB trên ổ D. |
| Máy thật | reviewed-no-change | User-reported pass theo xác nhận trên; không yêu cầu test lại. |
| OEM/cloud chưa có môi trường | not-applicable cho nghiệm thu hiện tại | Không đánh dấu pass hoặc tự dùng tài khoản chính để QA. |

## Kết quả chạy lại trong lượt chốt

[Tóm tắt có cấu trúc](assets/home-widgets/verification.json) giữ counts, SDK/bounds/font, source/APK hashes và kết quả; không giữ APK/log/AVD rời rạc trong source. Không cộng số test lịch sử vào số chạy mới.

| Kiểm tra | Kết quả |
|---|---|
| Full Flutter suite |**376/376 pass**, gồm các regression dữ liệu, navigation, session, sync, notification và responsive đã có. |
| Fixture exporter |**1 pass**,324 fixture từ builder/domain hiện hành; output tạm vào work/widget-qa. |
| Assets exporter consistency |**1 pass**, fonts/SVG/palette/rank/en-vi resources khớp nguồn app/Sheet. |
| Analyzer widget/integration/fixture |**No issues found**. Phạm vi rộng thêm Workout có3 info có sẵn trong HEAD: Matrix4.scale animation và hai context trong duplicateRoutine; không đổi chúng và không ghi analyzer toàn app sạch. |
| Native contract API24 |**1300 pass**:650 tại130×110/50dp,font2 và650 tại304×233/108dp,font1,320dpi. Xác nhận fallback font legacy, bounds và UI mới. |
| Native contract API37 |**1300 pass**, cùng hai cấu hình;650 lượt mỗi suite, receiver phản hồi ở lượt3; batch lớn nhất675/741ms. |
| Native UI API37 |**336 pass** trên7 cỡ, cả hai widget, font1/2,0/12/50/100/1000/100000 tuần, sáng/tắt;40 PNG trùng SHA256 với UI đã chốt. Batch tối đa577/584ms; receiver phản hồi trong suite. |
| Cache/owned intent |**25 pass**, SharedPreferences/CAS/scope/generation/locale, reject URI/action/query/fragment/replay/ID lạ và compact quick. |
| Hủy test giữa chừng |Destroy sau6 lượt; callback còn lại hủy, không tạo kết quả hoàn tất. |
| Release/R8 |Build entry chính đạt; min24/target36, ARM64/x64 AOT, non-debuggable, backup tắt, không QA class/entry. Hai provider thật qua OS host đạt. |
| Host thật |Min/font2,wide,max/font2;8 instance/8 size variants; xóa cuối/re-add ID mới đều đạt; hit area48dp. |
| PSS resize |8 widget,6 vòng min/max; max observed provider**149304KiB (~146MiB)**, host86327KiB. Đây là mẫu quan sát, không phải kernel peak-PSS hay SLA mọi thiết bị. |
| ENOSPC thật |Tmpfs1MiB chỉ lên prefs QA: kernel và app gặp ENOSPC; worker RETRY; snapshot gốc giữ nguyên; sau tháo mount, count12 và revision mới phục hồi. Không làm đầy /data; root/mount/bind được khôi phục. |
| ANR |**0 ANR mới của Plato QA** trong các lượt API24/37. ANR framework Phone/System UI/Launcher của image API37 được tách khỏi ứng dụng. |
| Tài liệu |Strict0 lỗi/0 cảnh báo, Word current,10 Python tools tests đạt; không sửa DOCX/localization generated trực tiếp. |

Tổng native chạy mới: **2600 contract +336 UI +25 cache/intent =2961**. Không tính việc bấm/chụp/resize hoặc các mẫu PSS là test case native bổ sung. Renderer production SHA256 `929cb47f18a1fde6a66ecec22deffdf4d2474ce5f730ddcd69f63b4731c0dac1` giữ nguyên; QA release SHA256 `789223f0172f3de66b4613f11abeca5fe096d989e302361cc9bcc686435e9468` cũng không đổi sau dọn prototype. Debug build cuối46.8s, release69.1s; ký QA, không phải phê duyệt phát hành.

![Hai widget release qua OS host](assets/home-widgets/native-release.png)

![API24 fallback font và chuỗi1000](assets/home-widgets/native-api24.png)

## Coverage đã đối chiếu

| Nhóm | Nơi kiểm chứng |
|---|---|
| UI-01…04: tier/halo/rank/bounds/font/neutral |Native contract/UI mới,40 golden hashes, exporter; người dùng xác nhận trên điện thoại. |
| DATA-01…04: tuần/timezone/lịch sử/corrupt snapshot |snapshot/builder/reader/presentation/database unit tests; native cache; integration P5. |
| RACE-01…02 và SEC-01 |coordinator/gateway/bridge tests, native25 scope/generation/URI; account reset/error/late worker tests. |
| NAV-01…03 và REG-01…02 |launch handler và full Flutter suite mới; [integration/data-navigation lịch sử](assets/home-widgets/verification-history.json), cold/warm/conflict/notice/permissions/owned actions đã đạt trên APK entry chính. Không gọi cloud thật để tạo account. |
| LIFE-01…03 |P5 đã kiểm chứng kill/force-stop/reboot khóa/PIN unlock/update/OS restore-remap/last-instance. Lượt mới kiểm tra hủy Activity, actual host/re-add và receiver dispatch. |
| SYS-01…02 |Doze/Battery Saver/chu kỳ periodic tự nhiên/trim và provider kill kế thừa; ENOSPC thật, RETRY/phục hồi và PSS nhiều instance mới. |
| BUILD-01 |Build debug/release hiện tại và audit binary; runtime mới24/37, baseline30/31/34/36 và headless upgrade/lifecycle được lưu tóm tắt lịch sử. |

[Kết quả P5 kế thừa](assets/home-widgets/verification-history.json) ghi rõ nguồn, cấu hình, mẫu cold-start chậm lẫn kết quả cuối. Không tuyên bố đã chạy lại toàn bộ7150 render/lifecycle của mọi API trong lượt này hoặc mọi cold start dưới5s. Tất cả ca thiếu có thể thực thi an toàn trong môi trường hiện có đã được xử lý; không còn bug/blocker widget hoặc test bắt buộc chưa hoàn tất trong phạm vi nghiệm thu.

## Chốt phạm vi

Người dùng đã xác nhận dùng ổn định trên điện thoại và yêu cầu chốt; không tiếp tục giữ mục “chưa có máy thật” như blocker. Model/API/launcher không được cung cấp nên không tự điền hoặc suy rộng thành chứng nhận Samsung/Xiaomi/foldable/giọng TalkBack trên mọi phần cứng. Focus/action TalkBack và PIN unlock đã có bằng chứng emulator ở P5; trải nghiệm giọng đọc từng thiết bị nằm ngoài chứng nhận này.

Môi trường hai tài khoản cloud QA thật chưa được cung cấp từ các lượt trước. Các ca local/integration account isolation, reset, failure và race đã đạt; không dùng tài khoản chính hoặc tự tạo dữ liệu backend để thay cho môi trường QA. Đây là giới hạn chứng nhận, không ghi pass cho cloud thật và không để thành TODO phát triển widget chưa xong. iOS/phát hành/commit/push không nằm trong yêu cầu chốt.

Sheet **reviewed-no-change** trong lượt này; source đã updated-and-synced trước đó. UC14/15/27/31 **reviewed-no-change** vì không đổi nghiệp vụ. Những thay đổi app/UC/Word đã có trước lượt chốt được giữ nguyên.

## Dọn dẹp và bàn giao

[Biên bản cleanup](assets/home-widgets/cleanup.json) ghi các đường dẫn đã kiểm tra nằm trong workspace, không có reparse point, mọi AVD đã dừng trước khi xóa. Đã bỏ8 thư mục prototype/QA/output (gồm ảnh hệ thống và AVD chỉ phục vụ QA),13 báo cáo tiến độ/ANR cũ đã gom vào hai tài liệu hiện hành,2 Dart entry prototype P0/P1 và các nhánh Gradle tương ứng. Bốn bản sao APK QA trong build outputs cũng đã xóa sau khi nhận diện package bằng aapt để tránh nhầm với APK production; khi cần bản cài mới, build release mặc định như tài liệu kỹ thuật. Thư mục làm việc lượt chốt và cache Python của tools cũng đã dọn. Chênh lệch dung lượng trống ổ D quan sát được khoảng**56.28GiB**; không dùng tổng kích thước logical của sparse AVD để phóng đại dung lượng thu hồi.

Giữ8 Dart unit/widget test files, integration app, fixture/benchmark entry có guard, exporter consistency test, debug-only native regression và bộ CLI QA. Chỉ giữ4 ảnh native,40 golden hashes và hai JSON tóm tắt nghiệm thu/lịch sử; không giữ cả ma trận PNG, APK, log, dump XML hoặc AVD trong source. Output QA tương lai được ignore ở work/widget-qa. Không xóa SDK/AVD cá nhân ngoài workspace hoặc nguồn UC/Word.

**Kết luận: đóng P0–P5 và tính năng widget Android tại phạm vi người dùng đã chấp nhận; không còn hạng mục required chưa xử lý.** Đây là trạng thái sẵn sàng bàn giao trong working tree, không phải thao tác commit, push hoặc phát hành tự động.
