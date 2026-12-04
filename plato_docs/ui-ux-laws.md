# UI/UX cho Plato: Jakob, Hick–Hyman, Fitts và Miller

Ngày tổng hợp: 2026-11-29. Phạm vi: ứng dụng Flutter trong `plato_gymapp/`.

Tài liệu dành cho người thiết kế, lập trình viên và AI agent khi thiết kế hoặc review giao diện Plato. Bốn ảnh người dùng cung cấp là điểm khởi đầu; phần lý thuyết bên dưới được đối chiếu với nghiên cứu và tài liệu chính thức, không thay cho việc đã xem toàn bộ hai video gốc.

**Cách dùng:** xác định tác vụ và UC → chọn nguyên lý liên quan → đề xuất thay đổi nhỏ → kiểm tra khả năng tiếp cận → đo bằng tác vụ thực tế. Các khuyến nghị riêng cho Plato là suy luận thiết kế để thử nghiệm, chưa phải kết quả usability test hay quyết định thay đổi nghiệp vụ.

## 1. Bản đồ tra cứu nhanh

| Nguyên lý | Câu hỏi khi review | Hướng áp dụng cho Plato | Hiểu sai cần tránh |
|---|---|---|---|
| Jakob | Người mới có nhận ra cách thao tác không? | Điều hướng, tìm kiếm, quay lại, lựa chọn và phản hồi nhất quán | Sao chép nguyên giao diện ứng dụng khác |
| Hick–Hyman | Người dùng đang phải phân biệt bao nhiêu lựa chọn cạnh tranh? | Làm rõ hành động chính, nhóm bộ lọc theo ý nghĩa | Càng ít lựa chọn hoặc càng nhiều bước càng tốt |
| Fitts | Vùng bấm có dễ chạm chính xác trong ngữ cảnh sử dụng không? | Vùng bấm hiệp tập, thêm món, nút xác nhận đủ lớn và ổn định | Phóng to icon là đủ; mọi nút phải nằm ở đáy |
| Miller | Người dùng phải tự nhớ thông tin nào để tiếp tục? | Nhóm thông tin theo bài/hiệp, bữa ăn, loại thống kê; giữ ngữ cảnh tại chỗ | Mỗi màn hình hoặc menu phải có đúng 7 ± 2 mục |

Jakob là nguyên tắc kinh nghiệm về kỳ vọng của người dùng. Hick–Hyman và Fitts là mô hình định lượng trong những điều kiện thực nghiệm cụ thể. “Miller's Law” trong thiết kế UX là cách gọi phổ biến liên hệ tới nghiên cứu trí nhớ; không phải chuẩn quy định số component trên màn hình. Nguồn tương ứng được liên kết trong từng phần.

## 2. Jakob's Law — tận dụng kỳ vọng quen thuộc

### Cơ sở và giới hạn

