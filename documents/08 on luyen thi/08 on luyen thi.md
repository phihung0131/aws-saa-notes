# Tuần 10: Ôn Luyện & Thi Thử

**Thời gian:** 8-10 giờ | **File trước:** `07-infrastructure-as-code.md`

---

## 🎯 Mục Tiêu

Chuyển hoá toàn bộ kiến thức hands-on đã tích luỹ thành điểm số thực tế trong bài thi, đồng thời lấp đầy các lỗ hổng lý thuyết mà lab không chạm tới hết (giới hạn dịch vụ, số liệu cụ thể, các dịch vụ ít dùng nhưng hay ra thi).

---

## 📊 Cấu Trúc Bài Thi SAA-C03

| Domain | Tỷ trọng | Nội dung chính |
|---|---|---|
| 1. Design Resilient Architectures | ~26% | Multi-AZ, ASG, decoupling, backup/DR |
| 2. Design High-Performing Architectures | ~24% | Caching, storage class, compute selection, database selection |
| 3. Design Secure Architectures | ~30% | IAM, encryption, network security, compliance |
| 4. Design Cost-Optimized Architectures | ~20% | Pricing model, Reserved/Savings Plan, storage lifecycle |

- 65 câu hỏi, 130 phút, điểm đậu ~720/1000 (thang điểm scaled, không phải % tuyến tính)
- Có câu hỏi dạng chọn nhiều đáp án (chọn 2 trong 5) — dễ mất điểm nếu chỉ đúng 1 phần

---

## 📅 Kế Hoạch Chi Tiết 7 Ngày

### Ngày 1-2: Bài Thi Thử Đầu Tiên (Diagnostic)
- Làm 1 bộ đề đầy đủ 65 câu, đúng 130 phút, **không tra cứu**
- Mục đích: xác định domain yếu nhất, KHÔNG phải để đạt điểm cao
- Chấm điểm, ghi lại từng câu sai vào **Bảng Theo Dõi Lỗi** (xem mẫu bên dưới)

### Ngày 3-4: Ôn Tập Có Trọng Tâm
- Ưu tiên quay lại **Lab tương ứng** với domain yếu nhất thay vì chỉ đọc lý thuyết
- Đọc kỹ AWS FAQ chính thức của các dịch vụ xuất hiện nhiều trong câu sai
- Với mỗi câu sai, tự viết lại bằng lời của mình: "Vì sao đáp án đúng là X, không phải Y"

### Ngày 5: Bài Thi Thử Thứ 2
- Làm bộ đề khác (không lặp lại đề cũ)
- So sánh điểm với lần 1 — nếu chưa cải thiện ở domain yếu, quay lại ngày 3-4 thêm 1 vòng

### Ngày 6: Bài Thi Thử Thứ 3 + Review Toàn Diện
- Làm bộ đề thứ 3
- Mục tiêu: điểm trung bình 3 bộ đề > 75-80%
- Đọc lại toàn bộ **Bảng Theo Dõi Lỗi**, đảm bảo không còn câu nào chưa hiểu rõ lý do

### Ngày 7: Ôn Nhẹ + Chuẩn Bị Tâm Lý
- KHÔNG học kiến thức mới
- Đọc lại ghi chú tổng hợp (mục "Những Điểm Hay Nhầm Lẫn" bên dưới)
- Chuẩn bị giấy tờ tuỳ thân, kiểm tra quy định phòng thi (online proctoring hoặc test center)
- Ngủ đủ giấc

---

## 📝 Mẫu Bảng Theo Dõi Lỗi

| # | Câu hỏi (tóm tắt) | Domain | Đáp án đúng | Vì sao mình chọn sai | Lab liên quan cần ôn lại |
|---|---|---|---|---|---|
| 1 | Chọn storage cho log ít truy cập, giữ 7 năm | 4 | Glacier Deep Archive | Nhầm với Standard-IA | Lab 2.2 |
| 2 | RDS Multi-AZ có bảo vệ khỏi lỗi logic không | 1 | Không | Chưa hiểu cơ chế đồng bộ | Lab 3.2 |

> Duy trì bảng này xuyên suốt cả 7 ngày, đây là công cụ ôn thi hiệu quả nhất — hiệu quả hơn nhiều so với đọc lại toàn bộ tài liệu từ đầu.

---

## ⚠️ Những Điểm Hay Nhầm Lẫn Nhất (Đọc Kỹ Trước Khi Thi)

