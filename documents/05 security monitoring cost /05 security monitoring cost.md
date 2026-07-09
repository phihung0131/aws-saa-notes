# Giai Đoạn 5: Security, Monitoring & Cost Optimization

**Thời gian:** Tuần 7 (5-6 giờ) | **File trước:** `04-serverless-container.md`

---

## 🎯 Mục Tiêu

Đây là domain chiếm tỷ trọng **cao nhất** trong SAA-C03 (~30% Domain "Design Secure Architectures"). Nắm chắc phần này sẽ ảnh hưởng trực tiếp tới điểm số nhiều nhất.

---

## 📖 Lý Thuyết Cần Nắm

### IAM Nâng Cao
- **Policy Condition**: giới hạn quyền theo điều kiện (ví dụ chỉ cho phép truy cập từ 1 dải IP, hoặc chỉ khi có MFA)
- **Resource-based Policy**: gắn trực tiếp vào resource (S3 Bucket Policy, Lambda Resource Policy...), khác với Identity-based Policy gắn vào User/Role
- **Permission Boundary**: giới hạn quyền tối đa mà 1 Role/User có thể được cấp — dùng khi muốn cho phép team khác tự tạo Role nhưng không cho vượt quá 1 giới hạn nhất định
- **Cách AWS đánh giá quyền**: mặc định Deny → tìm Explicit Allow → tìm Explicit Deny (Deny luôn thắng Allow)

### KMS (Key Management Service)
- **AWS Managed Key**: AWS tự tạo và quản lý, miễn phí, ít tuỳ chỉnh
- **Customer Managed Key (CMK)**: bạn tự tạo, có thể tự định nghĩa Key Policy, rotate, revoke
- **Envelope Encryption**: dữ liệu được mã hoá bằng Data Key, Data Key lại được mã hoá bằng KMS Key — giúp mã hoá dữ liệu lớn hiệu quả mà không cần gửi toàn bộ dữ liệu qua KMS

### CloudTrail vs CloudWatch vs Config
| Dịch vụ | Chức năng chính | Câu hỏi trả lời được |
|---|---|---|
| **CloudTrail** | Ghi log **ai** đã gọi **API** gì, khi nào | "Ai đã xoá bucket này?" |
| **CloudWatch** | Metric, Log, Alarm về **hiệu năng/hoạt động** | "CPU EC2 này đang bao nhiêu %?" |
| **AWS Config** | Kiểm tra **compliance** cấu hình resource theo thời gian | "Bucket nào đang public mà không nên public?" |

### Cost Optimization
- **Trusted Advisor**: gợi ý tối ưu chi phí, bảo mật, hiệu năng, giới hạn dịch vụ (đầy đủ tính năng cần Business/Enterprise Support)
- **Cost Explorer**: phân tích chi phí theo thời gian, theo dịch vụ, dự báo chi phí tương lai
- **Savings Plan**: cam kết chi tiêu ($/giờ) trong 1-3 năm để được giá rẻ hơn, linh hoạt hơn Reserved Instance
- **Reserved Instance (RI)**: cam kết dùng 1 instance type cụ thể trong 1-3 năm, rẻ hơn On-Demand nhưng kém linh hoạt hơn Savings Plan
- **Spot Instance**: giá rẻ nhất (giảm tới 90%) nhưng có thể bị AWS thu hồi bất cứ lúc nào — phù hợp workload chịu gián đoạn (batch job, CI/CD)

---

## 🧪 Lab 5.1: KMS Encryption

1. KMS → Create key → **Symmetric, Encrypt/Decrypt**, Customer managed
2. Đặt Key Policy cho phép `lab-admin` user full quyền quản lý key
3. Áp dụng key này khi:
   - Tạo S3 bucket mới → Properties → Default encryption → chọn CMK vừa tạo
   - Tạo EBS Volume mới → tick Encrypt → chọn CMK vừa tạo
4. Test: upload file vào bucket đã mã hoá, tải về vẫn đọc được bình thường (mã hoá minh bạch với người dùng có quyền)
5. **Test revoke quyền**: vào Key Policy, xoá quyền `kms:Decrypt` của `lab-admin` → thử tải file từ bucket → sẽ bị lỗi Access Denied dù vẫn có quyền `s3:GetObject`

> 🎯 **Điểm quan trọng:** mã hoá bằng KMS tạo thêm 1 lớp kiểm soát quyền độc lập với IAM Policy của S3/EBS — đây là lý do SAA-C03 hay hỏi về "defense in depth".