Jakob Nielsen nêu rằng kinh nghiệm từ các website khác định hình kỳ vọng khi người dùng đến website của mình. Từ đó, cách tổ chức và tương tác quen thuộc có thể giúp họ hiểu sản phẩm nhanh hơn. Đây là heuristic, không có phương trình dự đoán thời gian thao tác. Xem [Jakob Nielsen — End of Web Design](https://www.nngroup.com/articles/end-of-web-design/).

Áp dụng cho ứng dụng di động là suy luận từ nguyên tắc này: dùng quy ước phù hợp nền tảng và nhóm người sử dụng Plato. Sự quen thuộc cần được xác nhận qua thử nghiệm; người mới tập và người dùng ứng dụng ghi tập lâu năm có thể hiểu cùng một icon khác nhau.

### Khuyến nghị cho Plato

- Giữ ý nghĩa và thứ tự các đích điều hướng chính ổn định. Code hiện có các khu vực Workout, Dinh dưỡng, Thành tích và Cá nhân; không suy ra rằng phải đổi số tab để tuân theo một “law”.
- Dùng icon quen thuộc cho tìm kiếm, quay lại, thêm và chỉnh sửa; kèm nhãn rõ khi hành động có thể bị hiểu theo nhiều nghĩa. Icon dấu cộng cần ngữ cảnh: thêm bài, thêm hiệp hay thêm món.
- Tái sử dụng component có sẵn như `GymTopBar`, `GymSearchBar`, `GymDialog` và theme trước khi tạo biến thể mới. Tái sử dụng không thay thế kiểm tra accessibility của chính component đó.
- Một trạng thái lựa chọn nên được biểu đạt nhất quán qua viền, dấu chọn và nhãn; không chỉ đổi màu. Các thành phần mang tính trò chơi vẫn cần phân biệt được xem tiến độ với nhận thưởng.
- Giữ sự khác biệt giữa các cấp thao tác: đổi tab chính, mở màn hình chi tiết và đóng hộp thoại không nên có biểu hiện khó phân biệt.

**Ví dụ UC09:** giữ mô hình tìm kiếm + lọc nhóm cơ/dụng cụ + danh sách bài + chi tiết bài. Một biểu tượng cơ thể có thể bổ sung cách khám phá, nhưng việc thay toàn bộ tìm kiếm bằng gesture mới cần bằng chứng người dùng tìm bài tốt hơn.

**Ví dụ UC15:** trình bày thao tác hoàn tất hiệp và kết thúc buổi tập bằng hai hành động phân biệt được. Cùng màu nổi bật không nên khiến người dùng hiểu hai nút có cùng phạm vi tác động.

**Đối chiếu:** yêu cầu người mới tìm một bài và mở chi tiết mà không được hướng dẫn vị trí nút; quan sát lần bấm đầu, thao tác quay lại và cách họ diễn giải icon.

## 3. Hick–Hyman Law — giảm sự bất định khi lựa chọn

### Cơ sở và giới hạn

Nghiên cứu Hick xét thời gian phản ứng lựa chọn. Một dạng mô hình HCI là:

```text
T = a + b × log₂(n)
```

`T` là thời gian phản ứng; `n` là số lựa chọn; `a`, `b` cần đo thực nghiệm. Công thức này theo [MacKenzie (2003), mục 2.1.1](https://www.yorku.ca/mack/mackenzie_chapter.html), không cung cấp hệ số sẵn cho Plato. Truy vết công trình nền tảng: [Hick (1952) — On the Rate of Gain of Information](https://journals.sagepub.com/doi/pdf/10.1080/17470215208416600).

Hyman nghiên cứu thêm vai trò của lượng thông tin và xác suất kích thích; vì vậy nguyên lý thường được gọi là Hick–Hyman. Xem thư mục [Hyman (1953) — Stimulus Information as a Determinant of Reaction Time](https://doi.org/10.1037/h0056940). Liên kết DOI này dùng để truy vết bài gốc; toàn văn chưa truy cập được trong lần tổng hợp này.

Đây không phải công thức cho toàn bộ thời gian tìm kiếm, đọc, cân nhắc và hoàn tất một tác vụ UI. Nhãn dễ hiểu, kinh nghiệm và mục tiêu của người dùng vẫn cần được kiểm tra riêng. Không dùng công thức để tuyên bố giảm một tỷ lệ phần trăm thời gian khi chưa đo.

### Khuyến nghị cho Plato

- Làm rõ hành động chính ở từng thời điểm, chẳng hạn xác nhận danh sách bài đã chọn; các thao tác phụ vẫn phải tìm thấy được.
- Với UC09, giữ nhóm cơ và dụng cụ thành các nhóm lọc có tên; hiển thị điều kiện đang áp dụng và cách bỏ lọc. Không giấu mọi tùy chọn vào menu chỉ để màn hình trông ít mục hơn.
- Tận dụng nhóm Gần đây đã có, nhưng không tự đổi ý nghĩa thành “mới dùng gần nhất”: UC09 hiện mô tả nhóm này dựa trên từng sử dụng và số lần dùng.
- Với UC01, tổ chức câu hỏi theo chủ đề và cho biết tiến độ. Giữ khả năng quay lại chỉnh câu trả lời; không tự bỏ trường, đổi mặc định hoặc bỏ bước chấp thuận vì muốn rút ngắn onboarding.
- Với UC25, ưu tiên thị giác cho nhiệm vụ đủ điều kiện nhận trong ngữ cảnh tab Thành tích, đồng thời giữ khả năng xem toàn bộ nhiệm vụ. Đây là đề xuất về trình bày, không đổi điều kiện hoặc cách nhận thưởng.

**Ví dụ thiết kế:** thay một hàng chip trộn lẫn nhóm cơ và dụng cụ bằng hai nhóm có tiêu đề. Giá trị cải thiện cần quan sát là người dùng hiểu tổ hợp lọc và tìm đúng bài, không chỉ số chip nhìn thấy ít hơn.

**Không áp dụng máy móc:** chia một bộ lọc thành nhiều màn hình có thể tăng số lần mở/đóng và làm mất ngữ cảnh. Với người biết chính xác tên bài, tìm kiếm trực tiếp có thể thuận tiện hơn duyệt nhiều cấp.

**Đối chiếu:** giao cùng một tác vụ tìm bài theo nhóm cơ và dụng cụ; đo tổng thời gian, tỷ lệ chọn đúng và số lần đổi/bỏ lọc. So sánh cả người mới lẫn người dùng quen.

## 4. Fitts's Law — làm vùng tương tác dễ tiếp cận và chính xác

### Cơ sở và giới hạn

Fitts nghiên cứu quan hệ giữa thời gian chuyển động tới mục tiêu, khoảng cách và độ rộng mục tiêu. Dạng Shannon thường dùng trong HCI là:

```text
MT = a + b × log₂(D / W + 1)
```

`MT`: thời gian chuyển động; `D`: khoảng cách; `W`: độ rộng theo hướng tiếp cận. `D`, `W` cùng đơn vị; `a`, `b` cần đo thực nghiệm. Trong cùng điều kiện, mục tiêu xa/hẹp hơn thường khó tiếp cận hơn. Dạng Shannon xuất hiện sau nghiên cứu năm 1954. Xem [MacKenzie (2003), mục 3.1](https://www.yorku.ca/mack/mackenzie_chapter.html).

Truy vết nghiên cứu ban đầu: [Fitts (1954) — The Information Capacity of the Human Motor System in Controlling the Amplitude of Movement](https://pubmed.ncbi.nlm.nih.gov/13174710/). Các vùng “dễ với bằng ngón cái” trong ảnh là cân nhắc ergonomic bổ sung, không tự được suy ra từ công thức. Tay cầm, kích thước máy và tư thế đều cần thử trên thiết bị.

### Kích thước vùng bấm: tách chuẩn khỏi đề xuất

| Nội dung | Mốc tham khảo | Cách hiểu khi dùng cho Plato |
|---|---|---|
| Flutter Accessibility Guideline API | Android 48 × 48; iOS 44 × 44 | Các guideline test vùng tương tác trong hệ tọa độ logical pixel của Flutter; không phải số pixel vật lý trong ảnh chụp |
| WCAG 2.2, SC 2.5.8, mức AA | 24 × 24 CSS px, có ngoại lệ | Chuẩn web về target size tối thiểu; không dùng làm mục tiêu mặc định cho nút cảm ứng trong app |
| Đề xuất thống nhất cho Plato | Ưu tiên vùng bấm ít nhất 48 × 48 logical px | Điểm xuất phát thiết kế cho control cảm ứng; cần đo vùng nhận chạm thực tế và kiểm tra layout |

Nguồn kích thước và API: [Flutter — Accessibility testing](https://docs.flutter.dev/ui/accessibility/accessibility-testing). Nguồn web: [W3C — Understanding SC 2.5.8](https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum.html). W3C có ngoại lệ về khoảng cách, chức năng tương đương, nội dung inline, control do user agent quyết định và trường hợp thiết yếu; đáp ứng riêng tiêu chí này chưa chứng minh toàn bộ UI đạt WCAG.

### Khuyến nghị cho Plato

- Đo **vùng bấm**, không chỉ kích thước icon. Có thể giữ icon nhỏ trong vùng tương tác lớn hơn; vùng mở rộng không được chồng lên control cạnh bên.
- Ưu tiên kiểm tra các control lặp lại khi tập: hoàn tất hiệp, thêm hiệp và điều khiển nghỉ. Người dùng đang cầm thiết bị trong phòng tập là giả định sử dụng cần kiểm tra, chưa phải dữ liệu nghiên cứu của Plato.
- Cân nhắc vị trí dễ chạm cho hành động thường dùng; vẫn giữ nút quay lại theo quy ước nền tảng. Không đưa tất cả thao tác xuống đáy hoặc xếp quá nhiều nút nổi cạnh nhau.
- Tách rõ thao tác hoàn tất và hủy/xóa; giữ xác nhận theo UC và cài đặt hiện có. Không bỏ xác nhận hay thêm Undo chỉ vì muốn nhanh hơn, vì các thay đổi đó có thể đổi hành vi nghiệp vụ.
- Kiểm tra `SafeArea`, bàn phím, thanh điều hướng và thanh buổi tập thu nhỏ để không che control. Vùng bấm không nên đổi vị trí trong lúc người dùng đang đưa tay chạm.
- Với UC20, kiểm tra riêng nút thêm món và control khẩu phần; tránh để vùng giảm khẩu phần vô tình chạm vào thao tác xóa.

**Điểm tham chiếu trong code:** `_FloatingPillNavItem` hiện có container 64 × 48 và `HitTestBehavior.opaque`. Đây là ví dụ phân biệt icon với vùng bấm, chưa phải bằng chứng toàn bộ navigation đã đạt accessibility.

**Đối chiếu:** đo vùng nhận chạm sau layout; thử với bàn phím mở/đóng, máy nhỏ/lớn, tay trái/phải và TalkBack/VoiceOver. Theo dõi số lần chạm hụt hoặc kích hoạt nhầm trên cùng tác vụ.

## 5. Miller's Law — nhóm thông tin có ý nghĩa, giảm việc phải nhớ

### Cơ sở và giới hạn

Miller (1956) phân biệt giới hạn phán đoán tuyệt đối với trí nhớ tức thời và thảo luận việc tổ chức thông tin thành các đơn vị quen thuộc, gọi là “chunk”. Một nhóm chỉ hữu ích khi người dùng hiểu mối liên hệ giữa các thành phần. Xem [Miller — The Magical Number Seven, Plus or Minus Two](https://cse.buffalo.edu/~rapaport/575/F01/miller56.html).

Không chuyển con số 7 ± 2 thành giới hạn số tab, trường nhập, card hoặc dòng danh sách. Nghiên cứu trí nhớ về sau cũng cho thấy kết quả phụ thuộc điều kiện, cách nhóm và cách đo; không thay bằng một con số cứng khác cho mọi UI. Xem [Cowan (2001) — The Magical Number 4 in Short-Term Memory](https://pubmed.ncbi.nlm.nih.gov/11515286/?dopt=Abstract).

Một nguyên tắc UX bổ trợ là để người dùng nhận biết thông tin có sẵn thay vì phải tự nhớ giữa các màn hình. Xem [Nielsen — 10 Usability Heuristics, mục 6](https://www.nngroup.com/articles/ten-usability-heuristics/). Đây là heuristic liên quan, không đồng nhất với kết quả thực nghiệm của Miller.

### Khuyến nghị cho Plato

- Với UC15, nhóm dữ liệu theo bài tập → hiệp → số liệu. Đặt đơn vị cạnh trường tương ứng; người dùng cần phân biệt mục tiêu/kết quả gần nhất với số liệu vừa ghi.
- Với UC20, tận dụng bốn nhóm bữa đã được UC quy định. Tổng ngày và thông tin từng bữa nên có cấp thị giác khác nhau; không đổi số nhóm bữa theo một con số “tối ưu trí nhớ”.
- Với UC19, giữ tổng quan và phần chi tiết có chủ đề. Khi mở một biểu đồ, giữ tên chỉ số, đơn vị, khoảng thời gian và chú giải đủ gần để không phải quay lại màn hình trước mới hiểu.
- Với UC01, gom thông tin cá nhân, mục tiêu và điều kiện tập/ăn theo ý nghĩa. Tách bước chỉ có ích khi người dùng vẫn biết mình ở đâu và xem lại được thông tin cần thiết.
- Với UC25, dùng cùng cấu trúc cho mỗi nhiệm vụ: mục tiêu, tiến độ, XP, trạng thái nhận. Không giấu bớt sáu nhiệm vụ chỉ để đạt một giới hạn mục tùy ý.

**Ví dụ thiết kế cho UC15:**

```text
Tên bài tập
Tham khảo từ lần trước: ghi rõ đơn vị và nguồn tham khảo

Hiệp | Khối lượng (kg/lb theo cấu hình) | Reps | Trạng thái
  1  |            ...                |  ... |    ...
  2  |            ...                |  ... |    ...

Thao tác thêm hiệp / thời gian nghỉ theo ngữ cảnh
```

Đây là phác thảo cấu trúc thông tin cho bài có khối lượng và reps, không phải layout dùng chung cho bài time/distance/steps. Khi đổi hệ đơn vị, giữ quy tắc chuyển đổi hiện có; không hard-code `kg`.

**Không áp dụng máy móc:** đưa mỗi trường vào một card riêng không tự tạo “chunk”. Nếu chia quá vụn, người dùng khó đối chiếu các hiệp và phải cuộn nhiều hơn.

**Đối chiếu:** yêu cầu người dùng giải thích một hàng hiệp hoặc biểu đồ mà không quay lại màn hình khác; quan sát nhầm đơn vị, nhầm kỳ dữ liệu và nhầm giá trị tham khảo với giá trị thực hiện.

## 6. Phối hợp bốn nguyên lý khi thiết kế Plato

Một thay đổi có thể cải thiện một mặt nhưng làm tác vụ khó hơn ở mặt khác. Thứ tự đánh giá đề xuất là: đúng nghiệp vụ và an toàn thao tác → accessibility → hoàn thành tác vụ → tối ưu thời gian và hình thức. Đây là quy tắc review đề xuất cho Plato, không phải thứ tự được suy ra từ bốn nghiên cứu.

| Tình huống | Xung đột | Cách xử lý đề xuất |
|---|---|---|
| Làm thư viện bài ngắn hơn | Hick với khả năng tìm thấy nội dung | Giữ tìm kiếm và toàn bộ kết quả; nhóm/lọc thay vì bỏ bài |
| Muốn mọi nút đều lớn | Fitts với khả năng đọc/so sánh các hiệp | Mở rộng vùng chạm có chủ đích; kiểm tra cuộn và chạm nhầm |
| Muốn giao diện Thành tích độc đáo | Nhận diện thương hiệu với Jakob | Giữ cách tương tác rõ; dùng màu, hình minh họa và motion cho bản sắc |
| Muốn chia nhỏ onboarding | Miller với chi phí đi qua nhiều bước | Nhóm theo chủ đề, giữ ngữ cảnh và khả năng quay lại; đo toàn bộ tác vụ |
| Muốn nút kết thúc buổi tập dễ bấm | Fitts với nguy cơ kết thúc nhầm | Phân biệt với hoàn tất hiệp; giữ quy tắc xác nhận hiện hành |

### Bản đồ code và Use Case để bắt đầu review

Các liên kết dưới đây là điểm đọc code, không phải danh sách lỗi đã xác nhận. Đường dẫn tương đối tính từ file Markdown này để dùng được trong repository.

| Khu vực | Nguồn cần đọc | Trọng tâm |
|---|---|---|
| Điều hướng và theme | [MainScaffold](../plato_gymapp/lib/core/navigation/main_scaffold.dart), [AppTheme](../plato_gymapp/lib/core/designsystem/theme/app_theme.dart), [AppRouter](../plato_gymapp/lib/core/navigation/app_router.dart) | Jakob, Fitts; nhất quán và khoảng trống cho thanh nổi |
| Component dùng chung | [GymSearchBar](../plato_gymapp/lib/core/designsystem/components/gym_search_bar.dart), [lựa chọn](../plato_gymapp/lib/core/designsystem/components/gym_selection_components.dart), [GymDialog](../plato_gymapp/lib/core/designsystem/components/gym_dialog.dart), [GymMotion](../plato_gymapp/lib/core/designsystem/components/gym_motion.dart) | Hành vi quen thuộc, vùng bấm, nhãn và giảm chuyển động |
| Thiết lập ban đầu | [UC01](usecases/UC01.md), [OnboardingScreen](../plato_gymapp/lib/features/auth/presentation/screens/onboarding_screen.dart) | Hick, Miller; nhóm câu hỏi và tiến độ |
| Thư viện bài tập | [UC09](usecases/UC09.md), [ExerciseLibraryScreen](../plato_gymapp/lib/features/workout/presentation/screens/exercise_library_screen.dart) | Jakob, Hick; tìm, lọc, chế độ xem/chọn |
| Buổi tập | [UC15](usecases/UC15.md), [LogWorkoutScreen](../plato_gymapp/lib/features/workout/presentation/screens/log_workout_screen.dart) | Fitts, Miller; nhập và hoàn tất hiệp |
| Thống kê | [UC19](usecases/UC19.md), [StatsScreen](../plato_gymapp/lib/features/profile/presentation/screens/stats_screen.dart) | Miller; tổng quan, chi tiết và ngữ cảnh số liệu |
| Nhật ký bữa ăn | [UC20](usecases/UC20.md), [NutritionScreen](../plato_gymapp/lib/features/nutrition/presentation/screens/nutrition_screen.dart) | Miller, Fitts; nhóm bữa và control khẩu phần |
| Nhiệm vụ | [UC25](usecases/UC25.md), [GamificationScreen](../plato_gymapp/lib/features/gamification/presentation/screens/gamification_screen.dart) | Hick, Jakob; tiến độ và trạng thái nhận thưởng |

## 7. Checklist dùng khi thiết kế, review và nghiệm thu

Checklist này phục vụ các thay đổi UI trong tương lai; chưa đánh dấu hoàn tất cho ứng dụng hiện tại.

### Kỳ vọng và lựa chọn

- [ ] Người dùng nhận ra hành động chính và phân biệt được thao tác phụ/hủy/xóa.
- [ ] Icon, nhãn, trạng thái chọn và cách quay lại nhất quán giữa các màn hình liên quan.
- [ ] Bộ lọc có nhóm rõ; thấy điều kiện đang áp dụng và cách bỏ lọc.
- [ ] Những lựa chọn cần thiết vẫn tìm thấy được; không thêm bước chỉ để giảm số mục.

### Vùng tương tác và accessibility

- [ ] Đo vùng bấm thực tế của control tùy biến; lấy 48 × 48 logical px làm điểm xuất phát cho cảm ứng.
- [ ] Vùng bấm cạnh nhau không chồng lấn; thao tác phá hủy không dễ bị nhầm với hành động thường dùng.
- [ ] Safe area, bàn phím, bottom bar và thanh buổi tập thu nhỏ không che nội dung hoặc hành động.
- [ ] TalkBack/VoiceOver đọc đúng tên, vai trò và trạng thái; thứ tự focus hợp lý.
- [ ] Không dựa riêng vào màu, hover, gesture ẩn hay animation để truyền đạt thông tin.
- [ ] Kiểm tra chữ phóng lớn, màn hình nhỏ, theme sáng/tối và chế độ giảm chuyển động.

### Nhóm thông tin và trạng thái UI

- [ ] Nhóm theo ý nghĩa tác vụ; tiêu đề nhóm giúp dự đoán nội dung bên trong.
- [ ] Đơn vị, khoảng thời gian và nguồn tham khảo đủ gần số liệu; không bắt người dùng tự nhớ từ màn hình trước.
- [ ] Có thiết kế loading, empty, error, dữ liệu một phần và trạng thái xử lý khi chúng áp dụng.
- [ ] Phân biệt “không có kết quả lọc”, “chưa có dữ liệu” và “không tải được”; chỉ hiển thị trạng thái mà code thực sự xác định được.
- [ ] Không báo lưu thành công hoặc nhận thưởng thành công trước khi contract hiện có bảo đảm điều đó. Nếu muốn đổi contract hoặc recovery, xử lý như quyết định nghiệp vụ riêng.

### Kiểm chứng Flutter khi có triển khai

Ưu tiên widget test gần màn hình/component được thay đổi. Khi phù hợp, dùng các API `androidTapTargetGuideline`, `iOSTapTargetGuideline`, `labeledTapTargetGuideline` và `textContrastGuideline` với semantics được bật trong test. Xem [hướng dẫn Flutter chính thức](https://docs.flutter.dev/ui/accessibility/accessibility-testing).

Các test tự động không thay thế thử nghiệm tác vụ trên thiết bị. Ví dụ, [test MainScaffold hiện có](../plato_gymapp/test/core/navigation/main_scaffold_test.dart) kiểm tra công thức khoảng trống bottom bar; nó không chứng minh người dùng hiểu icon hoặc chạm đúng mọi control.

## 8. Đánh giá hiệu quả bằng tác vụ

Chọn tác vụ đại diện trước khi đổi giao diện. Giữ dữ liệu, thiết bị, ngôn ngữ và độ khó tương đương khi so sánh; ghi nhận riêng kết quả người mới và người dùng quen. Nếu cùng người thử hai phiên bản, thay đổi thứ tự thử để giảm ảnh hưởng học trước.

| Tác vụ | Chỉ số chính | Dấu hiệu cần quan sát |
|---|---|---|
| Tìm bài theo tên, nhóm cơ và dụng cụ — UC09 | Tỷ lệ tìm đúng, thời gian hoàn thành | Chọn sai bộ lọc, bỏ sót kết quả, quay lại nhiều lần |
| Ghi và hoàn tất một hiệp — UC15 | Tỷ lệ ghi đúng, số chạm nhầm/hụt | Nhầm ô nhập, đơn vị, dữ liệu tham khảo hoặc nút kết thúc |
| Thêm món và sửa khẩu phần — UC20 | Tỷ lệ nhập đúng, lỗi thao tác | Nhầm bữa, nhầm đơn vị, vô tình xóa |
| Đọc một biểu đồ — UC19 | Tỷ lệ giải thích đúng | Nhầm chỉ số, thời gian hoặc ý nghĩa chú giải |
| Xác định nhiệm vụ có thể nhận — UC25 | Tỷ lệ chọn đúng trạng thái | Nhầm hoàn thành với đã nhận, bỏ qua nhiệm vụ còn lại |

Mốc thời gian: bắt đầu khi người thử nhận tác vụ và UI sẵn sàng, kết thúc khi đạt đúng kết quả; ghi riêng thời gian chờ tải/xử lý. Tỷ lệ hoàn thành tính trên tất cả lượt thử, không chỉ lượt thành công. Chạm nhầm cần có tiêu chí quan sát nhất quán.

Chưa có baseline hoặc mục tiêu định lượng cho Plato trong tài liệu này. Không coi giảm thời gian là cải thiện nếu số liệu sai, kích hoạt nhầm hoặc khả năng tiếp cận tệ hơn. Có thể bắt đầu bằng quan sát trực tiếp với dữ liệu thử; tài liệu không yêu cầu thêm analytics hay thu thập dữ liệu người dùng.

## 9. Quy tắc áp dụng trong repository

- Tài liệu này bổ trợ [AGENTS.md](../AGENTS.md), không thay thế source of truth của code và UC. Các ví dụ là hướng thiết kế, không tự cấp quyền đổi công thức, giới hạn, mặc định, điều kiện nhận thưởng hoặc hành vi đồng bộ.
- Với thay đổi thị giác thuần túy, review UC liên quan và ghi `reviewed-no-change` nếu nghiệp vụ giữ nguyên. Chỉ sửa Markdown/YAML UC và tạo lại DOCX khi nội dung nghiệp vụ thay đổi theo quy trình repository.
- Khi đề xuất thêm/sửa nhãn UI, tìm key hiện có trước. Nếu phải thay đổi ngôn ngữ, cập nhật Google Sheet rồi chạy `dart scripts/fetch_langs.dart`; không sửa trực tiếp JSON/Dart generated. Xem [README i18n](../plato_gymapp/lib/i18n/README.md).
- Dùng theme, component và motion hiện có trước. Không dùng các nguyên lý này làm lý do tự thay palette, font, hệ routing hoặc thêm dependency.
- Phạm vi lần tổng hợp này: chỉ tạo tài liệu Markdown. Các UC01, UC09, UC15, UC19, UC20 và UC25 được tham chiếu để minh họa, trạng thái `reviewed-no-change`; không chỉnh code, localization, mapping UC hay DOCX generated.

## 10. Tài liệu tham khảo và lộ trình đọc

Đã tra cứu ngày 2026-11-29. Ưu tiên nguồn tác giả, nghiên cứu gốc và tài liệu framework/tiêu chuẩn. Các nhận định áp dụng cho Plato trong tài liệu này là tổng hợp của người viết, không phải phát biểu của các tác giả về Plato.

| Thứ tự | Nguồn | Đọc để hiểu | Tình trạng truy cập trong lần tổng hợp |
|---|---|---|---|
| 1 | [Nielsen (2000), End of Web Design](https://www.nngroup.com/articles/end-of-web-design/) | Phát biểu của Jakob và kỳ vọng từ sản phẩm quen thuộc | Đọc bài trên NN/g |
| 2 | [Hick (1952), On the Rate of Gain of Information](https://journals.sagepub.com/doi/pdf/10.1080/17470215208416600) | Bối cảnh thực nghiệm thời gian phản ứng lựa chọn | Đọc abstract/metadata do công cụ tìm kiếm trả về; toàn văn chưa truy cập được |
| 3 | [Hyman (1953), Stimulus Information as a Determinant of Reaction Time](https://doi.org/10.1037/h0056940) | Truy vết nghiên cứu bổ sung của Hick–Hyman | Xác nhận thông tin thư mục; toàn văn chưa truy cập được |
| 4 | [Fitts (1954), The Information Capacity of the Human Motor System](https://pubmed.ncbi.nlm.nih.gov/13174710/) | Truy vết công trình ban đầu | Thông tin thư mục; diễn giải HCI dựa trên MacKenzie |
| 5 | [MacKenzie (2003), Motor Behaviour Models for Human-Computer Interaction](https://www.yorku.ca/mack/mackenzie_chapter.html) | Công thức Hick–Hyman và Fitts, ý nghĩa tham số và đo lường | Đọc bản tác giả tại York University |
| 6 | [Miller (1956), The Magical Number Seven, Plus or Minus Two](https://cse.buffalo.edu/~rapaport/575/F01/miller56.html) | Chunking và giới hạn của cách diễn giải “7 ± 2” | Đọc bản tái bản có sự cho phép của tác giả tại University at Buffalo |
| 7 | [Cowan (2001), The Magical Number 4 in Short-Term Memory](https://pubmed.ncbi.nlm.nih.gov/11515286/?dopt=Abstract) | Điều kiện đo và lý do tránh cố định số mục UI | Đọc abstract qua kết quả tra cứu nhà xuất bản/PubMed |
| 8 | [Nielsen, 10 Usability Heuristics](https://www.nngroup.com/articles/ten-usability-heuristics/) | Nhất quán, phản hồi, nhận biết thay vì ghi nhớ | Đọc bài trên NN/g |
| 9 | [Flutter, Accessibility testing](https://docs.flutter.dev/ui/accessibility/accessibility-testing) | API kiểm tra vùng bấm, nhãn và tương phản | Đọc tài liệu chính thức; đối chiếu SDK dự án khi triển khai |
| 10 | [W3C, Understanding SC 2.5.8](https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum.html) | Phân biệt ngưỡng web tối thiểu và thiết kế cảm ứng | Đọc tài liệu giải thích WCAG 2.2 |

Đọc nhanh để áp dụng: mục 1 → mục 6–9. Đọc để hiểu cơ sở và giới hạn: mục 2–5 rồi các nguồn tương ứng. Khi nguồn bên ngoài được cập nhật, kiểm tra lại hướng dẫn nền tảng trước khi biến một mốc tham khảo thành tiêu chí bắt buộc của dự án.