1. **Multi-AZ RDS ≠ tăng hiệu năng đọc** — chỉ để High Availability. Muốn tăng hiệu năng đọc phải dùng Read Replica.
2. **NAT Gateway vs NAT Instance** — NAT Gateway luôn là đáp án đúng trong kiến trúc mới trừ khi đề bài có yêu cầu đặc biệt.
3. **Security Group (stateful) vs NACL (stateless)** — NACL cần khai báo cả 2 chiều, SG chỉ cần 1 chiều.
4. **S3 Storage Class** — càng ít truy cập, càng chọn class rẻ hơn, nhưng chú ý phí lấy dữ liệu ra (retrieval fee) tăng dần theo class rẻ.
5. **SQS Standard vs FIFO** — FIFO chỉ dùng khi thứ tự thực sự quan trọng, vì throughput thấp hơn nhiều.
6. **Encryption in transit vs at rest** — SSL/TLS là in-transit, KMS/EBS encryption là at-rest, đề hay hỏi kết hợp cả 2.
7. **Savings Plan vs Reserved Instance** — Savings Plan linh hoạt hơn (đổi được instance family/region tuỳ loại), RI rẻ hơn nếu cam kết chính xác 1 instance type cố định.
8. **SCP vs IAM Policy vs Permission Boundary** — SCP giới hạn cấp Account/OU, Permission Boundary giới hạn cấp User/Role, IAM Policy cấp quyền thực sự. Cả 3 đều chỉ là GIỚI HẠN (Deny), không có Explicit Allow nào ghi đè được Deny.
9. **Placement Group** — Cluster (hiệu năng cao, cùng AZ), Spread (tách biệt hoàn toàn, chống single point of failure), Partition (dùng cho Hadoop/Kafka, nhóm theo rack)
10. **Cross-Region Replication (S3)** — cần bật Versioning trước ở cả 2 bucket, không tự động đồng bộ dữ liệu có sẵn trước khi bật CRR.

---

## 🎯 Chiến Lược Làm Bài Thi Thật

1. **Đọc kỹ từ khoá trong câu hỏi**: "MOST cost-effective", "LEAST operational overhead", "with minimal downtime" — mỗi từ khoá loại bỏ ngay 1-2 đáp án tưởng đúng nhưng không tối ưu theo tiêu chí đề yêu cầu
2. **Loại trừ trước, chọn sau**: với câu chọn nhiều đáp án, loại các đáp án sai rõ ràng trước để tăng xác suất đúng phần còn lại
3. **Đánh dấu "Flag for review"** với câu phân vân, làm hết các câu chắc chắn trước, quay lại sau
4. **Quản lý thời gian**: 130 phút / 65 câu ≈ 2 phút/câu — nếu 1 câu mất quá 3 phút, flag lại và làm tiếp
5. **Không đổi đáp án theo cảm tính** ở phút cuối trừ khi tìm ra bằng chứng rõ ràng trong chính câu hỏi

---

## ✅ Checklist Cuối Cùng Trước Khi Đăng Ký Thi

- [ ] Điểm trung bình 3 bộ đề thi thử > 75-80%
- [ ] Bảng Theo Dõi Lỗi không còn câu nào "chưa hiểu vì sao"
- [ ] Tự vẽ lại được kiến trúc 3-tier (ALB + ASG + RDS Multi-AZ) và giải thích từng thành phần mà không cần xem tài liệu
- [ ] Đọc và hiểu hết 10 điểm hay nhầm lẫn ở trên
- [ ] Đã dọn dẹp toàn bộ tài nguyên AWS đang chạy (kiểm tra lại Cost Explorer để chắc chắn không có chi phí bất thường)
- [ ] Đã đăng ký lịch thi và chuẩn bị đầy đủ giấy tờ

---

## 🎉 Sau Khi Thi Đậu

- Cập nhật LinkedIn, thêm chứng chỉ vào AWS Certification Account để quản lý badge
- Cân nhắc lộ trình tiếp theo: **AWS Certified Developer Associate**, **SysOps Administrator Associate**, hoặc tiến thẳng lên **Solutions Architect Professional** nếu đã có kinh nghiệm thực chiến đủ sâu
- Tiếp tục duy trì thực hành thực tế — chứng chỉ chỉ là điểm khởi đầu, kinh nghiệm dùng AWS trong công việc thực tế mới là thứ giữ kiến thức lâu dài

---

**Chúc bạn ôn thi hiệu quả và đạt kết quả tốt trong kỳ thi SAA-C03! 🎯**