# UI/UX cho Plato: thống nhất animation và ngôn ngữ chuyển động

Ngày tổng hợp: 2026-11-29. Phạm vi: ứng dụng Flutter trong `plato_gymapp/`.

Tài liệu bổ sung cho [bốn UX Laws](ui-ux-laws.md), dùng khi thiết kế hoặc review motion của Plato. Mục tiêu là để cùng một loại tương tác có phản hồi dễ nhận biết, chuyển trạng thái liền mạch và không cản trở tác vụ.

**Phân biệt ba lớp thông tin:** mục 1 ghi nhận video người dùng cung cấp; mục 3 mô tả code tại thời điểm đọc; các mục còn lại là hướng dẫn áp dụng đề xuất. Không coi mọi hiệu ứng trong video là chức năng đã có hoặc tiêu chuẩn bắt buộc của Plato.

## 1. Video thể hiện điều gì?

Nguồn: file người dùng cung cấp `318abafb-1a2a-4d29-a28e-d13898b84337.mp4`, dài khoảng 59,70 giây, khung hình 576 × 1280. Tên tài khoản hiển thị trong bản ghi là Motion UI Interface / `@motion_ui_interface`. Phân tích dựa trên hình ảnh, chữ trong video và chuỗi khung hình theo thời gian; không có bản phiên âm âm thanh.

Video mở đầu bằng ý tưởng ứng dụng tạo cảm giác mượt qua những chi tiết tương tác. Sau đó, mỗi ví dụ được trình bày ở tốc độ thường và quay chậm, kèm đồ thị. Các khoảng thời gian bên dưới là vị trí xấp xỉ trong file, bao gồm cả phần quay chậm; **không phải thời lượng animation thực tế**.

| Vị trí trong video | Minh họa quan sát được | Thông số ghi trên màn hình | Điều rút ra để cân nhắc cho Plato |
|---|---|---|---|
| Khoảng 00:03–00:11 | Nút thu nhỏ khi nhấn rồi bật trở về, có vượt nhẹ trước khi ổn định | Scale 95%, sau đó spring back | Cho biết đã nhận thao tác; cùng loại nút dùng cùng phản hồi |
| Khoảng 00:12–00:21 | Danh sách đi theo tay kéo với độ dịch chuyển nhỏ hơn, có chỉ báo làm mới | Ngón tay 100% → danh sách 35% | Cảm giác lực cản và liên hệ trực tiếp với gesture |
| Khoảng 00:21–00:29 | Các chữ số cuộn để chuyển từ tổng cũ sang tổng mới | Các chữ số lệch nhịp 100 ms | Làm rõ việc một giá trị vừa thay đổi |
| Khoảng 00:29–00:40 | Hàng được kéo nổi lên; hàng bên cạnh dịch chuyển nhường chỗ; khi thả thì ổn định | Scale 105%, các hàng khác trượt 200 ms | Giữ người dùng nhận ra phần tử đang di chuyển và vị trí thả |
| Khoảng 00:40–00:48 | Card mở rộng nhanh lúc đầu, chậm dần khi tới kích thước đích | Ease-out, 350 ms | Giữ liên hệ giữa trạng thái thu gọn và mở rộng |
| Khoảng 00:48–00:55 | Vòng tròn được vẽ trước rồi đến dấu tích | Vòng tròn → dấu tích, 470 ms | Phản hồi hoàn tất có thứ tự rõ ràng |

Các tỷ lệ và thời lượng trên là thông số minh họa của video, không phải kết quả đo từ code và không được tự chuyển thành token Plato. Video không cung cấp bằng chứng đo hiệu năng hoặc usability của Plato.

**Điểm tổng hợp:** sự thống nhất đến từ quan hệ giữa thao tác, trạng thái và phản hồi. Các hiệu ứng có thể khác nhau theo vai trò; không cần mọi thành phần đều nảy, cuộn số hoặc dùng chung một thời lượng.

## 2. Thống nhất animation nghĩa là gì trong Plato?

Một nhóm tương tác nên thống nhất về:

- **Ý nghĩa:** nhấn là phản hồi thao tác; loading là đang xử lý; dấu thành công là kết quả đã được xác nhận theo contract hiện có.
- **Nhịp:** cùng loại thay đổi dùng cùng nhóm duration và curve, thay vì mỗi màn hình tự chọn một bộ số.
- **Hướng và điểm xuất phát:** chuyển động giúp hiểu nội dung đến từ đâu, đang đi đâu; gesture do người dùng điều khiển phải bám theo thao tác.
- **Vòng đời:** rebuild, tải lại dữ liệu hoặc đổi tab không tự trở thành lý do phát lại hiệu ứng giới thiệu.
- **Khả năng gián đoạn:** khi dữ liệu đổi hoặc người dùng rời màn hình, motion không được tiếp tục điều khiển một trạng thái cũ.
- **Accessibility:** giảm chuyển động vẫn giữ nguyên thông tin, kết quả và khả năng thao tác.

Đây là nguyên tắc thiết kế đề xuất cho Plato. Tài liệu Material về duration/easing cũng khuyên điều chỉnh thời lượng theo khoảng cách và mức thay đổi, thay vì dùng một duration duy nhất. Nguồn này là [Material Design đời đầu — Duration & easing](https://m1.material.io/motion/duration-easing.html), dùng để giải thích nguyên lý, không phải bảng token hiện hành của dự án.

## 3. Nền tảng motion hiện có trong code

Nguồn chính là [gym_motion.dart](../plato_gymapp/lib/core/designsystem/components/gym_motion.dart). Khi code thay đổi, cần đối chiếu lại các bảng sau; tài liệu không thay thế giá trị runtime trong source.

### 3.1. Duration và curve đang khai báo

| Token | Giá trị hiện có | Vai trò nên ưu tiên khi áp dụng |
|---|---|---|
| `GymMotion.quick` | 160 ms | Phản hồi nhỏ, đổi trạng thái control |
| `GymMotion.content` | 220 ms | Thay nội dung hoặc trạng thái cùng vùng |
| `GymMotion.screen` | 320 ms | Entrance hoặc transition có quy mô màn hình |
| `GymMotion.emphasized` | 600 ms | Nhấn mạnh có chủ đích, không dùng cho mọi nút |
| `GymMotion.visualization` | 800 ms | Biểu diễn giá trị/tiến độ khi phù hợp |
| `GymMotion.sequence` | 720 ms | Timeline mặc định của một scope entrance |
| `GymMotion.sequenceStartDelay` | 80 ms | Delay mặc định trước khi scope bắt đầu |
| `GymMotion.stagger(index)` | Bước 40 ms; index được chặn trong 0–4 | Delay fallback tối đa 160 ms, tránh cascade kéo dài theo danh sách |

| Curve | Khai báo hiện có | Hướng dùng |
|---|---|---|
| `enterCurve` | `Curves.easeOutCubic` | Vào trạng thái nhìn thấy, chậm dần tới điểm đích |
| `exitCurve` | `Curves.easeInCubic` | Rời trạng thái nhìn thấy |
| `stateCurve` | `Curves.easeInOutCubic` | Chuyển đổi trạng thái trong cùng khu vực |

Cột vai trò là hướng dẫn sử dụng theo ý nghĩa; không khẳng định tất cả caller hiện tuân thủ. Duration của `GymPageTransitionsBuilder` do route/controller bên ngoài chi phối; chỉ dùng builder này không có nghĩa mọi route tự chạy đúng 320 ms.

### 3.2. Component và giới hạn cần hiểu đúng

| Thành phần hiện có | Khả năng trong code | Cách dùng để giữ nhất quán |
|---|---|---|
| `GymEntrance` | Entrance một lần trong vòng đời State; không phát lại chỉ vì rebuild | Dùng cho nhóm nội dung đơn giản; remount sang State mới cần xem lại chính sách replay |
| `GymMotionScope` + `GymMotionItem` | Một timeline chung cho các stage; có `active`, `startDelay`, `playOnceKey` | Dùng cho thứ tự xuất hiện theo phân cấp, thay vì nhiều timer độc lập |
| `MainTabMotionScope` | Chỉ kích hoạt scope khi đúng tab và thao tác trượt tab đã ổn định | Dùng cho nội dung trong tab chính; không chạy entrance trong lúc cả màn hình đang trượt |
| `GymMotionValue` + `GymStableValueBuilder` | Giữ giá trị đã vẽ và nội suy tới giá trị mới; có thể đợi entrance | Giữ `GymMotionValue` ở State sở hữu, không tạo lại trong mỗi lần build |
| `GymAnimatedChartValues` | Nội suy mẫu số theo định danh từ giá trị đang vẽ; giữ nguyên khi dữ liệu không đổi | Bài tập/lịch sử dùng timestamp; Rank dùng timestamp + Rank để không gộp mốc trùng thời gian; metric/kỳ/đơn vị khác dùng key khác |
| `GymContentSwitcher` | Fade giữa các trạng thái có key; bỏ transition khi reduce motion | Key biểu đạt trạng thái có ý nghĩa, không gắn timestamp thay đổi liên tục |
| `GymPageTransitionsBuilder` | Fade + dịch ngang nhẹ, theo hướng đọc; bỏ hiệu ứng khi reduce motion hoặc route đầu | Dùng cùng theme/route hiện có; không chồng thêm full-screen entrance tương tự |
| `GymShimmer` | Trả nội dung tĩnh khi reduce motion hoặc ticker không hoạt động | Loading có cấu trúc ổn định, không tạo hiệu ứng chạy nền ở tab ẩn |

Chi tiết về timeline: trong scope, `stage` được chặn từ 0 đến 5, tức sáu giá trị 0–5; đây không phải cơ chế `stagger(index)` fallback ở bảng trên. Không tăng stage cho mọi dòng của một danh sách dài.

Các effect hiện có là `fadeUp`, `fadeDown`, `fadeScale`, `slideFromEnd`, `fadeOnly`. Helper hiện dùng độ dịch mặc định lần lượt +12 theo trục Y, −8 theo Y, ±16 theo X cho `slideFromEnd`; `fadeScale` đi từ 0,97 tới 1. Đây là transform khi vẽ, không phải yêu cầu tăng khoảng cách layout. Hằng `entranceOffset = 10` được khai báo riêng; không suy ra mọi effect đang dùng offset 10.

`playOnceKey` được lưu trong bộ nhớ tiến trình, không phải trạng thái bền vững qua lần mở ứng dụng mới. Khi dùng key, xác định rõ chủ sở hữu và ý nghĩa replay; không dùng key thay đổi ngẫu nhiên hoặc tạo theo từng lần build.

### 3.3. Những gì không nên giả định đã có

- `GymMotion.enterCurve` là easing cubic, không phải mô phỏng spring vật lý trong video.
- `GymStableValueBuilder` nội suy một giá trị số, không tự tạo hiệu ứng cuộn riêng từng chữ số.
- [GymAnimatedProgressBar](../plato_gymapp/lib/core/designsystem/components/gym_animated_progress_bar.dart) có nhánh dùng `motionValue` và nhánh không dùng; thanh thường có duration mặc định 600 ms. Không khẳng định mọi progress bar đều 800 ms hoặc tự nhớ qua mọi remount.
- Có token chung chưa chứng minh toàn bộ app dùng thống nhất. Các duration riêng trong caller cần đánh giá theo vai trò trước khi quyết định thay thế.

## 4. Chuyển sáu ví dụ thành hướng dẫn cho Plato

### 4.1. Nút nhấn: phản hồi ngay, không trì hoãn xử lý

Video dùng scale 0,95 rồi spring về kích thước gốc. Với Plato, trước hết giữ phản hồi press sẵn có của widget và trạng thái enabled/disabled/loading rõ ràng. Nếu chọn thêm scale, dùng cùng cách cho cùng loại nút và kiểm tra vùng bấm không bị thu nhỏ hoặc dịch khỏi tay.

Không chờ animation kết thúc mới gọi hành động. Gesture bị hủy phải trở về trạng thái bình thường; nút disabled không biểu hiện như đã chấp nhận thao tác. Việc chặn yêu cầu lặp phải do logic điều khiển, không dựa vào độ dài animation.

Ứng dụng minh họa: hoàn tất hiệp ở UC15, nhận thưởng ở UC25. Phân biệt nút hoàn tất hiệp với kết thúc buổi tập; phản hồi press không đồng nghĩa việc lưu hoặc cấp thưởng đã thành công.

### 4.2. Kéo làm mới: giữ quan hệ với tay kéo

Video minh họa lực cản bằng tỷ lệ 35%. Plato nên ưu tiên physics và refresh control đang dùng trên nền tảng; không tự áp tỷ lệ này hoặc bọc thêm transform khiến danh sách và indicator di chuyển lệch nhau.

Phân biệt kéo chưa đủ ngưỡng, đang làm mới, trả về nghỉ và kết quả thực tế. Motion chỉ trình bày các trạng thái mà code biết; không tự đặt timeout, retry, thay cache hoặc thêm request để phục vụ hoạt cảnh.

Điểm áp dụng: luồng kéo làm mới hiện có ở UC25/UC26. Không bổ sung pull-to-refresh vào mọi màn hình chỉ để đồng bộ hình thức.

### 4.3. Giá trị thay đổi: liên tục về hình ảnh, chính xác về dữ liệu

Video cuộn từng chữ số và lệch nhịp 100 ms. Với XP, RP hoặc tiến độ, Plato có thể dùng `GymStableValueBuilder` để đi từ giá trị đang vẽ tới kết quả mới; hiệu ứng cuộn từng chữ số là một phương án bổ sung, chưa có sẵn trong helper này.

- Giá trị đích lấy từ state đã được xác nhận; không tính lại nghiệp vụ trong animation builder.
- Khi đích đổi giữa chừng, tiếp tục từ giá trị đang hiển thị, không nhảy về 0.
- Giữ định dạng, số thập phân và đơn vị đúng cấu hình. Giá trị progress có giới hạn không được overshoot để biểu thị vượt 100% khi dữ liệu không cho phép.
- Semantics đọc giá trị có ý nghĩa, tránh thông báo mọi frame trung gian. Label có thể hiển thị giá trị thật trong lúc phần trang trí chuyển động.
- Đồng hồ nghỉ và thời lượng buổi tập bám thời gian thực; không nội suy chậm 800 ms cho từng giây hoặc phát spring cho từng tick.

Điểm áp dụng: số liệu UC16/UC19, nhiệm vụ và phần thưởng UC25, hành trình Rank UC27. Các thay đổi số liệu có thể tăng hoặc giảm; animation không nên luôn tạo cảm giác nhận thêm thưởng.

### 4.4. Đổi thứ tự: nâng phần tử, nhường chỗ, đặt xuống

Video làm hàng đang kéo lớn hơn và cho hàng khác trượt nhường chỗ. Với thao tác đổi thứ tự bài trong UC12/UC15, giữ danh tính phần tử bằng ID/key ổn định, thể hiện vị trí thả và giữ các hàng còn lại dễ theo dõi.

Scale 1,05 và 200 ms là tham khảo từ video. Không bắt buộc mọi hàng phải phóng to 5%, nhất là khi bị clip hoặc che các control khác. Chuyển động khi đang kéo cần bám gesture, không chạy tween đuổi theo ngón tay với độ trễ cố định.

Giữ quy tắc lưu, hủy và cập nhật Routine đang có. Nếu cần thêm cách đổi thứ tự cho người không sử dụng kéo thả, đó là đề xuất cần thiết kế/triển khai riêng; tài liệu này không xác nhận tính năng ấy đã tồn tại.

### 4.5. Mở rộng card: bảo toàn ngữ cảnh

Video dùng ease-out 350 ms. Plato nên ưu tiên token theo vai trò, chẳng hạn `GymMotion.content` cho thay đổi cục bộ hoặc `GymMotion.screen` cho chuyển quy mô lớn hơn; không thêm duration 350 ms rải rác chỉ để giống video.

Tiêu đề/đối tượng đang chọn cần giữ được liên hệ giữa hai trạng thái. Nội dung không nên bị cắt, tràn hoặc đẩy mất focus khi đổi chiều cao. Nếu chỉ là mở/đóng tại chỗ, không tạo thêm hoạt cảnh chuyển route; nếu là route mới, giữ hợp đồng navigation hiện có.

Điểm tham khảo: tổng quan → chi tiết UC19, thẻ lịch sử UC17 hoặc vùng thông tin mở rộng đang có. Đây là các vị trí để đánh giá, không phải yêu cầu biến mọi thẻ thành card mở rộng.

### 4.6. Thành công: chỉ xác nhận đúng kết quả

Video vẽ vòng tròn rồi dấu tích trong 470 ms. Plato có thể giữ thứ tự phản hồi rõ ràng mà sử dụng token/cách trình bày hiện có. Không cần tạo dấu tích 470 ms mới cho mỗi màn hình.

Điểm áp dụng: chuỗi kết thúc buổi tập, phần thưởng và tổng kết UC15/UC16/UC25. Chỉ biểu đạt thành công khi trạng thái nghiệp vụ tương ứng cho phép; thành công cục bộ và đã đồng bộ cloud không được ngầm đồng nhất.

Hiệu ứng chúc mừng không được kích hoạt cấp thưởng hoặc ghi dữ liệu. Không phát lại thưởng khi rebuild hoặc quay lại màn hình. Các bước tiếp tục/bỏ qua, nếu có, giữ nguyên hành vi hiện tại; không tự thêm cơ chế bỏ qua hoặc rút ngắn quy trình nghiệp vụ.

## 5. Phối hợp entrance, nội dung và số liệu

Một màn hình nên có một thứ tự ưu tiên rõ. Theo hướng dẫn trong `GymMotion`, ưu tiên một hoặc hai nhóm nội dung chính để nhấn mạnh; không hiểu thành giới hạn cứng về số widget hoặc stage.

```text
Người dùng chọn tab / mở màn hình
    → chuyển động điều hướng ổn định
    → entrance của các nhóm nội dung theo phân cấp
    → biểu diễn số liệu hoặc điểm nhấn, khi phù hợp

Dữ liệu đến sau
    → cập nhật đúng vùng thay đổi
    → giữ vị trí cuộn, focus và các giá trị đã vẽ
```

Đây là thứ tự đề xuất, không yêu cầu delay việc tải dữ liệu hoặc bắt người dùng chờ hết mọi hiệu ứng mới thao tác. `waitForEntrance` hỗ trợ trì hoãn phần biểu diễn giá trị khi cần; không nên bật cho mọi cập nhật nhỏ. Sự kiện người dùng đang nhập hoặc thay đổi một control có thể cần phản hồi ngay trong lúc entrance còn chạy.

| Sự kiện | Hướng xử lý đề xuất |
|---|---|
| Màn hình xuất hiện lần đầu | Scope chung, ít điểm nhấn, nhóm theo ý nghĩa |
| Cubit/timer làm rebuild nhưng dữ liệu không đổi | Giữ trạng thái đã vẽ, không replay entrance |
| Dữ liệu mới về | Cập nhật vùng và giá trị tương ứng; không cho toàn màn hình xuất hiện lại |
| Quay lại tab đã xem | Giữ ngữ cảnh và chính sách replay theo owner/key |
| Widget tạm bị tháo khi loading | Giữ motion owner nếu cần nối tiếp; không mặc định reset về 0 |
| Loading → empty/error/content | `GymContentSwitcher` với state key phù hợp; giữ thông điệp dễ đọc |
| Người dùng kéo/scroll | Bám tương tác và physics hiện hành; không thêm delay trang trí |
| Thoát màn hình | Dọn timer/controller/listener thuộc màn hình; không để callback tác động vào State đã dispose |

## 6. Giảm chuyển động và khả năng tiếp cận

`GymMotion.reduceMotion(context)` hiện kiểm tra `MediaQuery.disableAnimations` cùng `PlatformDispatcher.instance.accessibilityFeatures.disableAnimations` và `reduceMotion`. Caller tự viết animation cần sử dụng chính sách chung thay vì chỉ kiểm tra một cờ riêng.

Hướng dẫn áp dụng: khi người dùng yêu cầu giảm chuyển động, đưa entrance và giá trị trang trí tới trạng thái cuối, thay shimmer bằng skeleton tĩnh, giữ icon/nhãn thành công hoặc lỗi ở dạng đọc được. Không bỏ tác vụ, dữ liệu, control hay cập nhật thời gian thực. Không mặc định vô hiệu hóa cuộn hoặc làm nội dung nhảy tới đầu/cuối.

Flutter phân biệt cờ nền tảng, cách controller phản ứng và custom widget tự đọc `MediaQuery`; override `MediaQuery` trong test không tự chứng minh mọi animation của framework bị tắt. Xem [MediaQueryData.disableAnimations](https://api.flutter.dev/flutter/widgets/MediaQueryData/disableAnimations.html) và [AnimationBehavior](https://api.flutter.dev/flutter/animation/AnimationBehavior.html). Phải kiểm tra cả cài đặt hệ điều hành trên thiết bị.

Với web, [WCAG 2.2 SC 2.3.3 — Animation from Interactions](https://www.w3.org/WAI/WCAG22/Understanding/animation-from-interactions) ở mức AAA yêu cầu cho phép tắt motion do tương tác kích hoạt, trừ khi thiết yếu. Đây là tham chiếu accessibility; tài liệu không tuyên bố Plato đã đạt WCAG.

## 7. Hiệu năng và tính đúng khi gián đoạn

Nhịp mượt cần được đo trên thiết bị. Ưu tiên animate vùng nhỏ, giữ child ổn định và tránh build lại cả danh sách cho mỗi frame. Transform/opacity không tự bảo đảm rẻ; clipping, shadow, blur, layer và diện tích cần vẽ vẫn phải kiểm tra.

Theo [Flutter — Performance profiling](https://docs.flutter.dev/perf/ui-performance), đánh giá UI bằng profile mode trên thiết bị thật thay vì suy từ debug/emulator. Ngân sách tham khảo là khoảng 16,7 ms/frame ở 60 Hz và 8,3 ms/frame ở 120 Hz; theo dõi cả UI thread, raster và các frame bị chậm trong DevTools.

Các tình huống bắt buộc cân nhắc khi có triển khai:

- Đổi tab liên tiếp, quay lại khi entrance chưa hoàn tất, mở/đóng sheet nhanh.
- Đổi giá trị đích trong lúc số/progress đang chạy; cả tăng lẫn giảm.
- Nội dung remount sau loading, dữ liệu trả về khi màn hình đã rời đi.
- Bàn phím mở, font lớn, safe area, RTL và màn hình kích thước khác nhau.
- Gesture bị hủy hoặc hệ điều hành đưa app ra nền.
- Reduce motion bật trước khi mở màn hình và thay đổi trong lúc màn hình đang tồn tại.

Một duration dài hơn không sửa được frame bị giật. Không dùng animation làm bộ đếm quyết định thời điểm lưu, retry, timeout hoặc cấp thưởng. Những hành vi đó thuộc state/logic nghiệp vụ và cần kiểm chứng riêng.

## 8. Checklist review và kiểm chứng

### Thiết kế và implementation

- [ ] Xác định loại motion và mục đích trước khi chọn effect.
- [ ] Tái sử dụng token/component hiện có; ghi lý do khi cần ngoại lệ.
- [ ] Không chồng route transition, toàn màn hình entrance và hoạt cảnh số liệu cùng tranh sự chú ý.
- [ ] Cùng loại nút có phản hồi nhất quán; gesture hủy đưa về trạng thái đúng.
- [ ] Scope, key và chủ sở hữu giá trị có vòng đời rõ; rebuild không làm phát lại.
- [ ] Danh sách dài không tạo cascade theo toàn bộ số dòng.
- [ ] Giá trị/đơn vị/semantics phản ánh dữ liệu thật; progress không overshoot ngoài miền hợp lệ.
- [ ] Loading/empty/error/success vẫn đọc và thao tác được khi tắt motion.
- [ ] Timer/controller/listener được dọn theo lifecycle; không lưu nghiệp vụ trong callback animation.
- [ ] Không tự đổi request, cache, điều kiện lưu, nhận thưởng hoặc navigation để phục vụ hiệu ứng.

### Kiểm tra khi có thay đổi code

Các test trong [gym_motion_test.dart](../plato_gymapp/test/core/designsystem/gym_motion_test.dart) hiện thể hiện những ý định: entrance không replay khi rebuild; chờ activation/ticker; reduced motion về trạng thái cuối; thứ tự stage; nối tiếp sau remount; giá trị mới bắt đầu từ frame hiện tại; tab đợi trượt ổn định; thứ tự xuất hiện podium. Đây là ghi nhận nội dung test đã đọc, không phải kết quả chạy test ở lần viết tài liệu này.

Khi sửa motion shared, chạy test gần nhất và toàn bộ suite theo `AGENTS.md`. Test thêm tình huống lỗi/gián đoạn thực sự liên quan đến thay đổi; không chỉ assert các hằng duration. Với loop animation, tránh dựa hoàn toàn vào `pumpAndSettle`; pump theo các mốc xác định để quan sát trạng thái trung gian.

Nghiệm thu thủ công bằng cùng một tác vụ trên máy thật: lần mở đầu, quay lại, dữ liệu cập nhật, gesture nhanh và reduced motion. Tách ba kết luận: đúng trạng thái, dễ hiểu khi thao tác và đủ mượt khi đo hiệu năng. Chỉ nhìn bản quay chậm chưa đủ để xác nhận cả ba.

## 9. Use Case, phạm vi và cách duy trì

| Use Case | Liên quan tới motion | Trạng thái ở lần tổng hợp |
|---|---|---|
| [UC12](usecases/UC12.md) | Đổi thứ tự bài và trình bày Routine | `reviewed-no-change` |
| [UC15](usecases/UC15.md) | Hoàn tất hiệp, timer, kết thúc buổi tập | `reviewed-no-change` |
| [UC16](usecases/UC16.md) | Tổng kết và số liệu sau buổi tập | `reviewed-no-change` |
| [UC17](usecases/UC17.md) | Giữ ngữ cảnh khi duyệt lịch sử | `reviewed-no-change` |
| [UC19](usecases/UC19.md) | Tổng quan, biểu đồ và giá trị thống kê | `reviewed-no-change` |
| [UC25](usecases/UC25.md) | Nhiệm vụ, phản hồi nhận thưởng | `reviewed-no-change` |
| [UC26](usecases/UC26.md) | Refresh bảng xếp hạng, podium | `reviewed-no-change` |
| [UC27](usecases/UC27.md) | Tiến độ Rank/RP | `reviewed-no-change` |

Phân loại lần thay đổi này: **A — tài liệu kỹ thuật không đổi nghiệp vụ**. Chỉ thêm file Markdown này; không triển khai hiệu ứng, thay test, sửa localization, mapping UC hoặc DOCX generated. Các thay đổi có sẵn trong worktree là ngoài phạm vi.

Khi áp dụng, tuân theo [AGENTS.md](../AGENTS.md). Nếu thay hành vi, cập nhật UC theo quy trình; nếu thêm/sửa nhãn, dùng Google Sheet và [quy trình i18n](../plato_gymapp/lib/i18n/README.md). Không tạo setting animation mới hoặc dependency spring chỉ vì video có minh họa spring; cần xác định nhu cầu trước.

## 10. Nguồn để đọc tiếp

Tra cứu ngày 2026-11-29. Nguồn video là file người dùng cung cấp; các hướng áp dụng cho Plato là tổng hợp thiết kế, không phải kết luận của tác giả video về ứng dụng này.

| Nguồn | Mục đích và giới hạn |
|---|---|
| Video MP4 nêu ở mục 1 | Sáu ví dụ, chữ và thông số quan sát được; chưa có bản phiên âm |
| [GymMotion](../plato_gymapp/lib/core/designsystem/components/gym_motion.dart), [MainScaffold](../plato_gymapp/lib/core/navigation/main_scaffold.dart), [AppTheme](../plato_gymapp/lib/core/designsystem/theme/app_theme.dart) | Source of truth về helper, token và tích hợp hiện có |
| [Flutter — Introduction to animations](https://docs.flutter.dev/ui/animations) | Phân biệt implicit, explicit, tween, physics và các pattern; không bắt buộc thêm abstraction |
| [Material Design — Duration & easing](https://m1.material.io/motion/duration-easing.html) | Nguyên lý nhịp và easing từ tài liệu đời đầu; không coi các con số ở đây là token Plato hoặc chuẩn Material mới nhất |
| [Material Design 3 — Motion](https://m3.material.io/styles/motion) | Tham khảo hệ motion mới; trang yêu cầu JavaScript, chỉ xác nhận được thông tin giới thiệu qua kết quả tìm kiếm, không dùng để khẳng định toàn bộ thông số |
| [Flutter — MediaQueryData.disableAnimations](https://api.flutter.dev/flutter/widgets/MediaQueryData/disableAnimations.html), [AnimationBehavior](https://api.flutter.dev/flutter/animation/AnimationBehavior.html) | Hành vi framework và cờ giảm chuyển động; đối chiếu SDK dự án khi triển khai |
| [W3C — Understanding SC 2.3.3](https://www.w3.org/WAI/WCAG22/Understanding/animation-from-interactions) | Tham chiếu web accessibility cho motion do tương tác |
| [Flutter — Performance profiling](https://docs.flutter.dev/perf/ui-performance) | Đo frame, UI/raster và hiệu năng trên thiết bị thật |

Đọc nhanh khi thực hiện một màn hình: mục 3 → mục 4 tương ứng → mục 5–8. Nếu token, helper hoặc hợp đồng lifecycle thay đổi, cập nhật phần mô tả code và test tham chiếu trong tài liệu này cùng lần thay đổi đó.