---

## 🧪 Lab 5.2: CloudTrail + CloudWatch Alarm Khi Có Hành Vi Nguy Hiểm

1. CloudTrail → Create trail, ghi log vào 1 S3 bucket riêng, bật **Log file validation**
2. Tạo EventBridge Rule bắt sự kiện API `DeleteBucket`:
   - Event source: `aws.s3`, Event name: `DeleteBucket`
3. Target của rule: SNS Topic (đã tạo ở Giai đoạn 4), subscribe email của bạn vào topic
4. Test: xoá thử 1 bucket rác → kiểm tra email nhận được cảnh báo

---

## 🧪 Lab 5.3: AWS Config Rule

1. AWS Config → Set up, chọn ghi lại tất cả resource types
2. Thêm Managed Rule: `s3-bucket-public-read-prohibited`
3. Test: tạo 1 bucket mới, tắt Block Public Access → vào Config Dashboard xem bucket này bị đánh dấu **Non-compliant**
4. Sửa lại (bật Block Public Access) → Config tự động re-evaluate sau vài phút → chuyển thành **Compliant**

---

## 🧪 Lab 5.4: Cost Explorer & So Sánh Giá

1. Cost Explorer → xem biểu đồ chi phí theo ngày trong quá trình học vừa qua
2. Filter theo Service để biết dịch vụ nào tốn nhiều nhất (thường là NAT Gateway hoặc RDS nếu quên tắt)
3. Vào phần **Savings Plans** → dùng công cụ so sánh giá On-Demand vs Compute Savings Plan cho `t3.micro` chạy 24/7 trong 1 năm (chỉ xem để hiểu chênh lệch, không cần mua thật)

---

## 🧪 Lab 5.5 (Nâng Cao): Permission Boundary

1. Tạo Policy `MaxPermissionBoundary` giới hạn chỉ cho phép hành động trên S3 và EC2 (Deny mọi thứ khác)
2. Tạo IAM User mới `dev-user`, gắn Permission Boundary này
3. Dù sau đó gắn thêm Policy `AdministratorAccess` cho `dev-user`, user này **vẫn không** thể gọi được API ngoài S3/EC2 — vì Permission Boundary luôn là giới hạn trần

---

## ❓ Câu Hỏi Tình Huống Tự Luyện

**Q1:** Công ty muốn cho phép team Dev tự tạo IAM Role cho ứng dụng của họ, nhưng không muốn họ vô tình tạo Role có quyền `AdministratorAccess`. Giải pháp?
> Dùng **Permission Boundary** gắn vào quyền tạo Role của team Dev, giới hạn quyền tối đa mà Role họ tạo ra có thể có.

**Q2:** Cần biết chính xác ai đã thay đổi Security Group vào lúc 2h sáng hôm qua. Dùng dịch vụ nào?
> **CloudTrail** — vì đây là câu hỏi về "ai đã gọi API gì", không phải về metric hiệu năng (CloudWatch) hay compliance (Config).

**Q3:** Muốn tự động phát hiện và cảnh báo khi có S3 bucket bị cấu hình public ngoài ý muốn. Dùng dịch vụ nào?
> **AWS Config** với Managed Rule `s3-bucket-public-read-prohibited`, kết hợp EventBridge + SNS để cảnh báo real-time.

---

## 🧹 Dọn Dẹp Tài Nguyên
- [ ] Xoá CloudTrail trail nếu không cần giữ log lâu dài (bucket log cũng nên xoá)
- [ ] Tắt AWS Config Recorder (Config tính phí theo số lượng configuration item ghi nhận)
- [ ] Xoá EventBridge Rule test
- [ ] Giữ lại KMS Key nhưng **Schedule deletion** nếu không dùng nữa (xoá ngay lập tức sẽ mất dữ liệu đã mã hoá bằng key đó)

---

## ✅ Checklist Hoàn Thành Giai Đoạn 5
- [ ] Mã hoá thành công S3/EBS bằng Customer Managed Key và test được cơ chế revoke quyền
- [ ] Nhận được cảnh báo email khi có hành vi API nguy hiểm
- [ ] AWS Config phát hiện đúng bucket vi phạm rule
- [ ] Phân biệt rõ ràng CloudTrail / CloudWatch / Config qua ví dụ thực tế
- [ ] Trả lời đúng 3 câu hỏi tình huống

## 🔜 Bước Tiếp Theo
Chuyển sang `06-migration-dr.md` — Giai đoạn 6: Migration, Disaster Recovery & Multi-account.